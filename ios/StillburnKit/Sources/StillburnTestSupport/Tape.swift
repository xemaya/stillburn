// The server answers the web oracle recorded for a walk (B; architecture.md 5.3): tapes/<id>.json.
// S0 stub: the type only, so TapeAPI's declaration compiles.

import Foundation

public struct Tape: Sendable {
    public init() {}
    public static func load(_ id: String) throws -> Tape { fatalError("stream B") }
}
