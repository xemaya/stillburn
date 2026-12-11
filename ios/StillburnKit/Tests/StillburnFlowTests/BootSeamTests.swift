// The seam between the boot (B) and the lamp (C), as the review of the C and D merges found it: a lamp the server will
// not light must not end the run (C10), and a night whose lamp closed at launch must have the line that no person is
// on the other side (C09). The line is view-only, so no golden can show it: these read the stage.

import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// C10: the server answers the first lamp 402, the next lamp is offered and she says Not now. No lamp is kept, on the
/// phone or the server: she rests in the sanctuary, brings something, and is back at the doors (walk F14b, whose golden
/// has the screens).
@MainActor @Test func aLampTheServerWillNotLightIsNotKeptAndSheIsBackAtTheDoors() async throws {
    let runner = WalkWorld.runner(for: try Walk.load("F14b"))
    let result = await runner.run()
    #expect(result.outcome == .finished)
    #expect(result.phone.lamp == nil)
    #expect((result.phone.past ?? []).isEmpty)
    #expect(result.requests.filter { $0.method == "POST" && $0.path == "/api/lamp" }.map(\.status) == [402])
    // The run goes on past the sanctuary: before C10 boot returned there, and "Bring something" led nowhere.
    let lines = result.transcript.render().split(separator: "\n").map(String.init)
    let bring = try #require(lines.firstIndex { $0.hasSuffix("clicked Bring something") })
    #expect(lines[bring...].contains { $0.contains("+ div.doors [") })
    #expect(runner.posted.count == 14)
}

/// The paywall's answer in walk F14b: Not now.
private func notNow(_ walk: Walk) throws -> Int {
    try #require(walk.launches[0].answers.firstIndex { if case .choose("later") = $0 { return true } else { return false } })
}

/// C08 (the review of 2026-12-10, item 5): F14b killed on the paywall after the 402. The lamp is not kept while she
/// decides, and nothing is queued for it: the relaunch opens on the doors, not on a lamp nobody paid for, and the lamp
/// is never asked for again.
@MainActor @Test func aKillOnThePaywallAfterA402KeepsNoLamp() async throws {
    let walk = try Walk.load("F14b")
    let runner = WalkWorld.runner(for: walk)
    let killed = await runner.run(toPrompt: try notNow(walk) + 1)
    #expect(killed.outcome == .finished)
    #expect(killed.phone.lamp == nil)
    #expect(!runner.host.services.outbox.records.contains { $0.kind == .lightLamp })
    let resumed = await runner.relaunch(answers: [], until: "prompt:1")
    let lines = resumed.transcript.render().split(separator: "\n").map(String.init)
    let relaunch = try #require(lines.lastIndex { $0.hasSuffix("relaunch") })
    #expect(lines[relaunch...].contains { $0.contains("+ div.doors [") })
    #expect(!lines[relaunch...].contains { $0.contains("div.orb") })
    #expect(resumed.requests.filter { $0.method == "POST" && $0.path == "/api/lamp" }.map(\.status) == [402])
}

/// C32 (the review of 2026-12-10, item 6): F14b, but she buys one lamp on the paywall. The server counts it, the retry
/// lights the lamp, and the lamp's screen is put back before its words: they and the Rest hint show on a live screen,
/// and she rests with the lamp kept.
@MainActor @Test func aLampBoughtAfterA402IsLitOnItsOwnScreen() async throws {
    var walk = try Walk.load("F14b")
    walk.launches[0].answers = Array(walk.launches[0].answers[..<(try notNow(walk))])
        + [.choose("one"), .buy(WalkAnswer.Buy(outcome: .purchased)), .tap]
    walk.launches[0].until = "park"
    let runner = WalkWorld.runner(for: walk)
    let result = await runner.run()
    #expect(result.outcome == .parked)
    #expect(result.phone.lamp?.id != nil)
    #expect(result.requests.filter { $0.method == "POST" && $0.path == "/api/lamp" }.map(\.status) == [402, 201])
    let lines = result.transcript.render().split(separator: "\n").map(String.init)
    let lit = try #require(lines.firstIndex { $0.contains("api POST /api/lamp ") && $0.hasSuffix("-> 201") })
    let after = Array(lines[lit...])
    let screen = try #require(after.firstIndex { $0.hasSuffix("screen centred") })
    let words = try #require(after.firstIndex { $0.contains("+ p.voice.small") })
    let rest = try #require(after.firstIndex { $0.contains("hint \"\(INLINE.rest)\"") })
    #expect(screen < words && words < rest)
    #expect(after[screen..<words].contains { $0.contains("+ div.orb") })
}

/// C09: N08's last launch opens on a lamp tied the night before. Boot lets it go with no screen of nightly's, so the
/// doors are the night's first screen, and the line is due there until her first answer.
@MainActor @Test func theLineIsDueOnTheDoorsOfANightWhoseLampClosedAtLaunch() async throws {
    let runner = WalkWorld.runner(for: try Walk.load("N08"))
    let result = await runner.run()
    #expect(result.outcome == .finished)
    #expect(result.phone.lamp == nil)
    #expect(runner.host.stage.disclosureAt != nil)
    #expect(runner.host.stage.disclosureEnd == nil)
}
