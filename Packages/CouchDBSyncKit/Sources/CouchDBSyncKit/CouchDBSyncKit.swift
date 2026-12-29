import Foundation

public struct CouchDBError: LocalizedError, Sendable {
    public let message: String

    public init(message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}

public func couchdbJSONInt64(_ value: Any?) -> Int64? {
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

public func couchdbJSONSeq(_ value: Any?) -> String? {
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

public struct CouchDBConfig: Sendable, Equatable {
    public let baseURL: URL
    public let database: String
    public let user: String
    public let password: String

    public init(baseURL: URL, database: String, user: String = "", password: String = "") {
        self.baseURL = baseURL
        self.database = database
        self.user = user
        self.password = password
    }

    public static func normalizeHost(_ host: String) -> String {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return trimmed }
        if trimmed.contains("://") { return trimmed }
        return "https://" + trimmed
    }

    public static func validatedBaseURL(from host: String) throws -> URL {
        let normalized = normalizeHost(host)
        guard let baseURL = URL(string: normalized),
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
        return baseURL
    }

    public static func isLocalHost(_ host: String?) -> Bool {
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

    public func url(path: String, query: [URLQueryItem] = []) -> URL? {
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

public final class CouchDBClient {
    public let config: CouchDBConfig
    private var authRejected = false
    public private(set) var lastRequestInfo: String = ""

    public init(config: CouchDBConfig) {
        self.config = config
    }

    private var hasCredentials: Bool {
        !config.user.isEmpty && !config.password.isEmpty
    }

    private func request(_ method: String, _ url: URL, body: Any? = nil, authenticate: Bool = true) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if authenticate && !authRejected && hasCredentials {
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
        let method = request.httpMethod ?? "GET"
        let url = request.url?.absoluteString ?? ""
        let auth = request.value(forHTTPHeaderField: "Authorization")
        let authInfo: String
        if let auth = auth {
            if auth.hasPrefix("Basic ") {
                authInfo = "Authorization: Basic <redacted> (user: \(config.user), password length: \(config.password.count))"
            } else {
                authInfo = "Authorization: <redacted>"
            }
        } else {
            authInfo = "Authorization: (none) (user: \(config.user), password length: \(config.password.count))"
        }
        lastRequestInfo = "\(method) \(url)\n\(authInfo)"

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw CouchDBError(message: "No HTTP response\n\n\(lastRequestInfo)")
            }
            let bodyPreview = String(data: data.prefix(500), encoding: .utf8) ?? ""
            lastRequestInfo += "\n-> HTTP \(http.statusCode)\n\(bodyPreview)"
            return (data, http)
        } catch let error as CouchDBError {
            throw error
        } catch {
            lastRequestInfo += "\n-> ERROR \(error.localizedDescription)"
            throw CouchDBError(message: "\(error.localizedDescription)\n\n\(lastRequestInfo)")
        }
    }

    private func reason(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let reason = object["reason"] as? String { return reason }
        if let error = object["error"] as? String { return error }
        return nil
    }

    private func checked(_ data: Data, _ response: HTTPURLResponse) throws -> Any {
        guard (200..<300).contains(response.statusCode) else {
            let msg = reason(from: data) ?? "HTTP \(response.statusCode)"
            throw CouchDBError(message: "\(msg)\n\n\(lastRequestInfo)")
        }
        if data.isEmpty {
            return [String: Any]()
        }
        return try JSONSerialization.jsonObject(with: data)
    }

    public func ensureDatabase() async throws {
        guard let url = config.url(path: "") else {
            throw CouchDBError(message: "Invalid server URL")
        }
        var (data, response) = try await send(request("GET", url))
        if response.statusCode == 401 && hasCredentials {
            authRejected = true
            (data, response) = try await send(request("GET", url, authenticate: false))
        }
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

    public func changes(since: String?) async throws -> (results: [[String: Any]], lastSeq: String) {
        var query = [URLQueryItem(name: "include_docs", value: "true")]
        if let since = since, !since.isEmpty {
            query.append(URLQueryItem(name: "since", value: since))
        }
        guard let url = config.url(path: "/_changes", query: query) else {
            throw CouchDBError(message: "Invalid changes URL")
        }
        var (data, response) = try await send(request("GET", url))
        if response.statusCode == 401 && hasCredentials {
            authRejected = true
            (data, response) = try await send(request("GET", url, authenticate: false))
        }
        let object = try checked(data, response) as? [String: Any] ?? [:]
        let results = object["results"] as? [[String: Any]] ?? []
        let lastSeq = couchdbJSONSeq(object["last_seq"]) ?? since ?? ""
        return (results, lastSeq)
    }

    public func get(id: String) async throws -> [String: Any]? {
        guard let url = config.url(path: "/\(id)") else {
            throw CouchDBError(message: "Invalid document URL")
        }
        var (data, response) = try await send(request("GET", url))
        if response.statusCode == 401 && hasCredentials {
            authRejected = true
            (data, response) = try await send(request("GET", url, authenticate: false))
        }
        if response.statusCode == 404 {
            return nil
        }
        let object = try checked(data, response)
        return object as? [String: Any]
    }

    public func bulkDocs(_ docs: [[String: Any]]) async throws -> [[String: Any]] {
        guard let url = config.url(path: "/_bulk_docs") else {
            throw CouchDBError(message: "Invalid bulk URL")
        }
        if authRejected && hasCredentials {
            throw CouchDBError(message: "Authentication failed. Check username/password (server rejected the credentials).")
        }
        let (data, response) = try await send(request("POST", url, body: ["docs": docs]))
        let object = try checked(data, response)
        return object as? [[String: Any]] ?? []
    }
}
