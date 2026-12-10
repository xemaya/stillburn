// The session token in the Keychain (C; architecture.md 2.2, D3 (b), not wired: the app keeps FileTokenStore).
// S0 stub (S0 review C9, D4): the init; every member traps until C writes it.

import Foundation
import StillburnWire

nonisolated public final class KeychainTokenStore: TokenStore, @unchecked Sendable {
    public init() {}
    public func load() -> String? { fatalError("stream C") }
    public func save(_ token: String) throws { fatalError("stream C") }
    public func clear() { fatalError("stream C") }
}
