// Walks against their goldens (architecture.md 5.5): every walk the ported scripts run, in its WalkWorld (a web walk
// on its tape, an ios walk on FakeServer), in render and structure modes; the walk file model and the dwell rules.
// The runner's own rules are tried on F16 (ios: it parks inside the front scripts) and F02 (web, on its tape).

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// The walks the ported scripts run as their goldens say, every launch: KillTests works through these. It grows with
/// Scripts/ and goes away once every walk runs.
nonisolated let runnableWalks: Set<String> = Set(["F04b", "F07", "F07b", "F09", "F14", "F15", "F16", "F20", "F24", "F24b"] + "abcdefghijklmnop".map { "F01\($0)" })

/// The walk with its first launch only.
func firstLaunch(_ id: String) throws -> Walk {
    var walk = try Walk.load(id)
    walk.launches = [walk.launches[0]]
    return walk
}

/// F16's first launch as its golden writes it: up to and including the park.
func firstLaunchGolden(_ id: String) throws -> String {
    let lines = try Walk.load(id).golden().split(separator: "\n", omittingEmptySubsequences: false)
    let park = try #require(lines.firstIndex { $0.hasSuffix("  park") })
    return lines[...park].joined(separator: "\n") + "\n"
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

@Test(arguments: runnableWalks.sorted())
func aWalkMatchesItsGolden(_ id: String) async throws {
    let walk = try Walk.load(id)
    let result = await WalkWorld.runner(for: walk).run()
    let golden = try walk.golden()
    let mine = result.transcript.render()
    #expect(mine == golden, "\(firstDifference(golden, mine))")
    #expect(result.transcript.structure() == Transcript.masked(golden))
}

@Test func aWalkIsTheSameEveryRun() async throws {
    let walk = try Walk.load("F16")
    let one = await WalkWorld.runner(for: walk).run().transcript.render()
    let two = await WalkWorld.runner(for: walk).run().transcript.render()
    #expect(one == two)
}

/// The walks that run on past the front into C's back scripts, with the last line the front writes in each. Until
/// C's ports land here, the reading's stand-in parks there (Scripts/BackStubs.swift); each walk then moves to
/// runnableWalks.
nonisolated let frontOfWalks: [String: String] = [
    "F01": "104016  remove #3",
    "F02": "109136  remove #3",
    "F03": "109136  remove #3",
    "F04": "114116  remove #3",
    "F05": "117036  remove #3",
    "F06": "112056  remove #3",
    "F08": "109136  remove #3",
]

/// The front scripts write such a walk's golden line for line, through the plan, the last screen before the sky turns.
@Test(arguments: frontOfWalks.keys.sorted())
func aWalkRunsTheFrontAsItsGoldenSays(_ id: String) async throws {
    let walk = try Walk.load(id)
    let result = await WalkWorld.runner(for: walk).run()
    var mine = result.transcript.render().split(separator: "\n").map(String.init)
    #expect(mine.last?.hasSuffix("  park") == true)
    mine.removeLast()
    let golden = try walk.golden().split(separator: "\n").map(String.init)
    #expect(Array(golden.prefix(mine.count)) == mine, "\(firstDifference(golden.joined(separator: "\n"), mine.joined(separator: "\n")))")
    #expect(mine.last?.trimmingCharacters(in: .whitespaces) == frontOfWalks[id])
}

/// A minor is stopped before anything about the birth leaves the phone, and nothing is kept (age-day).
@Test func aMinorIsStoppedAndNothingIsKept() async throws {
    let walk = try Walk.load("F16")
    let result = await WalkWorld.runner(for: walk).run()
    let lines = shape(result.transcript.render().split(separator: "\n"))
    let parks = lines.indices.filter { lines[$0] == "park" }
    #expect(parks.count == 2)
    guard let second = parks.last else { return }
    let stopped = lines[..<second]
    #expect(!stopped.contains("event birth"))
    #expect(!stopped.contains { $0.hasPrefix("api POST /api/profile") || $0.hasPrefix("store chart") })
    #expect(stopped.filter { $0 == "store clear" }.count == 2)
    #expect(lines.filter { $0 == "event birth" }.count == 1)
    #expect(result.stagedStrings.contains("Stillburn is for adults.") && result.stagedStrings.contains("Nothing you entered was kept."))
    #expect(result.stagedStrings.contains("Bring me what weighs on you."))
    #expect(!result.stagedStrings.contains { $0.isEmpty })
    #expect(result.phone.chart?.birth == DayKey(y: 2008, m: 2, d: 29) && result.phone.invited == true)
}

/// Every walk of B's that runs here: to its end, or to where the front ends.
nonisolated let everyWalk: [String] = runnableWalks.union(frontOfWalks.keys).sorted()

/// What the checkpoint saw go wrong while the walk ran.
final class Seen { var problems: [String] = [] }

/// architecture.md 5.5 items 2 and 3: every invariant, and every event's props, over the whole run; StepAlwaysAnswerable
/// just before each answer.
@Test(arguments: everyWalk)
func aWalkKeepsEveryInvariant(_ id: String) async throws {
    let walk = try Walk.load(id)
    let runner = WalkWorld.runner(for: walk)
    let seen = Seen()
    runner.checkpoint = { p, stage, moment in
        if moment == .answering, let why = Invariants.answerable(p, on: stage) { seen.problems.append(why) }
    }
    let r = await runner.run()
    let problems = Invariants.check(r, walk: walk) + seen.problems
    #expect(problems.isEmpty, "\(id):\n\(problems.joined(separator: "\n"))")
}

@Test func everyWalkFileReads() throws {
    let walks = try Walk.all()
    #expect(walks.map(\.id).contains("F16"))
    for w in walks {
        _ = try w.timeZone
        _ = try w.startDate
        _ = try w.stagePace
        #expect(!w.launches.isEmpty, "\(w.id)")
        #expect(["web", "ios"].contains(w.oracle), "\(w.id)")
        #expect((try? w.golden()) != nil, "\(w.id): no golden")
    }
}

/// server.script scripts the oracle's stand-in model (server.mjs, C-22). The tape carries what it answered, so a web walk
/// replays it; FakeServer has no script, so an ios walk may not carry one.
@Test func onlyAWebWalkScriptsTheModel() throws {
    for w in try Walk.all() where w.oracle == "ios" {
        let url = Walk.directory.appendingPathComponent("walks/\(w.id).json")
        let raw = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        #expect((raw["server"] as? [String: Any])?["script"] == nil, "\(w.id): an ios walk with server.script")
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
    var walk = try Walk.load("F02")
    // keeping.js's main view is one choose (C-21): Close is its "close" value.
    walk.launches[0].answers.insert(contentsOf: [.sheet(.keeping), .choose("close")], at: 0)
    let runner = WalkWorld.runner(for: walk)
    let result = await runner.run(toPrompt: 3)
    #expect(result.outcome == .finished)
    let lines = shape(result.transcript.render().split(separator: "\n"))
    let open = try #require(lines.firstIndex(of: "sheet open keeping"))
    let close = try #require(lines.firstIndex(of: "sheet close"))
    let tap = try #require(lines.firstIndex(of: "tap"))
    #expect(open < close && close < tap)
    #expect(lines[open..<close].contains("choose -> Close"))
    #expect(runner.posted.map(\.ask.kind) == ["tap", "choose", "breath"])
}

/// A restart asked for by the flow is the start of a new boot, not the end of the launch (S0 review B2).
@Test func aRestartIsNotTheEndOfALaunch() async throws {
    var walk = try firstLaunch("F16")
    walk.launches[0].answers += walk.launches[0].answers
    let runner = WalkWorld.runner(for: walk)
    let host = runner.host
    _ = host.stage.spawn {
        try await host.stage.wait(50_000)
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
    let walk = try firstLaunch("F16")
    let runner = WalkWorld.runner(for: walk)
    let stage = runner.host.stage
    _ = stage.spawn {
        try await stage.wait(50_000)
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
    let walk = try firstLaunch("F16")
    let runner = WalkWorld.runner(for: walk)
    var seen: [String] = []
    var parkedAt: StageMS?
    runner.checkpoint = { p, _, moment in
        seen.append("\(p.ask.kind) \(moment)")
        if case .parked = p.ask { parkedAt = runner.clock.now }
    }
    let result = await runner.run()
    #expect(result.outcome == .parked)
    let kinds = ["tap", "breath", "tap", "take", "tap", "tap", "dates"]
    #expect(seen == kinds.flatMap { ["\($0) settled", "\($0) answering"] } + ["parked settled"])
    #expect(parkedAt == 45_280)
    #expect(result.transcript.render() == (try firstLaunchGolden("F16")))
}

/// A purchase the paywall cannot make headless: the runner asks the purchases service, as the live view does, and
/// replies with its answer (S0 review C2).
@Test func aBuyGoesThroughThePurchases() async throws {
    var walk = try firstLaunch("F16")
    walk.launches[0].answers.append(.buy(.init(product: .three, outcome: .purchased)))
    let purchases = OneBuy()
    let tokens = MemoryTokenStore()
    let runner = WalkRunner(walk: walk,
                            makeAPI: { day, clock in WalkWorld.api(for: walk, day: day, clock: clock, tokens: tokens, log: nil) },
                            phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(), purchases: purchases,
                            tokens: tokens, invite: WalkWorld.invite(for: walk))
    let stage = runner.host.stage
    var reply: Reply?
    _ = stage.spawn {
        try await stage.wait(50_000)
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
    var walk = try firstLaunch("F16")
    walk.launches[0].answers[0] = .choose("love")
    var result = await WalkWorld.runner(for: walk).run()
    #expect(result.outcome == .failed("expected choose, prompt was tap"))

    var web = try Walk.load("F02")
    web.launches[0].answers[11] = .choose("garden")
    result = await WalkWorld.runner(for: web).run()
    #expect(result.outcome == .failed("choose garden: offered work, love, family, myself"))

    walk = try firstLaunch("F16")
    walk.launches[0].answers.removeLast()
    result = await WalkWorld.runner(for: walk).run()
    #expect(result.outcome == .stuck("quiet; open prompts: dates; no answers left"))

    walk = try firstLaunch("F16")
    walk.launches[0].until = "end"
    result = await WalkWorld.runner(for: walk).run()
    #expect(result.outcome == .failed("parked, the walk said until end"))
}

@Test func choosingByIndexIsTheSame() async throws {
    let named = try Walk.load("F02")
    var byIndex = named
    byIndex.launches[0].answers[11] = .choose("#1")
    byIndex.launches[0].answers[12] = .choose("#1")
    let one = await WalkWorld.runner(for: named).run().transcript.render()
    let two = await WalkWorld.runner(for: byIndex).run().transcript.render()
    #expect(one == two)
}

@Test func runningToAPromptStopsThere() async throws {
    let walk = try Walk.load("F02")
    let runner = WalkWorld.runner(for: walk)
    let result = await runner.run(toPrompt: 2)
    #expect(result.outcome == .finished)
    #expect(runner.posted.map(\.ask.kind) == ["tap", "breath"])
    #expect(runner.host.stage.prompts.isEmpty)
    let lines = result.transcript.render().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    #expect(lines.last == "9480  hint \"Press and hold the light\" @14480")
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

/// The back half's gestures, at the times policy/back.mjs gives them (WalkPolicy+Gestures): the trace lit at its 12th
/// move, a twelfth a frame; the gather held to the frame its ms falls in, its lights not all home (a progress of 0 at
/// the first frame, so callbackAct waits as the web does); the keep at +1200; and a hold of no length done at the press.
@Test func theBackHalfsGesturesKeepTheOraclesTimes() throws {
    let stage = Stage(clock: VirtualClock(), record: false)
    func prompt(_ ask: Ask) -> Prompt { Prompt(id: PromptID(raw: 1), ask: ask, at: 1000, armAt: 1350, sheet: false) }
    let trace = try WalkPolicy.steps(prompt(.trace(mark: 3)), answer: .trace, stage: stage)
    #expect(trace.first == .event(.down, at: 1600) && trace.last == .reply(.done, at: 1792) && trace.count == 13)
    #expect(trace[1] == .event(.progress(1.0 / 12), at: 1616) && trace[11] == .event(.progress(11.0 / 12), at: 1776))
    #expect(try WalkPolicy.steps(prompt(.gather(item: 3, ms: 1000)), answer: .gather, stage: stage)
        == [.event(.down, at: 1600), .event(.progress(0), at: 1616), .reply(.done, at: 2608)])
    #expect(try WalkPolicy.steps(prompt(.keep(mark: 3)), answer: .keep(true), stage: stage) == [.reply(.kept(true), at: 2200)])
    #expect(try WalkPolicy.steps(prompt(.hold(item: 3, ms: 0, accumulate: false)), answer: .hold(nil), stage: stage)
        == [.event(.down, at: 1600), .reply(.held([50]), at: 1600)])
}
