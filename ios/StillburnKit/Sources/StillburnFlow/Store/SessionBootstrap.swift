// The session at launch (C; architecture.md 3.11). S0 stub: the declarations.

import Foundation
import StillburnWire

public final class SessionBootstrap {
    let api: StillburnAPI
    let tokens: TokenStore
    let policy: SessionPolicy

    public init(api: StillburnAPI, tokens: TokenStore, policy: SessionPolicy) {
        self.api = api
        self.tokens = tokens
        self.policy = policy
    }

    /// .invite: with no stored token returns nil (the gate runs). .open: creates the account silently, retry-safe with S3.
    public func ensure(invite: String?) async throws -> MeResponse? { fatalError("stream C") }
}
