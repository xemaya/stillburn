// The take (opening.js#take; D's request 11): the object she takes is the grid's `picked`, as the web keeps `.lifted`
// on it under `.objects.taken`, so the frame after the take shows only that object. `picked` is in no signature, so no
// golden can show it: this reads the stage.

import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// F01b lifts the thread first and takes the key; F01d lifts the lamp first and takes the paper. Nothing is picked
/// while she lifts; once she has taken one, `picked` is the object taken, not the first lifted.
@MainActor @Test(arguments: [("F01b", WarmObject.key, 1), ("F01d", WarmObject.paper, 3)])
func theObjectTakenIsTheGridsPicked(walk: String, object: WarmObject, index: Int) async throws {
    let runner = WalkWorld.runner(for: try Walk.load(walk))
    var grid: Int?
    var whileLifting: [Int?] = []
    var afterTheTake: (picked: Int?, taken: Bool)?
    runner.checkpoint = { p, stage, _ in
        if case .take(let id) = p.ask {
            grid = id
            whileLifting.append(stage.item(id)?.picked)
        } else if let id = grid, afterTheTake == nil, let item = stage.item(id) {
            afterTheTake = (item.picked, item.flags[.taken] != nil)
        }
    }
    let result = await runner.run()
    #expect(result.outcome == .parked || result.outcome == .finished)
    #expect(result.phone.warm?.object == object)
    #expect(!whileLifting.isEmpty && whileLifting.allSatisfy { $0 == nil }, "nothing is picked while she lifts")
    let after = try #require(afterTheTake)
    #expect(after.taken)
    #expect(after.picked == index)
}
