// The seam between the boot (B) and the lamp (C), as the review of the C and D merges found it: a lamp the server will
// not light must not end the run (C10), and a night whose lamp closed at launch must have the line that no person is
// on the other side (C09). The line is view-only, so no golden can show it: these read the stage.

import Testing
@testable import StillburnFlow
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
