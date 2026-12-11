// The session token in the Keychain (C; architecture.md 2.2, D3 (b)). Written, not wired: the app keeps
// FileTokenStore (open question Q4, default a), which matches what the privacy page says. A generic password for this
// app, readable after the first unlock, never synced and never restored to another device.

import Foundation
import Security
import StillburnWire

nonisolated public final class KeychainTokenStore: TokenStore, @unchecked Sendable {
    private let service: String
    private let account = "session"

    /// `service`: the Keychain item's service name; the app's own access group keeps it from other apps.
    public init(service: String = "Stillburn") { self.service = service }

    private var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    public func load() -> String? {
        var query = item
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data,
              let token = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty else { return nil }
        return token
    }

    public func save(_ token: String) throws {
        let values: [String: Any] = [kSecValueData as String: Data(token.utf8),
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = SecItemUpdate(item as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(item.merging(values) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainFailure(status: status) }
    }

    public func clear() {
        SecItemDelete(item as CFDictionary)
    }
}

/// A Keychain call that did not succeed, with its OSStatus.
nonisolated public struct KeychainFailure: Error, Equatable, Sendable {
    public let status: OSStatus
}
