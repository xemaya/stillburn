// Walks against their goldens (architecture.md 5.5). S0: S01, the prototype's doors then shadows ported from
// asking.js, on NullAPI, in render and structure modes; the walk file model and the dwell rules. B runs every walk
// here on TapeAPI with the invariants and StringChecks; C adds FakeServer for the ios walks.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// The walks the ported scripts run so far: KillTests works through these. It grows with Scripts/ and goes away once
/// every walk runs.
let runnableWalks: Set<String> = ["S01"]

/// A walk on the services S0 has: NullAPI, the walk's phone, no App Store.
func s0Runner(_ walk: Walk) -> WalkRunner {
    WalkRunner(walk: walk, api: NullAPI(), phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
               purchases: NoPurchases(), tokens: MemoryTokenStore())
}

/// The first lines where two transcripts part, as a short diff, for failure messages (5.5: the first 20 lines).
func firstDifference(_ golden: String, _ mine: String) -> String {
    let a = golden.split(separator: "\n", omittingEmptySubsequences: false)
    let b = mine.split(separator: "\n", omittingEmptySubsequences: false)
    guard let i = (0..<max(a.count, b.count)).first(where: { $0 >= a.count || $0 >= b.count || a[$0] != b[$0] }) else { return "" }
    var out = "@@ line \(i + 1) @@\n"
    for k in i..<min(max(a.count, b.count), i + 20) {
        if k < a.count { out += "-" + a[k] + "\n" }
        if k < b.count { out += "+" + b[k] + "\n" }
    }
    return out
}

@Test func s01MatchesItsGolden() async throws {
    let walk = try Walk.load("S01")
    #expect(walk.oracle == "ios")
    let result = await s0Runner(walk).run()
    #expect(result.outcome == .parked)
    let golden = try walk.golden()
    let mine = result.transcript.render()
    #expect(mine == golden, "\(firstDifference(golden, mine))")
    #expect(result.transcript.structure() == Transcript.masked(golden))
    #expect(result.phone == walk.initialPhone)
    #expect(result.requests.isEmpty)
}

@Test func s01IsTheSameEveryRun() async throws {
    let walk = try Walk.load("S01")
    let one = await s0Runner(walk).run().transcript.render()
    let two = await s0Runner(walk).run().transcript.render()
    #expect(one == two)
}

@Test func s01StagesTheWordsItShows() async throws {
    let walk = try Walk.load("S01")
    let result = await s0Runner(walk).run()
    #expect(result.stagedStrings.contains("Bring me what weighs on you."))
    #expect(result.stagedStrings.contains("Someone gone, and a door still open."))
    #expect(!result.stagedStrings.contains { $0.isEmpty })
    #expect(result.staged.count == 9)
}

@Test func s01SendsItsEvents() async throws {
    let walk = try Walk.load("S01")
    let api = NullAPI()
    let runner = WalkRunner(walk: walk, api: api, phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                            purchases: NoPurchases(), tokens: MemoryTokenStore())
    _ = await runner.run()
    #expect(api.events == [.door(.love, hit: false), .shadow(.love, .left)])
}

@Test func s01LogsRequestsWhenGivenALog() async throws {
    let walk = try Walk.load("S01")
    let log = RequestLog()
    let api = NullAPI(log: log)
    let runner = WalkRunner(walk: walk, api: api, phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                            purchases: NoPurchases(), tokens: MemoryTokenStore(), requestLog: log)
    let result = await runner.run()
    #expect(result.requests.map(\.path) == ["/api/event", "/api/event"])
    let lines = result.transcript.render().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    #expect(lines.contains("2060  api POST /api/event {\"name\":\"door\",\"props\":{\"door\":\"love\",\"hit\":false}} -> 204"))
}

@Test func everyWalkFileReads() throws {
    let walks = try Walk.all()
    #expect(walks.map(\.id).contains("S01"))
    for w in walks {
        _ = try w.timeZone
        _ = try w.startDate
        _ = try w.stagePace
        #expect(!w.launches.isEmpty, "\(w.id)")
        #expect(["web", "ios"].contains(w.oracle), "\(w.id)")
        #expect((try? w.golden()) != nil, "\(w.id): no golden")
    }
}

// MARK: The walk file (5.1)

@Test func walkAnswersReadEveryForm() throws {
    let json = """
    [{"tap": {}}, {"choose": "love"}, {"choose": "#0"}, {"clicked": "Yes"}, {"hold": {}}, {"hold": [600, 800]},
     {"hold": {"presses": [900]}}, {"breath": {"ms": 4200}}, {"take": {"object": "lamp", "first": "key"}},
     {"dates": "1994-03-02"}, {"text": "a few words"}, {"text": null}, {"notice": {"ai": true, "health": false}},
     {"wipe": {}}, {"eyes": {}}, {"ring": {"degPerMs": 0.8}}, {"ring": 0.5}, {"trace": {}}, {"swipe": {}},
     {"gather": {}}, {"keep": true}, {"keep": {}}, {"buy": "purchased"}, {"sheet": {"open": "keeping"}},
     {"sheet": "keeping"}, {"phase": "background"}, {"tick": "04:01"}]
    """
    let answers = try JSONDecoder().decode([WalkAnswer].self, from: Data(json.utf8))
    #expect(answers.count == 27)
    #expect(answers[0] == .tap)
    #expect(answers[1] == .choose("love"))
    #expect(answers[4] == .hold(nil))
    #expect(answers[5] == .hold([600, 800]))
    #expect(answers[6] == .hold([900]))
    #expect(answers[9] == .dates(try #require(DayKey("1994-03-02"))))
    #expect(answers[11] == .text(nil))
    #expect(answers[16] == .ring(degPerMs: 0.5))
    #expect(answers[21] == .keep(true))
    #expect(answers[23] == .sheet(.keeping) && answers[24] == .sheet(.keeping))
    #expect(answers.filter(\.isControl).map(\.kind) == ["sheet", "sheet", "phase", "tick"])
    let again = try JSONDecoder().decode([WalkAnswer].self, from: JSONEncoder().encode(answers))
    #expect(again == answers)
}

/// A buy names its pack (the bare outcome buys pack one); an approval is a step of its own; only the keeping sheet
/// opens from a walk step (S0 review B1, C2).
@Test func walkBuysNameAPackAndOnlyKeepingOrTheMarkOpenFromAStep() throws {
    let json = #"[{"buy": "pending"}, {"buy": {"product": "three", "outcome": "purchased"}}, {"approve": {}}]"#
    let answers = try JSONDecoder().decode([WalkAnswer].self, from: Data(json.utf8))
    #expect(answers == [.buy(.init(product: .one, outcome: .pending)), .buy(.init(product: .three, outcome: .purchased)), .approve])
    #expect(answers.map(\.isControl) == [false, false, true])
    #expect(try JSONDecoder().decode([WalkAnswer].self, from: JSONEncoder().encode(answers)) == answers)
    #expect(throws: (any Error).self) { try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"buy": {"product": "nine", "outcome": "pending"}}"#.utf8)) }
    // C-13: the resting lamp's mark opens from a step too; every other view opens from inside a sheet or a script.
    #expect(try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"sheet": "mark"}"#.utf8)) == .sheet(.mark))
    #expect(try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"sheet": {"open": "mark"}}"#.utf8)) == .sheet(.mark))
    #expect(throws: (any Error).self) { try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"sheet": {"open": "help"}}"#.utf8)) }
    #expect(throws: (any Error).self) { try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"sheet": "notice"}"#.utf8)) }
}

/// The prompt under the sheet is answered after the menu's own run has ended, its dwell counted from then (S0 review B1).
@Test func aSheetStepWaitsForTheSheetToClose() async throws {
    var walk = try Walk.load("S01")
    // keeping.js's main view is one choose (C-21): Close is its "close" value.
    walk.launches[0].answers.insert(contentsOf: [.sheet(.keeping), .choose("close")], at: 0)
    let runner = s0Runner(walk)
    let result = await runner.run()
    #expect(result.outcome == .parked)
    let lines = shape(result.transcript.render().split(separator: "\n"))
    let open = try #require(lines.firstIndex(of: "sheet open keeping"))
    let close = try #require(lines.firstIndex(of: "sheet close"))
    let love = try #require(lines.firstIndex(of: "choose -> Love"))
    #expect(open < close && close < love)
    #expect(lines[open..<close].contains("choose -> Close"))
    #expect(runner.posted.map(\.ask.kind) == ["choose", "choose", "choose", "tap", "parked"])
}

/// A restart asked for by the flow is the start of a new boot, not the end of the launch (S0 review B2).
@Test func aRestartIsNotTheEndOfALaunch() async throws {
    var walk = try Walk.load("S01")
    walk.launches[0].answers += walk.launches[0].answers
    let runner = s0Runner(walk)
    let host = runner.host
    _ = host.stage.spawn {
        try await host.stage.wait(14_000)
        host.flow.requestRestart()
    }
    let result = await runner.run()
    #expect(result.outcome == .parked)
    let lines = shape(result.transcript.render().split(separator: "\n"))
    #expect(lines.filter { $0 == "relaunch" }.count == 1)
    #expect(lines.filter { $0 == "park" }.count == 2)
}

/// lamp.js resting(): a park beside a button that stays live (the mark again) is at rest once no answer is left
/// (S0 review B4).
@Test func aParkBesideAStandingButtonIsAtRest() async throws {
    let walk = try Walk.load("S01")
    let runner = s0Runner(walk)
    let stage = runner.host.stage
    _ = stage.spawn {
        try await stage.wait(14_000)
        guard let s = stage.screens.last else { return }
        let again = stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "The mark", quiet: true, left: false)])))
        try await stage.clicked(again.button(0))
    }
    let result = await runner.run()
    #expect(result.outcome == .parked)
}

/// Snapshots are called with the prompt at rest (arm + 400; a park: posted + 400) and just before each answer, and
/// change nothing in the run (S0 review D3, E2).
@Test func snapshotsAreCalledAtRestAndBeforeEachAnswer() async throws {
    let walk = try Walk.load("S01")
    let runner = s0Runner(walk)
    var seen: [String] = []
    var parkedAt: StageMS?
    runner.checkpoint = { p, _, moment in
        seen.append("\(p.ask.kind) \(moment)")
        if case .parked = p.ask { parkedAt = runner.clock.now }
    }
    let result = await runner.run()
    #expect(result.outcome == .parked)
    #expect(seen == ["choose settled", "choose answering", "choose settled", "choose answering", "tap settled", "tap answering",
                     "parked settled"])
    #expect(parkedAt == 14_000)
    #expect(result.transcript.render() == (try walk.golden()))
}

/// A purchase the paywall cannot make headless: the runner asks the purchases service, as the live view does, and
/// replies with its answer (S0 review C2).
@Test func aBuyGoesThroughThePurchases() async throws {
    var walk = try Walk.load("S01")
    walk.launches[0].answers.append(.buy(.init(product: .three, outcome: .purchased)))
    let purchases = OneBuy()
    let runner = WalkRunner(walk: walk, api: NullAPI(), phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                            purchases: purchases, tokens: MemoryTokenStore())
    let stage = runner.host.stage
    var reply: Reply?
    _ = stage.spawn {
        try await stage.wait(14_000)
        guard let s = stage.screens.last else { return }
        let packs = stage.add(s.main, .packs([]))
        reply = try await stage.ask(.buy(packs: packs.id))
    }
    let result = await runner.run()
    #expect(result.outcome == .parked)
    #expect(purchases.bought == [.three])
    #expect(reply == .bought(.purchased(SignedPurchase(jws: "test", transactionID: 7, product: .three))))
    #expect(result.transcript.render().split(separator: "\n").last?.hasSuffix("buy stillburn.lamp.three -> purchased") == true)
}

/// Purchases that buy at once.
final class OneBuy: Purchases {
    private(set) var bought: [ProductID] = []
    var canMakePayments: Bool { true }
    func offers() async throws -> [PackOffer] { [] }
    func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome {
        bought.append(id)
        return .purchased(SignedPurchase(jws: "test", transactionID: 7, product: id))
    }
    func unfinished() async -> [SignedPurchase] { [] }
    func updates() -> AsyncStream<SignedPurchase> { AsyncStream { $0.finish() } }
    func finish(_ transactionID: UInt64) async {}
}

@Test func walkAnswersRefuseTwoKeys() {
    #expect(throws: (any Error).self) {
        try JSONDecoder().decode(WalkAnswer.self, from: Data(#"{"tap": {}, "choose": "love"}"#.utf8))
    }
}

@Test func aWalkSaysWhatWentWrong() async throws {
    var walk = try Walk.load("S01")
    walk.launches[0].answers[0] = .tap
    var result = await s0Runner(walk).run()
    #expect(result.outcome == .failed("expected tap, prompt was choose"))

    walk = try Walk.load("S01")
    walk.launches[0].answers[0] = .choose("garden")
    result = await s0Runner(walk).run()
    #expect(result.outcome == .failed("choose garden: offered work, love, family, myself"))

    walk = try Walk.load("S01")
    walk.launches[0].answers.removeLast()
    result = await s0Runner(walk).run()
    #expect(result.outcome == .stuck("quiet; open prompts: tap; no answers left"))

    walk = try Walk.load("S01")
    walk.launches[0].until = "end"
    result = await s0Runner(walk).run()
    #expect(result.outcome == .failed("parked, the walk said until end"))
}

@Test func choosingByIndexIsTheSame() async throws {
    var walk = try Walk.load("S01")
    walk.launches[0].answers[0] = .choose("#1")
    walk.launches[0].answers[1] = .choose("#1")
    let result = await s0Runner(walk).run()
    #expect(result.transcript.render() == (try walk.golden()))
}

@Test func runningToAPromptStopsThere() async throws {
    let walk = try Walk.load("S01")
    let runner = s0Runner(walk)
    let result = await runner.run(toPrompt: 2)
    #expect(result.outcome == .finished)
    #expect(runner.posted.map(\.ask.kind) == ["choose", "choose"])
    #expect(runner.host.stage.prompts.isEmpty)
    let lines = result.transcript.render().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    #expect(lines.last == "8640  on #3")
}

@Test func walkDayClockFollowsTheStage() throws {
    let clock = VirtualClock(pace: .fast)
    let start = Date(timeIntervalSince1970: 1_765_420_200) // 2025-12-10 21:30 in New York
    let day = WalkDayClock(start: start, zone: TimeZone(identifier: "America/New_York")!, clock: clock)
    clock.schedule(at: 10_000) {}
    _ = clock.advance()
    #expect(day.now() == start.addingTimeInterval(1.2))
    day.advance(days: 1, at: WalkDayClock.time("04:01"))
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = day.zone
    let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: day.now())
    #expect([c.year, c.month, c.day, c.hour, c.minute] == [2025, 12, 11, 4, 1])
    day.tick(to: WalkDayClock.time("04:00")!)
    let d = cal.dateComponents([.day, .hour, .minute], from: day.now())
    #expect([d.day, d.hour, d.minute] == [12, 4, 0])
    #expect(WalkDayClock.time("24:00") == nil && WalkDayClock.time("4") == nil)
}
