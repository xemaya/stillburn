// The back scripts (C) against the web oracle, on the Stage harness: each runs with a walk's answers at the walk
// policy's times (architecture 5.1) and must write the walk golden's lines, time for time (5.4). A test that replays
// the walk's tape (BackWorld) also writes its `api` and `store` lines, as WalkRunner does; WalkTests runs the whole
// walks once B's front scripts land.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
@testable import StillburnTestSupport

// MARK: - F02: the reading and the send-off

/// F02's matter, its line and her chart (walks/F02.json: born 1994-03-02, love / left).
private let f02Line = "The one above you takes your work into rooms you are not in, and you have gone quiet."
private let f02Told = "SENTINEL-TOLD the matter in her words"

/// F02 from the sky to the lamp at rest: the reading, the send-off, the first lamp kept (pending-lamp) and resting,
/// on F02's own tape from its restate on.
@Test func theSkyTheReadingTheSendOffAndTheFirstLampWriteF02sLines() async throws {
    let h = Harness()
    let (world, read) = try await f02FirstNight(h, "F02")
    let rd = try #require(read)
    #expect(rd.remedy == .sendoff && rd.source == "model" && rd.lot.number == 54)
    #expect(world.api.failures.isEmpty, "\(world.api.failures)")
    #expect(world.phone.get().lamp?.id == TapeAPI.uuid(3))

    let want = try goldenLines("F02", from: "109696  screen centred", through: "157247  park", api: true)
    let got = pendingLamp(Array(h.lines.drop { $0 != "109696  screen centred" }))
    #expect(want.count == 93)
    #expect(got == want, "\(firstDifference(got, want))")
}

/// F02's first night from the sky to the lamp at rest, on walk `id`'s tape (F02, or a walk whose first launch is
/// F02's): the world it ran in, and the reading. The restate hands out the matter's id (<id:2>), so the reading and the
/// lamp send it as the web did; the asking screens' requests between them are not the back's.
func f02FirstNight(_ h: Harness, _ id: String, door: Door = .love, shadow: ShadowKey = .left,
                   object: WarmObject = .lamp) async throws -> (BackWorld, StoredReading?) {
    let walk = try Walk.load(id)
    let sealed = try #require(DayKey(String(walk.start.prefix(10))))
    let world = try await BackWorld.make(h, walk, keep: { i, _ in i == 16 || (21...26).contains(i) }) { api in
        _ = try await api.restate(RestateRequest(door: door, shadow: shadow, text: f02Told, today: sealed))
    }
    // The tap on the sealed matter's screen that sends the reading: where the back's part starts.
    let golden = try walk.golden().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let sent = try #require(golden.firstIndex { $0.contains("  api POST /api/reading ") })
    let tapped = try #require(golden[..<sent].last { $0.hasSuffix("  tap") })
    let start = try #require(Double(tapped.split(separator: " ")[0]))
    let birth = try #require(DayKey("1994-03-02"))
    let (natal, guardian) = Rules.chartOf(birth: birth)
    let chart = Chart(birth: birth, natal: natal, guardian: guardian)
    world.phone.set { $0.chart = chart }
    h.replies = { p in policyReply(p, ring: 1.2, natal: natal) }
    h.events = { p in policyEvents(p) }

    let read = Box<StoredReading>()
    await h.run { () async throws in
        // The sealed matter's screen, which fades for 560 ms when the sky comes (asking.js confirm, then main.js).
        _ = try await h.stage.screen()
        try await h.stage.wait(start)
        let warm = Warm(bucket: .long, ms: 4200, object: object, first: nil, switched: false)
        let out = try await world.flow.turnAndRead(chart: chart, warm: warm, door: door, shadow: shadow, text: f02Told, line: f02Line,
                                                   plan: .plain, matter: TapeAPI.uuid(2), sealed: sealed, ai: true)
        guard case .reading(let rd) = out else { return }
        read.value = rd
        try await world.flow.clearing(rd.remedy, line: f02Line, guardian: chart.guardian)
        try await world.flow.firstLamp(reading: rd, warm: warm)
    }
    return (world, read.value)
}

struct ActCase: Sendable, CustomTestStringConvertible {
    let walk: String
    let door: Door
    let shadow: ShadowKey
    let object: WarmObject
    let remedy: Remedy
    var testDescription: String { "\(walk) \(remedy)" }
}

/// F17, each remedy act: from the sky to the first lamp at rest, the act the object she took foretells (or the
/// shadow's first), with the hold, the one touch, the swipe or the gather the walk policy gives it.
@Test(arguments: [
    ActCase(walk: "F17a", door: .work, shadow: .above, object: .paper, remedy: .burn),
    ActCase(walk: "F17b", door: .work, shadow: .above, object: .key, remedy: .seal),
    ActCase(walk: "F17c", door: .love, shadow: .left, object: .thread, remedy: .untie),
    ActCase(walk: "F17d", door: .work, shadow: .season, object: .lamp, remedy: .lamp),
    ActCase(walk: "F17e", door: .love, shadow: .left, object: .key, remedy: .sendoff),
    ActCase(walk: "F17f", door: .myself, shadow: .fear, object: .key, remedy: .callback),
    // F13b: the reading answered 500, so the phone's own reading (source offline), and the shadow's first act.
    ActCase(walk: "F13b", door: .love, shadow: .left, object: .lamp, remedy: .sendoff),
])
func eachRemedyActWritesItsWalksLines(_ c: ActCase) async throws {
    let h = Harness()
    let (world, read) = try await f02FirstNight(h, c.walk, door: c.door, shadow: c.shadow, object: c.object)
    #expect(read?.remedy == c.remedy)
    #expect(world.api.failures.isEmpty, "\(world.api.failures)")
    let golden = try Walk.load(c.walk).golden().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let from = try #require(golden.first { $0.hasSuffix("  screen centred") && golden.contains($0) && $0 > "" && golden.firstIndex(of: $0)! > golden.firstIndex { $0.contains("  api POST /api/reading ") }! })
    let want = try goldenLines(c.walk, from: from, through: "  park", api: true)
    let got = pendingLamp(Array(h.lines.drop { $0 != from }))
    #expect(want.count > 60 && got == want, "\(firstDifference(got, want))")
}

/// N02, the second night: worse, so the send-off again, a few words given to the lamp, the lamp tended, and rest. The
/// phone is as the first night left it; the second launch's boot (B's) is primed, then nightly runs on N02's tape.
@Test func theSecondNightWritesN02sLines() async throws {
    let first = Harness()
    let (night1, _) = try await f02FirstNight(first, "N02")
    let state = night1.phone.get()
    let lamp = try #require(state.lamp)
    // Where the first launch parked, to the fraction of a ms the web's clock carries into the second.
    let parked = first.clock.now

    let h = Harness()
    let world = try await BackWorld.make(h, try Walk.load("N02"), keep: { i, _ in i == 16 || i >= 27 }, phone: state) { api in
        _ = try await api.restate(RestateRequest(door: .love, shadow: .left, text: f02Told, today: DayKey("2026-12-10")))
        _ = try await api.me()
    }
    let gift = "SENTINEL-GIFT the meeting ran long and I said nothing again"
    answer(h, [.choose("worse"), .tap, .swipe, .text(gift), .hold(nil), .tap])
    await h.run { () async throws in
        // The second launch: the next evening at 21:45, as the walk's `advance` (stage time runs on).
        try await h.stage.wait(parked)
        world.day.advance(days: 1, at: DateComponents(hour: 21, minute: 45))
        _ = try await world.flow.nightly(lamp)
    }
    #expect(world.api.failures.isEmpty, "\(world.api.failures)")
    #expect(world.phone.get().lamp?.night == 2)

    let want = renumbered(try goldenLines("N02", from: "157247  screen night", through: "194223  park", api: true))
    let got = renumbered(Array(h.lines.drop { $0 != "157247  screen night" }))
    #expect(want.count == 71)
    #expect(got == want, "\(firstDifference(got, want))")
}

/// The nights walks whose first launch is F02's: every later launch, the back's part of it (nightly), on a fresh
/// harness from the phone and the moment the launch before it left, its boot (B's) primed, must write that launch's
/// golden lines. A launch that stops at a prompt is compared up to its last line.
@Test(arguments: ["N01", "N03", "N04", "N05", "N07", "N08", "N09", "N10", "N12", "N13", "N15"])
func everyLaterNightWritesItsWalksLines(_ id: String) async throws {
    let walk = try Walk.load(id)
    let first = Harness()
    let (night1, _) = try await f02FirstNight(first, id)
    var state = night1.phone.get()
    var start = first.clock.now
    let tape = try Tape.load(id)
    let sealed = try #require(DayKey(String(walk.start.prefix(10))))
    let golden = try walk.golden().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let relaunches = golden.indices.filter { golden[$0].hasSuffix("  relaunch") }
    #expect(relaunches.count == walk.launches.count - 1)
    // Each launch's calls, in tape order: as many as the golden has `api` lines between its relaunch and the next.
    let bounds = [0] + relaunches + [golden.count]
    let counts = zip(bounds, bounds.dropFirst()).map { a, b in golden[a..<b].filter { $0.contains("  api ") }.count }
    let firsts = counts.indices.map { counts[..<$0].reduce(0, +) }
    #expect(counts.reduce(0, +) == tape.calls.count)

    for (k, launch) in walk.launches.enumerated().dropFirst() {
        let calls = firsts[k]..<(firsts[k] + counts[k])
        let h = Harness()
        let world = try await BackWorld.make(h, walk, keep: { i, _ in i == 16 || calls.contains(i) }, phone: state) { api in
            _ = try await api.restate(RestateRequest(door: .love, shadow: .left, text: f02Told, today: sealed))
            _ = try await api.me()
        }
        answer(h, launch.answers)
        let lamp = try #require(state.lamp, "\(id) launch \(k + 1): no lamp")
        let advances = walk.launches[1...k].compactMap(\.advance)
        await h.run { () async throws in
            try await h.stage.wait(start)
            for a in advances { world.day.advance(days: a.days, at: a.at.flatMap(WalkDayClock.time)) }
            _ = try await world.flow.nightly(lamp)
        }
        #expect(world.api.failures.isEmpty, "\(id) launch \(k + 1): \(world.api.failures)")

        // The launch's lines in the golden, after its boot's own (relaunch, the dust, GET /api/me).
        let end = k < relaunches.count ? relaunches[k] : golden.count
        let launchLines = Array(golden[relaunches[k - 1]..<end])
        let boot = try #require(launchLines.firstIndex { $0.contains("  api GET /api/me ") })
        var want = renumbered(withoutThePreviewNote(Array(launchLines[(boot + 1)...]).filter { !$0.isEmpty }))
        var got = renumbered(h.lines)
        if launch.until != "park" {
            // Stopped at a prompt: the web's lines end there, and the doors after a closed lamp are B's.
            let n = min(got.count, want.count)
            got = Array(got.prefix(n))
            want = Array(want.prefix(n))
        }
        #expect(!want.isEmpty && got == want, "\(id) launch \(k + 1): \(firstDifference(got, want))")
        state = world.phone.get()
        start = h.clock.now
    }
}

/// Replies by the walk policy to a walk's answers, in order: the ui primitives by WalkPolicy, the back's gestures by
/// policyReply (B's gesture policies are not ported yet).
func answer(_ h: Harness, _ answers: [WalkAnswer]) {
    let queue = Box<[WalkAnswer]>()
    queue.value = answers
    let stage = h.stage
    h.replies = { p in
        guard var left = queue.value, !left.isEmpty else { return nil }
        let a = left.removeFirst()
        queue.value = left
        switch a {
        case .swipe, .hold, .gather, .trace: return policyReply(p)
        default: return try? WalkPolicy.plan(p, answer: a, stage: stage)
        }
    }
    h.events = { p in policyEvents(p) }
}

/// Ids numbered again by their first appearance in these lines alone: a golden numbers them over the whole walk.
func renumbered(_ lines: [String]) -> [String] {
    var seen: [String: Int] = [:]
    let re = try! NSRegularExpression(pattern: "<id:[0-9]+>")
    return lines.map { line in
        let ns = line as NSString
        let found = re.matches(in: line, range: NSRange(location: 0, length: ns.length))
        for m in found where seen[ns.substring(with: m.range)] == nil { seen[ns.substring(with: m.range)] = seen.count + 1 }
        var out = line
        for m in found.reversed() {
            out = (out as NSString).replacingCharacters(in: m.range, with: "<id:\(seen[ns.substring(with: m.range)]!)>")
        }
        return out
    }
}

/// Without consent nothing is asked and the phone reads alone (`local`); the line is the rules' only.
@Test func withoutConsentTheReadingIsThePhonesOwn() async throws {
    let walk = try Walk.load("F02")
    let h = Harness()
    let api = BackAPI(reading: nil)
    let flow = try backFlow(h, walk, api)
    let birth = try #require(DayKey("1994-03-02"))
    let (natal, guardian) = Rules.chartOf(birth: birth)
    h.replies = { p in policyReply(p, ring: 0.01, natal: natal) }
    let r = await h.run { () async throws -> ReadingOutcome in
        try await flow.turnAndRead(chart: Chart(birth: birth, natal: natal, guardian: guardian), warm: nil, door: .love, shadow: .left,
                                   text: "words", line: f02Line, plan: .plain, matter: nil,
                                   sealed: try #require(DayKey("2026-12-10")), ai: false)
    }
    guard case .reading(let rd)? = try r?.get() else {
        Issue.record("no reading: \(String(describing: r))")
        return
    }
    #expect(api.asked.isEmpty)
    #expect(rd.source == "local")
    #expect(h.lines.contains { $0.hasSuffix("event reading grade=hand lot=54 source=local") })
    // A let-go too slow to count turns the sky at 0.6 deg/ms (fx.js drag).
    let spin = try #require(h.lines.first { $0.contains("fx spin #1 ") })
    let plan = RingSpin.plan(fromDeg: RingSpin.angle(for: natal), target: 19, velocity: 0.6, reduced: false)
    #expect(spin.hasSuffix("fx spin #1 -200 \(JSNumber.format(plan.endDeg)) \(JSNumber.format(plan.ms))"))
}

/// The server caught her words: no reading, nothing composed, no event.
@Test func theServersCrisisEndsTheReading() async throws {
    let walk = try Walk.load("F02")
    let h = Harness()
    let flow = try backFlow(h, walk, BackAPI(reading: .crisis(matter: nil)))
    let birth = try #require(DayKey("1994-03-02"))
    let (natal, guardian) = Rules.chartOf(birth: birth)
    h.replies = { p in policyReply(p, ring: 1.2, natal: natal) }
    let r = await h.run { () async throws -> ReadingOutcome in
        try await flow.turnAndRead(chart: Chart(birth: birth, natal: natal, guardian: guardian), warm: nil, door: .love, shadow: .left,
                                   text: "words", line: f02Line, plan: .plain, matter: nil,
                                   sealed: try #require(DayKey("2026-12-10")), ai: true)
    }
    #expect(try r?.get() == .crisis)
    #expect(!h.lines.contains { $0.contains("event reading") })
    #expect(!h.lines.contains { $0.contains("screen scroll.reading") })
}

// MARK: - The harness of these tests

/// The API here: one answer for `reading` (nil: offline), NullAPI for the rest. Keeps what was asked.
// The review of 2026-12-10 (C05, C11): night 1's lightLamp failed and waits in the outbox, so night 2 reads the lamp
// without a server id. Mid-night the outbox's lightLamp is answered and gives the phone's lamp its id. When she tends,
// the tend goes out with that id and the phone keeps it: nothing waits as "no lamp id", the server counts night 2, and
// the next night is the third.
@Test func anIDGivenMidNightIsKeptAndTheTendCarriesIt() async throws {
    let h = Harness()
    let day = WalkDayClock(start: Date(timeIntervalSince1970: 1_796_938_200), zone: TimeZone(identifier: "UTC")!, clock: h.clock)
    let tokens = MemoryTokenStore(), phone = MemoryPhoneStore()
    let server = FakeServer(FakeServerConfig(ai: false), day: day, clock: h.clock, tokens: tokens, oracle: .standIn)
    _ = try await server.join(invite: FakeServer.inviteCode)
    let outbox = Outbox(store: MemoryOutboxStore(), api: server, day: day)
    outbox.attach(phone: phone)
    let services = Services(api: server, tokens: tokens, phone: phone, outbox: outbox, day: day, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                            languages: ["en-US"], session: .invite)
    let flow = Flow(stage: h.stage, services: services, flags: FlowFlags())
    let today = Civil.night(of: day.now(), in: day.zone)
    let lot = ReadingLot(number: 46, upper: 0, lower: 0, moving: 0, lines: [], grade: .tight, name: "", poem: [], gradeName: "",
                         clause: "")
    let composed = ComposedReading(sealedDay: Rules.addDays(today, -1), dateLabel: "", line: "Her line.", lot: lot, block: .hiddenHand,
                                   blockName: "", verdict: [], special: nil, still: false, loosen: Loosen(night: 5, kind: .origin),
                                   loosenText: "", when: nil, between: nil, remedy: .seal, foretold: nil, guardianLine: "",
                                   bija: "", byChart: "", door: .work, shadow: .above, source: "local")
    let reading = StoredReading(composed, plan: .plain, matter: nil, mark: nil)
    // Night 1: lit on the phone, its lightLamp failed and was queued.
    let lamp = StoredLamp(id: nil, night: 1, lastDay: Rules.addDays(today, -1), lastAt: 0, vow: nil, reading: reading)
    phone.set { $0.lamp = lamp }
    let request = LampRequest(sealedDay: reading.sealedDay, door: reading.door, shadow: reading.shadow, block: reading.block,
                              remedy: reading.remedy, lot: reading.lot.number, grade: reading.lot.grade,
                              loosenNight: reading.loosen.night, matter: reading.matter)
    outbox.enqueue(.lightLamp(request, lamp: lamp.local, at: day.now()))
    // Night 2 reads the lamp as it stands: no id. Then the outbox's lightLamp is answered (the minute tick, a return).
    let read = try #require(phone.get().lamp)
    #expect(await outbox.flush(force: true) == [.lightLamp: 1])
    let id = try #require(phone.get().lamp?.id)
    // She tends.
    let tended = try #require(try await h.run { try await flow.countNight(read, today, day.now()) }?.get())
    #expect(tended.id == id && tended.night == 2)
    #expect(phone.get().lamp?.id == id && phone.get().lamp?.night == 2 && phone.get().lamp?.lastDay == today)
    #expect(outbox.isEmpty && !outbox.dropped.contains { $0.1 == "no lamp id" })
    #expect(try await server.me()?.litLamp?.night == 2)
    // The next night counts as the third.
    let third = try #require(try await h.run { try await flow.countNight(tended, Rules.addDays(today, 1), day.now().addingTimeInterval(86_400)) }?.get())
    #expect(third.night == 3 && phone.get().lamp?.id == id)
    #expect(try await server.me()?.litLamp?.night == 3)
}

nonisolated final class BackAPI: StillburnAPI, @unchecked Sendable {
    private let lock = NSLock()
    private let null = NullAPI()
    private let readingAnswer: ReadingResult?
    private var readings: [ReadingRequest] = []

    init(reading: ReadingResult?) { readingAnswer = reading }

    var asked: [ReadingRequest] { lock.withLock { readings } }

    func health() async throws -> HealthResponse { try await null.health() }
    func join(invite: String?) async throws -> SessionResponse { try await null.join(invite: invite) }
    func me() async throws -> MeResponse? { try await null.me() }
    func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse { try await null.answerNotice(r) }
    func setProfile(_ r: ProfileRequest) async throws { try await null.setProfile(r) }
    func restate(_ r: RestateRequest) async throws -> RestateResult { try await null.restate(r) }
    func reading(_ r: ReadingRequest) async throws -> ReadingResult {
        lock.withLock { readings.append(r) }
        guard let readingAnswer else { return try await null.reading(r) }
        return readingAnswer
    }
    func lightLamp(_ r: LampRequest) async throws -> LampLitResponse { try await null.lightLamp(r) }
    func tend(_ r: TendRequest) async throws -> TendResult { try await null.tend(r) }
    func close(_ r: CloseRequest) async throws -> CloseResponse { try await null.close(r) }
    func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse { try await null.verifyPurchase(signedTransaction) }
    func record(_ e: FunnelEvent) async { await null.record(e) }
    func deleteAccount() async throws { try await null.deleteAccount() }
    func logout() async throws { try await null.logout() }
    #if DEBUG
    func giftLamp() async throws -> GiftResponse { try await null.giftLamp() }
    #endif
}

/// A Flow on the harness's stage, its day clock at the walk's start and zone.
func backFlow(_ h: Harness, _ walk: Walk, _ api: StillburnAPI, phone: PhoneStore = MemoryPhoneStore(),
              day given: WalkDayClock? = nil) throws -> Flow {
    let day = try given ?? WalkDayClock(start: walk.startDate, zone: walk.timeZone, clock: h.clock)
    let services = Services(api: api, tokens: MemoryTokenStore(), phone: phone,
                            outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day), day: day, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront(walk.storefront),
                            languages: walk.languages, session: .invite)
    return Flow(stage: h.stage, services: services, flags: FlowFlags())
}

/// The walk policy's reply to a prompt (policy/index.mjs), for the kinds the back meets: a tap, a click, the ring let
/// go at `ring` deg/ms from her star, the send-off's swipe past 70 (the 8th frame after the press), a hold of ms + 50.
func policyReply(_ p: Prompt, ring: Double = 1.2, natal: Int = 0) -> (Reply, StageMS)? {
    switch p.ask {
    case .tap(_, let delay): return (.tap, max(p.armAt, p.at + delay + 900))
    case .clicked: return (.done, p.at + 1200)
    case .ring: return (.velocity(degPerMs: ring, releaseDeg: RingSpin.angle(for: natal)), p.at + 1000)
    case .swipe: return (.done, p.at + 600 + 16 * 8)
    case .hold(_, let ms, _): return (.held([ms + 50]), p.at + 600 + 16 * (ms / 16).rounded(.up))
    // back.mjs: held to the end of the hold, the lights not all home.
    case .gather(_, let ms): return (.done, p.at + 600 + 16 * (ms / 16).rounded(.up))
    default: return nil
    }
}

/// The presses before a reply (policy/index.mjs): one press at +600.
func policyEvents(_ p: Prompt) -> [(GestureEvent, StageMS)] {
    switch p.ask {
    case .swipe: return [(.down, p.at + 600)]
    // ui.js hold: a progress each frame until the frame where it is done (the reply's).
    case .hold(_, let ms, _):
        let frames = Int((ms / 16).rounded(.up))
        return [(.down, p.at + 600)] + (1..<max(1, frames)).map { k in (.progress(16 * Double(k) / ms), p.at + 600 + 16 * Double(k)) }
    case .gather: return [(.down, p.at + 600), (.progress(0), p.at + 616)]
    default: return []
    }
}

/// The answer the oracle's server gave to the walk's first call on `path` (tapes/<id>.json), decoded as the client does.
func tapeAnswer<T: Decodable>(_ id: String, _ path: String, as: T.Type) throws -> T {
    let url = Walk.directory.appendingPathComponent("tapes/\(id).json")
    let tape = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    let calls = try #require(tape["calls"] as? [[String: Any]])
    let call = try #require(calls.first { $0["path"] as? String == path })
    let body = try JSONSerialization.data(withJSONObject: try #require(call["response"]), options: [.sortedKeys])
    return try JSONDecoder().decode(T.self, from: body)
}

/// The golden's lines (trimmed) from the line `from` through the first line after it ending in `through`; without
/// the request log's `api` lines unless `api`.
func goldenLines(_ id: String, from: String, through: String, api: Bool = false) throws -> [String] {
    let all = try Walk.load(id).golden().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let a = try #require(all.firstIndex(of: from), "\(from) is not in \(id)'s golden")
    let b = try #require(all[a...].firstIndex { $0.hasSuffix(through) }, "\(through) is not in \(id)'s golden")
    return all[a...b].filter { line in
        let text = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true).dropFirst().first ?? ""
        return api || !text.trimmingCharacters(in: .whitespaces).hasPrefix("api ")
    }
}

/// Deviation pending-lamp: the app keeps the lamp before lightLamp and fills its id in after; the web keeps it once,
/// after. The `store lamp` just before `api POST /api/lamp` moves after it, where the id's own `store lamp`, if there
/// is one, stands for both (LEAD REQUEST C-15 asks WalkTests for the same rule).
func pendingLamp(_ lines: [String]) -> [String] {
    var out = lines
    var i = 0
    while i + 1 < out.count {
        guard out[i].hasSuffix("  store lamp"), out[i + 1].contains("  api POST /api/lamp ") else {
            i += 1
            continue
        }
        let pending = out.remove(at: i)
        if !(i + 1 < out.count && out[i + 1].hasSuffix("  store lamp")) { out.insert(pending, at: i + 1) }
        i += 2
    }
    return out
}

/// A value a test's run hands back to the test.
final class Box<T> {
    var value: T?
}

/// A back-script test's world: the walk's tape, the calls `keep` picks, replayed by TapeAPI, so every request is
/// matched with the web's as WalkTests will; its `api` lines and the phone's `store` lines go to the harness's
/// transcript, as WalkRunner writes them. `prime` runs first, unrecorded: requests whose answers hand out the ids the
/// test's requests then carry.
final class BackWorld {
    let flow: Flow
    let api: TapeAPI
    let phone: PhoneStore
    let day: WalkDayClock

    private init(flow: Flow, api: TapeAPI, phone: PhoneStore, day: WalkDayClock) {
        self.flow = flow; self.api = api; self.phone = phone; self.day = day
    }

    static func make(_ h: Harness, _ walk: Walk, keep: (Int, Tape.Call) -> Bool, phone state: PhoneState = PhoneState(),
                     prime: (TapeAPI) async throws -> Void = { _ in }) async throws -> BackWorld {
        let tape = try Tape.load(walk.id)
        let calls = tape.calls.enumerated().filter { keep($0.offset, $0.element) }.map(\.element)
        let log = RequestLog()
        let api = TapeAPI(tape: Tape(id: tape.id, sources: tape.sources, server: tape.server, calls: calls), log: log)
        try await prime(api)
        let logged = LoggedPhoneStore(MemoryPhoneStore(state))
        logged.stage = h.stage
        let stage = h.stage
        log.observe { [weak stage] e in
            let line = "api \(e.method) \(e.path)" + (e.body.map { " " + $0 } ?? "") + " -> \(e.status)"
            MainActor.assumeIsolated { stage?.log(line) }
        }
        let day = WalkDayClock(start: try walk.startDate, zone: try walk.timeZone, clock: h.clock)
        return BackWorld(flow: try backFlow(h, walk, api, phone: logged, day: day), api: api, phone: logged, day: day)
    }
}

/// Deviation storekit-shop: the app's shop has no preview note (VOW.preview, the web's stand-in for the App Store). Its
/// line goes from the web's, with its `on`, and the items after it on that screen are numbered one lower.
func withoutThePreviewNote(_ lines: [String]) -> [String] {
    guard let i = lines.firstIndex(where: { $0.hasSuffix("  + div.note \"\(VOW.preview)\"") }) else { return lines }
    let screenAt = lines[..<i].lastIndex { $0.contains("  screen ") } ?? -1
    let k = lines[(screenAt + 1)...i].filter { $0.contains("  + ") }.count
    let end = lines[(i + 1)...].firstIndex { $0.contains("  screen ") } ?? lines.count
    let re = try! NSRegularExpression(pattern: "#([0-9]+)")
    var out = Array(lines[..<i])
    for line in lines[(i + 1)..<end] {
        let ns = line as NSString
        let refs = re.matches(in: line, range: NSRange(location: 0, length: ns.length))
        if refs.contains(where: { Int(ns.substring(with: $0.range(at: 1))) == k }) { continue }
        var l = line
        for m in refs.reversed() {
            let n = Int(ns.substring(with: m.range(at: 1)))!
            if n > k { l = (l as NSString).replacingCharacters(in: m.range, with: "#\(n - 1)") }
        }
        out.append(l)
    }
    return out + lines[end...]
}

/// The first lines where two transcripts part, for the failure message.
func firstDifference(_ got: [String], _ want: [String]) -> String {
    let parted = zip(got, want).enumerated().first { $0.element.0 != $0.element.1 }?.offset
    guard let i = parted ?? (got.count == want.count ? nil : min(got.count, want.count)) else { return "same" }
    let g = got.dropFirst(max(0, i - 2)).prefix(6).joined(separator: "\n")
    let w = want.dropFirst(max(0, i - 2)).prefix(6).joined(separator: "\n")
    return "line \(i):\n--- got\n\(g)\n--- want\n\(w)"
}
