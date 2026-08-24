import Foundation
import Security

enum CredentialStore {
    static let service = "FoundationModelBackends"

    static func value(for backend: ModelBackend) throws -> String {
        var query = baseQuery(for: backend)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return ""
        }
        guard status == errSecSuccess, let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw CredentialStoreError(status)
        }
        return value
    }

    static func set(_ value: String, for backend: ModelBackend) throws {
        let query = baseQuery(for: backend)
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else {
            return
        }
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw CredentialStoreError(status)
        }
    }

    private static func baseQuery(for backend: ModelBackend) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: backend.rawValue
        ]
    }
}

struct CredentialStoreError: LocalizedError {
    let status: OSStatus

    init(_ status: OSStatus) {
        self.status = status
    }

    var errorDescription: String? {
        SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)."
    }
}
