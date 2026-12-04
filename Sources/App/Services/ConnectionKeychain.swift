import Foundation
import Security

/// Stores the OpenAI API key in the macOS Keychain.
enum ConnectionKeychain {
    static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "CineCaption.OpenAI", kSecAttrAccount as String: "api-key",
    ]
    static func read() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
            let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func write(_ key: String) -> OSStatus {
        if key.isEmpty { return remove() }
        let data = Data(key.utf8)
        let result = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if result != errSecItemNotFound { return result }
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil)
    }
    static func remove() -> OSStatus {
        let result = SecItemDelete(query as CFDictionary)
        return result == errSecItemNotFound ? errSecSuccess : result
    }
}
