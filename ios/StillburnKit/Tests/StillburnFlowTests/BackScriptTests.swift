// The back scripts (C) against the web oracle, on the Stage harness: each runs with a walk's answers at the walk
// policy's times (architecture 5.1) and must write the walk golden's lines, time for time (5.4). The `api` lines are
// the walk runner's request log and are left out here; WalkTests checks them once the front scripts land.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

// MARK: - F02: the reading and the send-off

/// F02's matter, its line and her chart (walks/F02.json: born 1994-03-02, love / left).
private let f02Line = "The one above you takes your work into rooms you are not in, and you have gone quiet."

@Test func theSkyTheReadingAndTheSendOffWriteF02sLines() async throws {
    let walk = try Walk.load("F02")
    let h = Harness()
    let api = BackAPI(reading: try tapeAnswer("F02", "/api/reading", as: ReadingResult.self))
    let flow = try backFlow(h, walk, api)
    let birth = try #require(DayKey("1994-03-02"))
    let (natal, guardian) = Rules.chartOf(birth: birth)
    let chart = Chart(birth: birth, natal: natal, guardian: guardian)
    h.replies = { p in policyReply(p, ring: 1.2, natal: natal) }
    h.events = { p in policyEvents(p) }

    let r = await h.run { () async throws -> ReadingOutcome in
        // The sealed matter's screen, which fades for 560 ms when the sky comes (asking.js confirm, then main.js).
        _ = try await h.stage.screen()
        try await h.stage.wait(109136)
        let out = try await flow.turnAndRead(chart: chart, warm: Warm(bucket: .long, ms: 4200, object: .lamp, first: nil, switched: false),
                                             door: .love, shadow: .left, text: "SENTINEL-TOLD the matter in her words", line: f02Line,
                                             plan: .plain, matter: "<id:1>", sealed: try #require(DayKey("2026-12-10")), ai: true)
        guard case .reading(let rd) = out else { return out }
        try await flow.clearing(rd.remedy, line: f02Line, guardian: chart.guardian)
        return out
    }
    guard case .reading(let rd)? = try r?.get() else {
        Issue.record("no reading: \(String(describing: r))")
        return
    }
    #expect(rd.remedy == .sendoff && rd.source == "model" && rd.lot.number == 54)
    #expect(api.asked.map(\.matter) == ["<id:1>"])

    let want = try goldenLines("F02", from: "109696  screen centred", through: "149167  remove #5")
    let got = Array(h.lines.drop { $0 != "109696  screen centred" }).map(asTheWebSigns)
    #expect(want.count == 70)
    #expect(got == want, "\(firstDifference(got, want))")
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
func backFlow(_ h: Harness, _ walk: Walk, _ api: StillburnAPI, phone: PhoneStore = MemoryPhoneStore()) throws -> Flow {
    let day = WalkDayClock(start: try walk.startDate, zone: try walk.timeZone, clock: h.clock)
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
    default: return nil
    }
}

/// The presses before a reply (policy/index.mjs): one press at +600.
func policyEvents(_ p: Prompt) -> [(GestureEvent, StageMS)] {
    switch p.ask {
    case .swipe, .hold: return [(.down, p.at + 600)]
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

/// The golden's lines (trimmed) from the line `from` through the first line after it ending in `through`, without
/// the request log's `api` lines.
func goldenLines(_ id: String, from: String, through: String) throws -> [String] {
    let all = try Walk.load(id).golden().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let a = try #require(all.firstIndex(of: from), "\(from) is not in \(id)'s golden")
    let b = try #require(all[a...].firstIndex { $0.hasSuffix(through) }, "\(through) is not in \(id)'s golden")
    return all[a...b].filter { line in
        let text = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true).dropFirst().first ?? ""
        return !text.trimmingCharacters(in: .whitespaces).hasPrefix("api ")
    }
}

/// The lines Content still signs its own way, as the web does (LEAD REQUESTS C-1 and C-9): the paper is
/// `div.paperline "…"`, the reading's chart line `div.meta "…"`. A no-op once the lead's change lands.
func asTheWebSigns(_ line: String) -> String {
    var s = line.replacingOccurrences(of: "  + p.bychart ", with: "  + div.meta ")
    if let r = s.range(of: "  + div.paperline ["), s.hasSuffix("]") {
        s = String(s[..<r.lowerBound]) + "  + div.paperline \"" + String(s[r.upperBound..<s.index(before: s.endIndex)]) + "\""
    }
    return s
}

/// The first lines where two transcripts part, for the failure message.
func firstDifference(_ got: [String], _ want: [String]) -> String {
    let parted = zip(got, want).enumerated().first { $0.element.0 != $0.element.1 }?.offset
    guard let i = parted ?? (got.count == want.count ? nil : min(got.count, want.count)) else { return "same" }
    let g = got.dropFirst(max(0, i - 2)).prefix(6).joined(separator: "\n")
    let w = want.dropFirst(max(0, i - 2)).prefix(6).joined(separator: "\n")
    return "line \(i):\n--- got\n\(g)\n--- want\n\(w)"
}
