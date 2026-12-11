// The take (opening.js#take; D's request 11): the object she takes is the grid's `picked`, as the web keeps `.lifted`
// on it under `.objects.taken`, so the frame after the take shows only that object. `picked` is in no signature, so no
// golden can show it: this reads the stage. The guardian's appearing (opening.js#inviteGuardian, 51d7779): F01's lines,
// and the card's flags in the order the views show it by.

import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// Answers each prompt with the next of `answers` by the walk policy: its gesture's events, then its reply.
@MainActor func answerByPolicy(_ h: Harness, _ answers: [WalkAnswer]) {
    let queue = Box<[WalkAnswer]>()
    queue.value = answers
    let replies = Box<[PromptID: (Reply, StageMS)]>()
    replies.value = [:]
    let stage = h.stage
    h.events = { p in
        guard var left = queue.value, !left.isEmpty else { return [] }
        let a = left.removeFirst()
        queue.value = left
        guard let steps = try? WalkPolicy.steps(p, answer: a, stage: stage) else { return [] }
        var out: [(GestureEvent, StageMS)] = []
        for s in steps {
            switch s.what {
            case .event(let e): out.append((e, s.at))
            case .reply(let r): replies.value?[p.id] = (r, s.at)
            }
        }
        return out
    }
    h.replies = { p in replies.value?[p.id] }
}

/// F01's guardian comes up as F01's golden writes it, from the card's screen to the seal: the card added unseen, the
/// light posted with the event, `appearing` 900 ms into it and `awake` when it is done (amitabha's 7.4 s), the
/// flowers falling round the card, parting round its name and words, and settling at the seal.
@MainActor @Test func theGuardianComesUpOutOfItsOwnLightAsF01Says() async throws {
    let h = Harness()
    let flow = h.flow()
    answerByPolicy(h, [.tap, .hold(nil)])
    let want = try goldenLines("F01", from: "47320  screen plate-screen", through: "event seal")
    let birth = try #require(DayKey("1994-03-02"))
    let (natal, guardian) = Rules.chartOf(birth: birth)
    let warm = Warm(bucket: .even, ms: 4200, object: .lamp, first: nil, switched: false)
    let result = await h.run { () async throws in
        // The birth night's screen, which fades for 560 ms when the card's comes (F01: `store chart` at 46760).
        _ = try await h.stage.screen()
        try await h.stage.wait(46760)
        try await flow.inviteGuardian(Chart(birth: birth, natal: natal, guardian: guardian), warm)
    }
    #expect(result.map { if case .success = $0 { true } else { false } } == true)
    // The lines carry the card's flags in order: none when it is added, `appearing #1`, then `awake #1`.
    let got = Array(h.lines.drop { $0 != "47320  screen plate-screen" }.prefix(want.count))
    #expect(want.count == 30 && got == want, "\(firstDifference(got.joined(separator: "\n"), want.joined(separator: "\n")))")
}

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
