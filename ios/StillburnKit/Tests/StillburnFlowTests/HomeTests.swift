// The main screen (home.js, 51d7779; C) and the lamp's new ends (lamp.js 51d7779): where the lamp stands, how thick the
// dust is, what the screen offers and what it keeps, the dust prompt, and nightly and the shop going back home or on to
// the asking. lines.js lineFor and dust.js dustLevel are A's stand-ins here until A lands.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

private let tonight = DayKey("2026-12-10")!

private extension DayKey {
    func plus(_ n: Int) -> DayKey { Rules.addDays(self, n) }
}

/// A phone lamp sealed on `sealed` (its words are not needed here).
private func lamp(sealed: DayKey, id: String? = "srv-1", night: Int = 1, lastDay: DayKey? = nil, vow: String? = nil) -> StoredLamp {
    let l = ReadingLot(number: 46, upper: 0, lower: 0, moving: 0, lines: [], grade: .tight, name: "", poem: [], gradeName: "",
                       clause: "")
    let c = ComposedReading(sealedDay: sealed, dateLabel: "", line: "Her line.", lot: l, block: .hiddenHand, blockName: "",
                            verdict: [], special: nil, still: false, loosen: Loosen(night: 5, kind: .origin), loosenText: "",
                            when: nil, between: nil, remedy: .seal, foretold: nil, guardianLine: "", bija: "", byChart: "",
                            door: .work, shadow: .above, source: "local")
    return StoredLamp(id: id, night: night, lastDay: lastDay ?? sealed, lastAt: 0, vow: vow,
                      reading: StoredReading(c, plan: .plain, matter: nil, mark: nil))
}

/// The phone after the birth and the guardian's invitation, with the main screen's keys.
private func phone(seen: DayKey? = tonight, dust: Int? = 0, learned: Bool? = nil, homeSeen: Bool? = true,
                   lamp: StoredLamp? = nil, flowersDay: DayKey? = nil) -> PhoneState {
    var s = PhoneState()
    let birth = DayKey("1994-03-02")!
    let (natal, guardian) = Rules.chartOf(birth: birth)
    s.chart = Chart(birth: birth, natal: natal, guardian: guardian)
    s.invited = true
    s.seen = seen
    s.dust = dust
    s.dustLearned = learned
    s.homeSeen = homeSeen
    s.lamp = lamp
    s.flowersDay = flowersDay
    return s
}

/// A Flow on the harness's stage, at 21:30 UTC on `day`, its phone `state`; events are kept by the NullAPI.
@MainActor private func homeFlow(_ h: Harness, _ state: PhoneState, day: DayKey = tonight) -> (Flow, MemoryPhoneStore, NullAPI, Outbox) {
    let api = NullAPI()
    let store = MemoryPhoneStore(state)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    let start = cal.date(from: DateComponents(year: day.y, month: day.m, day: day.d, hour: 21, minute: 30))!
    let clock = WalkDayClock(start: start, zone: TimeZone(identifier: "UTC")!, clock: h.clock)
    let outbox = Outbox(store: MemoryOutboxStore(), api: api, day: clock)
    outbox.attach(phone: store)
    let services = Services(api: api, tokens: MemoryTokenStore(), phone: store, outbox: outbox, day: clock, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                            languages: ["en-US"], session: .invite)
    return (Flow(stage: h.stage, services: services, flags: FlowFlags()), store, api, outbox)
}

/// The walk policy's click on the main screen's one control, `after` ms into its prompt.
private func pick(_ h: Harness, after: StageMS = 1200, dust: ((Prompt) -> (Reply, StageMS)?)? = nil) {
    h.replies = { p in
        if case .choose = p.ask { return (.index(0), p.at + after) }
        if case .dust = p.ask { return dust?(p) }
        return nil
    }
}

private func index(_ lines: [String], _ part: String) -> Int? { lines.firstIndex { $0.contains(part) } }

// MARK: - lampState, dustTonight, the meta

@Test func whereTheLampStandsTonightFollowsHomeJs() {
    let y = tonight.plus(-1)
    #expect(Flow.lampState(nil, tonight) == nil)
    #expect(Flow.lampState(lamp(sealed: tonight), tonight) == LampState(due: false, night: 1))
    #expect(Flow.lampState(lamp(sealed: y, night: 3), tonight) == LampState(due: true, night: 3))
    // The lamp waits through missed nights, however many.
    #expect(Flow.lampState(lamp(sealed: tonight.plus(-40), night: 2), tonight) == LampState(due: true, night: 2))
    #expect(Flow.lampState(lamp(sealed: y, night: 7), tonight) == LampState(due: true, night: 7, seventh: true))
    #expect(Flow.lampState(lamp(sealed: tonight, night: 7), tonight) == LampState(due: false, night: 7))
    #expect(Flow.lampState(lamp(sealed: y, night: 7, vow: "yes"), tonight) == LampState(due: true, night: 7, returnVow: true))
    #expect(Flow.lampState(lamp(sealed: tonight, night: 7, vow: "yes"), tonight) == LampState(due: false, night: 7))
    #expect(Flow.lampState(lamp(sealed: y, night: 7, vow: "no"), tonight)?.letGo == true)
    #expect(Flow.lampState(lamp(sealed: tonight, night: 7, vow: "no"), tonight) == LampState(due: false, night: 7))
}

@Test func theDustIsAsThickAsHerAbsence() {
    // Back the same day: what she left on it.
    #expect(Flow.dustTonight(phone(seen: tonight, dust: 2), tonight) == 2)
    #expect(Flow.dustTonight(phone(seen: tonight, dust: nil), tonight) == 0)
    // Counted from the day she was last on the main screen, else from the lamp's last night.
    #expect(Flow.dustTonight(phone(seen: tonight.plus(-1)), tonight) == 1)
    #expect(Flow.dustTonight(phone(seen: tonight.plus(-3)), tonight) == 2)
    #expect(Flow.dustTonight(phone(seen: tonight.plus(-7)), tonight) == 3)
    #expect(Flow.dustTonight(phone(seen: nil, lamp: lamp(sealed: tonight.plus(-2))), tonight) == 1)
    #expect(Flow.dustTonight(phone(seen: nil), tonight) == 0)
    #expect([0, 1, 2, 3, 6, 7, 30].map(Flow.dustLevel) == [0, 1, 1, 2, 2, 3, 3])
}

@Test func theMetaNamesTheCivilDay() {
    #expect(Flow.homeMeta(tonight, full: false) == "Thursday · December 10")
    #expect(Flow.homeMeta(DayKey("2026-12-24")!, full: true) == "Thursday · December 24 · Full moon")
}

// MARK: - The screen

@MainActor @Test func withNoLampTheWayInIsOffered() async throws {
    let h = Harness()
    let (flow, store, api, _) = homeFlow(h, phone())
    pick(h)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    let lines = h.lines
    #expect(index(lines, "screen home") != nil)
    #expect(index(lines, "+ button.ask \"I have something on my mind\"") != nil)
    #expect(index(lines, "event home dust=0 lamp=none") != nil)
    #expect(api.events.contains(.home(dust: 0, lamp: .none)))
    let choose = try #require(h.posted.first { $0.ask.kind == "choose" })
    #expect(choose.values == ["ask"])
    #expect(store.get().seen == tonight && store.get().dust == 0 && store.get().homeSeen == true)
    // Her matter is never on this screen, and no lamp row.
    #expect(index(lines, "lamp-row") == nil && index(lines, "Her line.") == nil)
}

@MainActor @Test func aLampLitTonightLeavesNothingToChooseAndTheFlowRests() async throws {
    let h = Harness()
    let (flow, _, api, _) = homeFlow(h, phone(lamp: lamp(sealed: tonight)))
    pick(h)
    let got = await h.run { try await flow.home() }
    #expect(got == nil, "parked")
    #expect(h.stage.prompts.contains { if case .parked = $0.ask { return true } else { return false } })
    #expect(!h.posted.contains { $0.ask.kind == "choose" })
    let lines = h.lines
    #expect(index(lines, "div.lamp-row [span.lamp-orb [div.orb.flicker] | span.lamp-text [span.meta \"\(LAMP.meta(1))\" | span.lamp-for \"Lit until tomorrow night\"]]") != nil)
    #expect(index(lines, "button.ask") == nil, "one lamp burns at a time")
    #expect(api.events.contains(.home(dust: 0, lamp: .lit)))
}

@MainActor @Test func aDueLampIsTendedFromItsRow() async throws {
    let h = Harness()
    let (flow, _, api, _) = homeFlow(h, phone(lamp: lamp(sealed: tonight.plus(-3), night: 2)))
    pick(h)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .tend)
    #expect(index(h.lines, "button.lamp-row.due [span.lamp-orb [div.orb.out] | span.lamp-text [span.meta \"Tend the lamp\"]]") != nil)
    #expect(h.posted.first { $0.ask.kind == "choose" }?.values == ["tend"])
    #expect(api.events.contains(.home(dust: 0, lamp: .due)))
}

@MainActor @Test func theRowSaysWhichNightIsDue() async throws {
    for (stored, label, orb) in [(lamp(sealed: tonight.plus(-1), night: 7), "The seventh night", "out"),
                                 (lamp(sealed: tonight.plus(-1), night: 7, vow: "yes"), "Return the vow", "flicker")] {
        let h = Harness()
        let (flow, _, _, _) = homeFlow(h, phone(lamp: stored))
        pick(h)
        _ = await h.run { try await flow.home() }
        #expect(index(h.lines, "button.lamp-row.due [span.lamp-orb [div.orb.\(orb)] | span.lamp-text [span.meta \"\(label)\"]]") != nil, "\(label)")
    }
}

@MainActor @Test func aLampTiedOnTheSeventhNightIsLetGoQuietlyANightLater() async throws {
    let h = Harness()
    let tied = lamp(sealed: tonight.plus(-8), night: 7, lastDay: tonight.plus(-1), vow: "no")
    let (flow, store, _, outbox) = homeFlow(h, phone(lamp: tied))
    pick(h)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask, "no lamp burns: the way in")
    #expect(store.get().lamp == nil)
    #expect(store.get().past == [PastLamp(day: tonight.plus(-8), outcome: .tied)])
    // Its close goes out (queued: the NullAPI is offline), tied on its last night.
    #expect(outbox.records.map(\.kind) == [OutboxRecord.Kind.close])
    #expect(index(h.lines, "event home dust=0 lamp=none") != nil)
}

// MARK: - The dust

@MainActor @Test func thickDustHoldsTheLineBackUntilSheHasClearedIt() async throws {
    let h = Harness()
    let (flow, store, api, _) = homeFlow(h, phone(seen: tonight.plus(-4), dust: nil))
    h.events = { p in
        guard case .dust = p.ask else { return [] }
        return [(.progress(0.5), p.at + 600), (.progress(1), p.at + 1200)]
    }
    pick(h, after: 9000) { p in (.done, p.at + 2600) }
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let dust = try #require(h.posted.first { $0.ask.kind == "dust" })
    guard case .dust(_, let level) = dust.ask else { Issue.record("not the dust"); return }
    #expect(level == 2 && dust.at == screenAt + 700)
    let lines = h.lines
    let hint = try #require(index(lines, "\"Tap lightly\""))
    let sheen = try #require(index(lines, "fx sheen"))
    let line = try #require(index(lines, "+ p.voice.small"))
    #expect(hint < sheen && sheen < line, "the line comes once the card is clean")
    #expect(index(lines, "event dust level=2") != nil && api.events.contains(.dust(level: 2)))
    #expect(store.get().dust == 0 && store.get().dustLearned == true)
    // Level 2: no "There you are." and no flowers.
    #expect(index(lines, "There you are.") == nil && index(lines, "fx flowers") == nil)
}

@MainActor @Test func leavingBeforeTheDustHasFallenKeepsWhatIsLeft() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight.plus(-9), dust: nil))
    h.events = { p in
        guard case .dust = p.ask else { return [] }
        return [(.progress(1.0 / 3), p.at + 600)]
    }
    pick(h, after: 2000) { _ in nil }
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    await h.settle()
    // Two thirds still rest on the card: round(3 x 2/3) = 2. The dust's prompt is taken away with it.
    #expect(store.get().dust == 2 && store.get().dustLearned == nil)
    #expect(!h.stage.prompts.contains { $0.ask.kind == "dust" })
}

@MainActor @Test func aFewSpecksDoNotHoldTheLineBack() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight.plus(-1), dust: nil))
    // Untouched, they drift off 5 s after the card is up and are gone 1.4 s later: then the ask is answered.
    pick(h, after: 9000) { p in (.done, p.at + 6400) }
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let dust = try #require(h.posted.first { $0.ask.kind == "dust" })
    guard case .dust(_, let level) = dust.ask else { Issue.record("not the dust"); return }
    #expect(level == 1 && dust.at == screenAt + 700)
    let lines = h.lines
    let line = try #require(index(lines, "+ p.voice.small"))
    let sheen = try #require(index(lines, "fx sheen"))
    #expect(line < sheen, "the line is there at once")
    #expect(index(lines, "\"Tap lightly\"") == nil && index(lines, "event dust") == nil)
    #expect(store.get().dust == 0 && store.get().dustLearned == nil)
}

@MainActor @Test func leavingBeforeAFewSpecksHaveFallenLeavesThemThere() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight.plus(-1), dust: nil))
    pick(h, after: 3000) { _ in nil }
    _ = await h.run { try await flow.home() }
    await h.settle()
    // Nothing fell: the dust she found stays, its ask is taken away, and no sheen passes.
    #expect(store.get().dust == 1 && !h.lines.contains { $0.contains("fx sheen") })
    #expect(!h.stage.prompts.contains { $0.ask.kind == "dust" })
}

@MainActor @Test func afterALongAbsenceSheIsGreetedAndTheFlowersFall() async throws {
    let h = Harness()
    let (flow, _, _, _) = homeFlow(h, phone(seen: tonight.plus(-12), dust: nil, learned: true))
    pick(h, after: 9000) { p in (.done, p.at + 2000) }
    _ = await h.run { try await flow.home() }
    let lines = h.lines
    // Learned: the hint is there but never shown. Items are numbered in order of appearance on their screen.
    let screen = try #require(lines.lastIndex { $0.hasSuffix("screen home") })
    let hint = try #require(index(lines, "\"Tap lightly\""))
    let n = lines[screen...hint].filter { $0.contains("  + ") }.count
    #expect(n > 0 && !lines.contains { $0.hasSuffix("  on #\(n)") })
    let away = try #require(index(lines, "\"There you are.\""))
    let line = try #require(index(lines, "+ p.voice.small"))
    let flowers = try #require(index(lines, "fx flowers n=44 avoid="))
    #expect(away < line && line < flowers)
}

@MainActor @Test func theFirstVisitSaysSheCanComeWhenSheLikes() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(homeSeen: nil))
    pick(h, after: 9000)
    _ = await h.run { try await flow.home() }
    let lines = h.lines
    let line = try #require(index(lines, "+ p.voice.small"))
    let first = try #require(index(lines, "\"I'm here every night. Come when you like.\""))
    #expect(line < first)
    #expect(store.get().homeSeen == true)
}

@MainActor @Test func theFullMoonsFlowersFallOnceThatDay() async throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    let full = try #require((0..<40).map { tonight.plus($0) }.first { d in
        Rules.isFullMoon(cal.date(from: DateComponents(year: d.y, month: d.m, day: d.d, hour: 21, minute: 30))!)
    })
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: full), day: full)
    pick(h, after: 9000)
    _ = await h.run { () async throws in
        _ = try await flow.home()
        _ = try await flow.home()
    }
    let lines = h.lines
    #expect(lines.filter { $0.contains("fx flowers") }.count == 1)
    #expect(lines.contains { $0.contains("Full moon") })
    #expect(store.get().flowersDay == full)
}

// MARK: - The lamp's ends

@MainActor @Test func nightlyGoesBackHomeAtOnceForALampTendedTonight() async throws {
    let h = Harness()
    let (flow, _, _, _) = homeFlow(h, phone())
    let got = try #require(await h.run { try await flow.nightly(lamp(sealed: tonight)) })
    #expect(try got.get() == .rest)
    #expect(!h.lines.contains { $0.contains("screen") })
}

@MainActor @Test func theShopsBringGoesStraightToTheAskingAndLaterGoesHome() async throws {
    for (k, want) in [(0, NightEnd.bring), (1, NightEnd.rest)] {
        let h = Harness()
        let (flow, _, _, _) = homeFlow(h, phone())
        h.replies = { p in
            if case .choose = p.ask { return (.index(k), p.at + 1200) }
            return nil
        }
        let got = try #require(await h.run { try await flow.shop() })
        #expect(try got.get() == want)
        #expect(h.lines.contains { $0.hasSuffix("event shop choice=\(k == 0 ? "bring" : "later")") })
    }
}
