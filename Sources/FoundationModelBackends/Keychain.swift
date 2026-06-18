import Foundation
import Security

/// Minimal helper for reading generic-password Keychain items.
///
/// Mirrors the convention used by the `keychain-set` / `keychain-get`
/// command-line tools: items are stored as generic passwords with the
/// service set to the item name and the account set to the current user.
public enum Keychain {
    /// Read a generic-password Keychain item by service name.
    ///
    /// Returns `nil` if the item is absent, the data isn't valid UTF-8, or
    /// the user denied access.
    public static func string(for service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }
}
