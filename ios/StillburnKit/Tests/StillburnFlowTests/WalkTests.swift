// Walks against their goldens (architecture.md 5.5): every walk, in its WalkWorld (a web walk on its tape, an ios walk
// on FakeServer), in render and structure modes, a web walk read through the deviations it shows (GoldenRules:
// pending-lamp, storekit-shop); the walk file model and the dwell rules. The runner's own rules are tried on F16 (ios:
// it parks inside the front scripts) and F02 (web, on its tape).

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// The walks the scripts run as their goldens say, every launch, front and back: KillTests works through these.
nonisolated let runnableWalks: Set<String> = Set(
    ["F01", "F02", "F03", "F04", "F04b", "F05", "F06", "F07", "F07b", "F08", "F09", "F13a", "F13b", "F14", "F14b", "F15",
     "F16", "F20", "F24", "F24b", "F24c", "F24d", "F25", "N01", "N02", "N03", "N04", "N05", "N07", "N09", "N10", "N12",
     "N13", "N15", "N16"]
        + "abcdefghijklmnop".map { "F01\($0)" } + "abcdef".map { "F17\($0)" })

/// A walk that runs to its end but writes its golden only through the last line ending in `through`: why the rest
/// differs. The walk keeps every invariant to its end.
nonisolated let partWalks: [String: (through: String, why: String)] = [
    // The last launch opens on a lamp tied the night before. The web's lamp.js letGo closes it again on the server
    // (a second POST /api/lamp/close) and lets it go; the app's boot reconciles /api/me first (deviation reconcile,
    // contract A.3), sees it tied and lets it go with no request. The tape then wants the close before the next
    // GET /api/me, so that read fails and the doors lose their "A new matter takes a new lamp." note.
    "N08": ("  store lamp past", "reconcile: the web closes a tied lamp again, the app reconciles it with no request"),
]

/// The walks no test of B's runs, each with its reason.
nonisolated let walksNotRun: [String: String] = [:]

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
    let read = GoldenRules.read(golden: try walk.golden(), mine: result.transcript.render(), oracle: walk.oracle)
    let golden = read.golden.joined(separator: "\n"), mine = read.mine.joined(separator: "\n")
    #expect(mine == golden, "\(firstDifference(golden, mine))")
    #expect(Transcript.masked(mine) == Transcript.masked(golden))
}

/// A part walk writes its golden, read through the rules, line for line through its gap's line.
@Test(arguments: partWalks.keys.sorted())
func aWalkMatchesItsGoldenUpToItsGap(_ id: String) async throws {
    let walk = try Walk.load(id)
    let part = try #require(partWalks[id])
    let result = await WalkWorld.runner(for: walk).run()
    #expect(result.outcome == .finished || result.outcome == .parked, "\(id): \(result.outcome)")
    let read = GoldenRules.read(golden: try walk.golden(), mine: result.transcript.render(), oracle: walk.oracle)
    let g = try #require(read.golden.lastIndex { $0.hasSuffix(part.through) }, "\(id): no \(part.through) in the golden")
    let m = try #require(read.mine.lastIndex { $0.hasSuffix(part.through) }, "\(id): no \(part.through) in mine")
    let golden = read.golden[...g].joined(separator: "\n"), mine = read.mine[...m].joined(separator: "\n")
    #expect(mine == golden, "\(id) (\(part.why)): \(firstDifference(golden, mine))")
}

/// Every walk file is run here in full, run to its gap, or said not to be, and why.
@Test func everyWalkIsRunHereOrSaysWhy() throws {
    let ids = Set(try Walk.all().map(\.id))
    let listed = runnableWalks.union(partWalks.keys).union(walksNotRun.keys)
    #expect(ids == listed, "not listed: \(ids.subtracting(listed).sorted()); no walk file: \(listed.subtracting(ids).sorted())")
    #expect(runnableWalks.isDisjoint(with: partWalks.keys) && runnableWalks.isDisjoint(with: walksNotRun.keys))
}

/// C-15: the app's keep before the light moves after it, where the id's own keep stands for both; alone, it moves
/// after the light. C-16: the shop's preview note goes from the web's lines, its `on` with it, and the items after it
/// on its screen are numbered one lower; the next screen is left as it is.
@Test func theDeviationRulesReadOneSideAsTheOtherWrites() {
    let kept = ["  100  store lamp", "  100  api POST /api/lamp {} -> 201", "  100  store lamp", "  100  event lamp night=1"]
    #expect(GoldenRules.pendingLamp(kept) == Array(kept.dropFirst()))
    let lost = ["  100  store lamp", "  100  api POST /api/lamp {} -> 201", "  100  event lamp night=1"]
    #expect(GoldenRules.pendingLamp(lost) == [lost[1], lost[0], lost[2]])
    #expect(GoldenRules.pendingLamp(["  100  store lamp", "  100  api POST /api/lamp/tend {} -> 200"])
        == ["  100  store lamp", "  100  api POST /api/lamp/tend {} -> 200"])

    let shop = ["    10  screen centred", "    10  + div.meta \"m\"", "    10  + div.note \"\(VOW.preview)\"",
                "    10  + div.row [Bring one]", "    70  on #2", "    70  on #3", "    80  chosen #3", "   900  screen centred",
                "   900  + div.note \"x\"", "   950  on #2"]
    #expect(GoldenRules.withoutThePreviewNote(shop) == ["    10  screen centred", "    10  + div.meta \"m\"",
                                                        "    10  + div.row [Bring one]", "    70  on #2", "    80  chosen #2",
                                                        "   900  screen centred", "   900  + div.note \"x\"", "   950  on #2"])
    #expect(GoldenRules.withoutThePreviewNote(Array(shop.prefix(2))) == Array(shop.prefix(2)))

    let read = GoldenRules.read(golden: shop.joined(separator: "\n"), mine: kept.joined(separator: "\n"), oracle: "web")
    #expect(read.applied == ["pending-lamp", "storekit-shop"])
    #expect(GoldenRules.read(golden: shop.joined(separator: "\n"), mine: kept.joined(separator: "\n"), oracle: "ios").applied.isEmpty)
}

@Test func aWalkIsTheSameEveryRun() async throws {
    let walk = try Walk.load("F16")
    let one = await WalkWorld.runner(for: walk).run().transcript.render()
    let two = await WalkWorld.runner(for: walk).run().transcript.render()
    #expect(one == two)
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
    // The third night her guardian is invited, and the main screen opens with her way in.
    #expect(result.stagedStrings.contains(HOME.ask))
    #expect(!result.stagedStrings.contains { $0.isEmpty })
    #expect(result.phone.chart?.birth == DayKey(y: 2008, m: 2, d: 29) && result.phone.invited == true)
}

/// Every walk run here, to its end.
nonisolated let everyWalk: [String] = runnableWalks.union(partWalks.keys).sorted()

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
     {"sheet": "keeping"}, {"phase": "background"}, {"tick": "04:01"}, {"dust": {}}]
    """
    let answers = try JSONDecoder().decode([WalkAnswer].self, from: Data(json.utf8))
    #expect(answers.count == 28)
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
    #expect(answers[27] == .dust)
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
    // The doors (answer 10, after the main screen's way in): four doors, then Not tonight, whose value is nil.
    web.launches[0].answers[10] = .choose("garden")
    result = await WalkWorld.runner(for: web).run()
    #expect(result.outcome == .failed("choose garden: offered work, love, family, myself, nil"))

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
    // The doors and the shadows: love, then one who left, each the second offered.
    byIndex.launches[0].answers[10] = .choose("#1")
    byIndex.launches[0].answers[11] = .choose("#1")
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
