// Kill and resume (architecture.md 5.6, Swift only): every prompt of every single-launch runnable walk, in its
// WalkWorld. The run is killed at prompt k and relaunched on the same phone store, outbox store, clocks and day.
// S0's check, that the relaunch follows the golden line for line, holds only for a walk that writes nothing to the
// phone; B replaces it with the resume table of design-script 3.8 (where the relaunch starts for the phone state the
// kill left), the server and outbox agreement, single charging and kept purchases.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// A rendered transcript without its times, a hint's `@<time>` written `@t`: the run's shape, wherever it starts.
func shape<S: StringProtocol>(_ lines: [S]) -> [String] {
    lines.map { line in
        var text = Substring(line).drop { $0 == " " }.drop { $0.isNumber }
        if text.hasPrefix("  ") { text = text.dropFirst(2) }
        var s = String(text)
        if s.hasPrefix("hint "), let at = s.range(of: " @", options: .backwards) { s = String(s[..<at.lowerBound]) + " @t" }
        return s
    }
}

@Test func everyPromptOfEveryWalk() async throws {
    for walk in try Walk.all() where walk.launches.count == 1 && runnableWalks.contains(walk.id) {
        let full = WalkWorld.runner(for: walk)
        let whole = await full.run()
        let prompts = full.posted.count
        #expect(prompts > 0, "\(walk.id): no prompt")
        let golden = shape(try walk.golden().split(separator: "\n"))
        #expect(shape(whole.transcript.render().split(separator: "\n")) == golden, "\(walk.id)")

        for k in 1...max(prompts, 1) {
            let runner = WalkWorld.runner(for: walk)
            let killed = await runner.run(toPrompt: k)
            #expect(killed.outcome == .finished, "\(walk.id) k=\(k)")
            #expect(runner.posted.count == k, "\(walk.id) k=\(k)")
            // No dangling prompt or task once killed.
            #expect(runner.host.stage.prompts.isEmpty, "\(walk.id) k=\(k)")
            #expect(runner.host.main == nil, "\(walk.id) k=\(k)")
            #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0, "\(walk.id) k=\(k)")

            let resumed = await runner.relaunch(answers: walk.launches[0].answers, until: walk.launches[0].until)
            #expect(resumed.outcome == whole.outcome, "\(walk.id) k=\(k)")
            #expect(runner.host.stage.prompts.isEmpty, "\(walk.id) k=\(k)")
            #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0, "\(walk.id) k=\(k)")
            #expect(resumed.phone == walk.initialPhone, "\(walk.id) k=\(k)")

            // The relaunch starts where the resume table says (a fresh phone: the doors) and runs as the golden.
            let lines = resumed.transcript.render().split(separator: "\n")
            let relaunches = lines.indices.filter { shape([lines[$0]]) == ["relaunch"] }
            #expect(relaunches.count == 1, "\(walk.id) k=\(k)")
            guard let at = relaunches.last else { continue }
            #expect(shape(Array(lines[(at + 1)...])) == golden, "\(walk.id) k=\(k)")
            // Nothing from the killed run is written after the kill.
            #expect(shape(Array(lines[..<at])) == Array(golden.prefix(at)), "\(walk.id) k=\(k)")
        }
    }
}

@Test func aKilledRunLeavesNoTimerBehind() async throws {
    let walk = try Walk.load("F02")
    let runner = WalkWorld.runner(for: walk)
    _ = await runner.run(toPrompt: 1)
    // Only the cancelled answers' timers could be left; the kill cancels them, so nothing waits on time.
    #expect(runner.clock.pending == 0)
    #expect(!runner.clock.advance())
}

@Test func killingAParkedRunEndsThePark() async throws {
    let walk = try firstLaunch("F16")
    let runner = WalkWorld.runner(for: walk)
    let result = await runner.run()
    #expect(result.outcome == .parked)
    #expect(runner.host.stage.prompts.isEmpty)
    #expect(runner.host.main == nil)
    #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0)
}

/// A kill while the corner sheet is open ends the menu's run too: no prompt, task or menu is left (S0 review B3).
@Test func aKillWithTheSheetOpenLeavesNothing() async throws {
    var walk = try Walk.load("F02")
    // keeping.js's main view is one choose (C-21): Close is its "close" value.
    walk.launches[0].answers.insert(contentsOf: [.sheet(.keeping), .choose("close")], at: 0)
    let runner = WalkWorld.runner(for: walk)
    let killed = await runner.run(toPrompt: 2)
    #expect(killed.outcome == .finished)
    #expect(runner.posted.map(\.ask.kind) == ["tap", "choose"])
    #expect(runner.host.stage.prompts.isEmpty)
    #expect(runner.host.main == nil && runner.host.menu == nil)
    #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0)
}
