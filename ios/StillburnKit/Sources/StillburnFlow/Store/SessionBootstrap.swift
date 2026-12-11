// The session at launch (C; architecture.md 3.11, 5.2). Under today's server a session needs an invitation, so the
// gate in boot asks for it; once server changes S2 and S3 exist, `.open` creates the account silently with a token
// the app proposes, which makes the call safe to repeat.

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

    /// `.invite`: nothing is sent; returns nil, and boot's own /api/me and the gate decide (the web's order, so a
    /// walk's requests are the web's). `.open`: with no stored token, or a stored one /api/me no longer knows, the
    /// account is created (POST /api/session without an invitation) and /api/me read again. Throws when offline; the
    /// app tries again later (5.2). FlowHost runs it at launch in a task of its own, which the boot's first read waits
    /// for (FlushingAPI.session).
    public func ensure(invite: String?) async throws -> MeResponse? {
        guard policy == .open else { return nil }
        if tokens.load() != nil, let me = try await api.me() { return me }
        tokens.clear()
        _ = try await api.join(invite: invite)
        return try await api.me()
    }
}
