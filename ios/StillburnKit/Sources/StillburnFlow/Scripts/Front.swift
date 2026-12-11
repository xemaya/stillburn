// What the front scripts share (B): api.js's me() and the account it keeps, and Promise.all over fades of two
// lengths. Neither is a web function of its own, so neither carries a marker.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    /// api.js me(): the account, kept as the cache that account.get() reads (`flow.me`). Nil when the server says there
    /// is no account (a 401), which the cache keeps too, as the web; any other failure throws and leaves the cache as it
    /// was.
    @discardableResult func readMe() async throws -> MeResponse? {
        let m = try await s.api.me()
        me = m
        return m
    }

    /// The longer fade of a `Promise.all([vanish(a, 300), ..., vanish(b, 500)])`, started in a tracked task; `faded`
    /// waits for it. The web writes every fade's line at once, before any request it sent just before (an event's)
    /// is answered. Here the task writes its line once this one next waits: after the shorter fades, which follow it,
    /// and, started before that request is sent, ahead of the request's line.
    func fading(_ items: [Item?], ms: StageMS) -> Spawned<Void> {
        let stage = self.stage
        return spawn { try await stage.vanish(items, ms: ms) }
    }

    /// Waits for a fade started with `fading`.
    func faded(_ fade: Spawned<Void>) async throws {
        try await first(fade, fade)
    }

    /// The web's words(): runs of non-space, `s.trim().split(/\s+/).filter(Boolean).length`.
    static func words(_ s: String) -> Int {
        JS.splitSpaces(s).filter { !$0.isEmpty }.count
    }
}
