import Foundation
import Security
import CouchDBSyncKit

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
        let legacy = defaults.string(forKey: "password") ?? ""
        let keychain = read(passwordKey) ?? ""
        if legacy.isEmpty, !keychain.isEmpty {
            defaults.set(keychain, forKey: "password")
        }
    }
}

extension CouchDBConfig {
    static var syncEnabled: Bool {
        UserDefaults.standard.bool(forKey: "sync_data")
    }

    static func load(passwordOverride: String? = nil) throws -> CouchDBConfig {
        let defaults = UserDefaults.standard
        let host = (defaults.string(forKey: "host") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let database = (defaults.string(forKey: "database") ?? "willdo").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !database.isEmpty else {
            throw CouchDBError(message: "Set a host and database first")
        }
        let baseURL = try CouchDBConfig.validatedBaseURL(from: host)
        let user = (defaults.string(forKey: "user") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let storedPassword = defaults.string(forKey: "password") ?? Keychain.read(Keychain.passwordKey) ?? ""
        let override = (passwordOverride ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let password = (override.isEmpty ? storedPassword : override).trimmingCharacters(in: .whitespacesAndNewlines)
        return CouchDBConfig(baseURL: baseURL, database: database, user: user, password: password)
    }
}
