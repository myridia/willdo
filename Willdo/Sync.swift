import Foundation
import Security

enum Keychain {
    private static let service = "myridia.com.Willdo"
    static let passwordKey = "couchdb.password"

    static func read(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }
        return value
    }

    @discardableResult
    static func write(_ value: String, for key: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var add = query
            add.merge(attributes) { _, new in new }
            return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
        }
        return status == errSecSuccess
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func migrateLegacyPassword() {
        let defaults = UserDefaults.standard
        guard read(passwordKey) == nil,
              let legacy = defaults.string(forKey: "password"),
              !legacy.isEmpty else {
            return
        }
        if write(legacy, for: passwordKey) {
            defaults.removeObject(forKey: "password")
        }
    }
}

struct CouchDBConfig {
    let baseURL: URL
    let database: String
    let user: String
    let password: String

    static var syncEnabled: Bool {
        UserDefaults.standard.bool(forKey: "sync_data")
    }

    static func load() throws -> CouchDBConfig {
        let defaults = UserDefaults.standard
        var host = (defaults.string(forKey: "host") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let database = (defaults.string(forKey: "database") ?? "willdo").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !database.isEmpty else {
            throw CouchDBError(message: "Set a host and database first")
        }
        if !host.contains("://") {
            host = "https://" + host
        }
        guard let baseURL = URL(string: host),
              let scheme = baseURL.scheme?.lowercased() else {
            throw CouchDBError(message: "Invalid server URL")
        }
        if scheme == "http" {
            guard isLocalHost(baseURL.host) else {
                throw CouchDBError(message: "Remote servers must use https://. Plain http:// is only allowed for localhost or a local network address.")
            }
        } else if scheme != "https" {
            throw CouchDBError(message: "Server URL must start with https://")
        }
        let user = defaults.string(forKey: "user") ?? ""
        let password = Keychain.read(Keychain.passwordKey) ?? defaults.string(forKey: "password") ?? ""
        return CouchDBConfig(baseURL: baseURL, database: database, user: user, password: password)
    }

    private static func isLocalHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        if host == "localhost" || host == "::1" || host == "0.0.0.0" || host.hasSuffix(".local") {
            return true
        }
        if host.hasPrefix("127.") || host.hasPrefix("10.") || host.hasPrefix("192.168.") {
            return true
        }
        if host.hasPrefix("169.254.") {
            return true
        }
        let parts = host.split(separator: ".")
        if parts.count == 4, let second = Int(parts[1]), parts[0] == "172", (16...31).contains(second) {
            return true
        }
        return false
    }

    func url(path: String, query: [URLQueryItem] = []) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var basePath = components.path
        if basePath.hasSuffix("/") {
            basePath.removeLast()
        }
        let encodedDatabase = database.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? database
        components.path = basePath + "/" + encodedDatabase + path
        components.queryItems = query.isEmpty ? nil : query
        return components.url
    }
}

struct CouchDBError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

func jsonInt64(_ value: Any?) -> Int64? {
    switch value {
    case let number as NSNumber:
        return number.int64Value
    case let value as Int64:
        return value
    case let value as Int:
        return Int64(value)
    case let value as Double:
        return Int64(value)
    case let text as String:
        return Int64(text)
    default:
        return nil
    }
}

private func jsonSeq(_ value: Any?) -> String? {
    switch value {
    case let text as String:
        return text
    case let number as NSNumber:
        return number.stringValue
    case let value as Int:
        return String(value)
    default:
        return nil
    }
}

struct CouchDBClient {
    let config: CouchDBConfig

    private func request(_ method: String, _ url: URL, body: Any? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if !config.user.isEmpty || !config.password.isEmpty {
            let credentials = "\(config.user):\(config.password)"
            let encoded = Data(credentials.utf8).base64EncodedString()
            request.setValue("Basic \(encoded)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        return request
    }

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CouchDBError(message: "No HTTP response")
        }
        return (data, http)
    }

    private func reason(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let error = object["error"] as? String
        let reason = object["reason"] as? String
        switch (error, reason) {
        case let (error?, reason?):
            return "\(error): \(reason)"
        case let (error?, nil):
            return error
        case let (nil, reason?):
            return reason
        default:
            return nil
        }
    }

    private func checked(_ data: Data, _ response: HTTPURLResponse) throws -> Any {
        guard (200..<300).contains(response.statusCode) else {
            throw CouchDBError(message: reason(from: data) ?? "HTTP \(response.statusCode)")
        }
        if data.isEmpty {
            return [String: Any]()
        }
        return try JSONSerialization.jsonObject(with: data)
    }

    func ensureDatabase() async throws {
        guard let url = config.url(path: "") else {
            throw CouchDBError(message: "Invalid server URL")
        }
        let (data, response) = try await send(request("GET", url))
        if (200..<300).contains(response.statusCode) {
            return
        }
        if response.statusCode == 404 {
            let (createData, createResponse) = try await send(request("PUT", url))
            if createResponse.statusCode == 412 {
                return
            }
            _ = try checked(createData, createResponse)
            return
        }
        _ = try checked(data, response)
    }

    func changes(since: String?) async throws -> (results: [[String: Any]], lastSeq: String) {
        var query = [URLQueryItem(name: "include_docs", value: "true")]
        if let since = since, !since.isEmpty {
            query.append(URLQueryItem(name: "since", value: since))
        }
        guard let url = config.url(path: "/_changes", query: query) else {
            throw CouchDBError(message: "Invalid changes URL")
        }
        let (data, response) = try await send(request("GET", url))
        let object = try checked(data, response)
        guard let dict = object as? [String: Any],
              let results = dict["results"] as? [[String: Any]] else {
            throw CouchDBError(message: "Unexpected _changes response")
        }
        let lastSeq = jsonSeq(dict["last_seq"]) ?? since ?? ""
        return (results, lastSeq)
    }

    func bulkDocs(_ docs: [[String: Any]]) async throws -> [[String: Any]] {
        guard let url = config.url(path: "/_bulk_docs") else {
            throw CouchDBError(message: "Invalid bulk URL")
        }
        let (data, response) = try await send(request("POST", url, body: ["docs": docs]))
        let object = try checked(data, response)
        return object as? [[String: Any]] ?? []
    }

    func get(id: String) async throws -> [String: Any]? {
        guard let url = config.url(path: "/\(id)") else {
            throw CouchDBError(message: "Invalid document URL")
        }
        let (data, response) = try await send(request("GET", url))
        if response.statusCode == 404 {
            return nil
        }
        let object = try checked(data, response)
        return object as? [String: Any]
    }
}
