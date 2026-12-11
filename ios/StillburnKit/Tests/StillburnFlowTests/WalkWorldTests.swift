// WalkWorld (lead; D's lead request 7): the API, the App Store and the invitation each kind of walk runs with, the
// same for the CLI, the live walks' check and the Desk. Lead-owned.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnWire
import StillburnTestSupport

@Test func aWebWalkReplaysItsTapeAndAnIosWalkMeetsFakeServer() throws {
    let clock = VirtualClock(pace: .normal)
    let day = WalkDayClock(start: Date(timeIntervalSince1970: 0), zone: TimeZone(identifier: "UTC")!, clock: clock)
    let web = try Walk.load("F02"), ios = try Walk.load("F16")
    #expect(web.oracle == "web" && ios.oracle == "ios")
    #expect(WalkWorld.api(for: web, day: day, clock: clock, tokens: MemoryTokenStore(), log: nil) is TapeAPI)
    #expect(WalkWorld.api(for: ios, day: day, clock: clock, tokens: MemoryTokenStore(), log: nil) is FakeServer)
    var tapeless = web
    tapeless.id = "F99"
    #expect(WalkWorld.api(for: tapeless, day: day, clock: clock, tokens: MemoryTokenStore(), log: nil) is NullAPI)
    var neither = ios
    neither.oracle = "none"
    #expect(WalkWorld.api(for: neither, day: day, clock: clock, tokens: MemoryTokenStore(), log: nil) is NullAPI)
    #expect(WalkWorld.purchases(for: web) is FakePurchases)
}

@Test func anInviteWalkIsLaunchedWithAnInvitationItsServerSeats() throws {
    let web = try Walk.load("F02"), ios = try Walk.load("F16")
    #expect(web.server.session == "invite" && ios.server.session == "invite")
    // The tape writes the web's `?i=<code>` as `<invite>`; FakeServer seats only its own code.
    #expect(WalkWorld.runner(for: web).host.flags.invite == "<invite>")
    #expect(WalkWorld.runner(for: ios).host.flags.invite == FakeServer.inviteCode)
    // A live walk launches with the live server's invitation.
    let live = WalkRunner(walk: web, api: NullAPI(), phone: MemoryPhoneStore(web.initialPhone), outbox: MemoryOutboxStore(),
                          purchases: NoPurchases(), tokens: MemoryTokenStore(), invite: "LIVE-SEAT")
    #expect(live.host.flags.invite == "LIVE-SEAT")
    // An open walk is launched with none.
    var open = ios
    open.server.session = "open"
    #expect(WalkWorld.runner(for: open).host.flags.invite == nil)
    #expect(WalkWorld.invite(for: open) == nil)
}

/// C-13: a walk step opens the resting lamp's mark; with no lamp, there is no mark, and the walk says so.
@Test func aMarkStepWithNoMarkFailsTheWalk() async throws {
    var walk = try Walk.load("F16")   // a fresh phone: no lamp, so no mark
    walk.launches[0].answers.insert(.sheet(.mark), at: 0)
    let result = await WalkWorld.runner(for: walk).run()
    #expect(result.outcome == .failed("sheet mark: the lamp gave no mark"))
}

/// Lead request 3 (B): a web walk that matches its golden only through a deviation (F02, pending-lamp) writes it as
/// WalkTests read it, so the live walks run it; one whose run is not compared at all would not.
@Test func aWebWalkMatchesItsGoldenThroughTheDeviationsItShows() async throws {
    let walk = try Walk.load("F02")
    let mine = await WalkWorld.runner(for: walk).run().transcript.render()
    let golden = try walk.golden()
    #expect(mine != golden)
    #expect(GoldenRules.read(golden: golden, mine: mine, oracle: walk.oracle).applied == ["pending-lamp"])
    #expect(await WalkWorld.matchesGolden(walk))
}
