// A stage on virtual time (D; architecture.md 6): catalogue views are staged through the Stage's own primitives, as
// a script would, with time moving only while every task is parked (the walk runner's rule), so fades, reveals and
// plan rows land where they would.

import Foundation
import StillburnFlow

final class StageDriver {
    let clock: VirtualClock
    let stage: Stage

    init(pace: Pace = .normal) {
        clock = VirtualClock(pace: pace)
        stage = Stage(clock: clock, record: false)
    }

    /// Runs `body` as the stage's tracked task until it ends or nothing can move.
    func run(_ body: @escaping () async throws -> Void) async {
        let task = stage.spawn(body)
        var spins = 0
        var idle = 0
        while task.result == nil && spins < 500_000 {
            spins += 1
            if clock.ledger.quiet {
                if clock.advance() { idle = 0; continue }
                idle += 1
                if idle > 50 { return }
            } else {
                idle = 0
            }
            await Task.yield()
        }
    }

    /// Lets `ms` of stage time pass with nothing else happening.
    func pass(_ ms: StageMS) async {
        guard ms > 0 else { return }
        let stage = self.stage
        await run { try await stage.wait(ms) }
    }
}
