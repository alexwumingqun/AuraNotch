import Foundation
import Security

/// Abstraction over macOS Keychain secret storage so unit tests remain isolated and deterministic.
public protocol SecretStorage: Sendable {
    func readSecret(account: String) -> String?
    @discardableResult
    func writeSecret(_ value: String, account: String) -> Bool
    @discardableResult
    func deleteSecret(account: String) -> Bool
}

public enum AuraNotchSecretAccount {
    public static let aiAPIKey = "ai_api_key"
    public static let didaAccessToken = "dida_access_token"
    public static let didaClientSecret = "dida_client_secret"
}

/// Native macOS Keychain implementation backed by Security.framework (zero third-party dependencies).
public struct KeychainSecretStore: SecretStorage, Sendable {
    public let service: String

    public init(service: String = "com.auranotch.notchisland") {
        self.service = service
    }

    public func readSecret(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }
        return value
    }

    @discardableResult
    public func writeSecret(_ value: String, account: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return deleteSecret(account: account)
        }
        guard let data = trimmed.data(using: .utf8) else { return false }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let updateAttributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            return addStatus == errSecSuccess
        }

        return false
    }

    @discardableResult
    public func deleteSecret(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

/// Thread-safe in-memory secret store used for isolated unit tests and previews.
public final class InMemorySecretStore: SecretStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: String] = [:]

    public init(initialSecrets: [String: String] = [:]) {
        self.storage = initialSecrets
    }

    public func readSecret(account: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storage[account]
    }

    @discardableResult
    public func writeSecret(_ value: String, account: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.lock()
        defer { lock.unlock() }
        if trimmed.isEmpty {
            storage.removeValue(forKey: account)
        } else {
            storage[account] = trimmed
        }
        return true
    }

    @discardableResult
    public func deleteSecret(account: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: account)
        return true
    }
}
