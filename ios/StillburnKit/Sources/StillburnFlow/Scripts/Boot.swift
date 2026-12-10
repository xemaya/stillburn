// main.js (B). Not Main.swift: SwiftPM takes a file named main.swift, in any letter case, as an executable's entry
// point. S0 placeholder: until B ports main.js boot (design-script 3.8), boot runs the prototype's two screens,
// doors then shadows, and parks.

import Foundation
import StillburnRules

extension Flow {
    /// main.js boot: the only entry point and the only resume (design-script 3.8).
    /// S0 placeholder: the guess is fixed to `work` until A's Rules.guessDoor and B's port of boot land.
    public func boot() async throws {
        let door = try await doors(.work)
        _ = try await shadows(door)
        try await park()
    }
}
