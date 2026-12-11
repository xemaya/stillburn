// The main screen (home.js, 51d7779; C): where the lamp stands, how thick the dust is, what the screen offers and when,
// what it keeps, and the dust, in the order and at the times the oracle records them (B's goldens N04, N12, N13). Then
// the lamp's new ends (lamp.js 51d7779): nightly and the shop going back home or on to the asking.
// lines.js lineFor and dust.js dustLevel are A's, proved by lines.json and dust.json.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

nonisolated private let tonight = DayKey("2026-12-10")!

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

/// The walk policy's click on the main screen's one control, `after` ms after it is asked for; thick dust's ask is
/// answered by `dust`.
private func pick(_ h: Harness, after: StageMS = 1200, dust: ((Prompt) -> (Reply, StageMS)?)? = nil) {
    h.replies = { p in
        if case .clicked = p.ask { return (.done, p.at + after) }
        if case .dust = p.ask { return dust?(p) }
        return nil
    }
}

/// The walk policy's taps on thick dust: one fall each, the first 900 after the ask and then every 600 (B's policy).
private func taps(_ h: Harness, _ falls: [Double]) {
    h.events = { p in
        guard case .dust = p.ask else { return [] }
        return falls.enumerated().map { (.progress($0.element), p.at + 900 + 600 * StageMS($0.offset)) }
    }
}

private func index(_ lines: [String], _ part: String) -> Int? { lines.firstIndex { $0.contains(part) } }
/// The line whose words, after its time, are `words`.
private func index(_ lines: [String], said words: String) -> Int? {
    lines.firstIndex { $0.split(separator: " ").dropFirst().joined(separator: " ") == words }
}
/// The stage time a transcript line was written at.
private func time(_ line: String) -> StageMS? { line.split(separator: " ").first.flatMap { StageMS(String($0)) } }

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
}

@Test func theMetaNamesTheCivilDay() {
    #expect(Flow.homeMeta(tonight, full: false) == "Thursday · December 10")
    #expect(Flow.homeMeta(DayKey("2026-12-24")!, full: true) == "Thursday · December 24 · Full moon")
}

// MARK: - The screen

@MainActor @Test func withNoLampTheWayInIsAskedForOnceTonightsLineIsSaid() async throws {
    let h = Harness()
    let (flow, store, api, _) = homeFlow(h, phone(homeSeen: nil))
    pick(h)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    let lines = h.lines
    // The lines N04 shows, in order.
    let order = [index(lines, said: "screen home"), index(lines, said: "+ button.corner \"Privacy & help\""),
                 index(lines, said: "+ div.meta \"Thursday · December 10\""), index(lines, "+ div.plate "),
                 index(lines, "+ div.card-name "), index(lines, said: "+ button.ask \"I have something on my mind\""),
                 index(lines, said: "event home dust=0 lamp=none"), index(lines, said: "on #5"), index(lines, "+ p.voice.small "),
                 index(lines, said: "+ div.note \"I'm here every night. Come when you like.\""), index(lines, said: "on #7"),
                 index(lines, said: "clicked I have something on my mind")]
    let at = order.compactMap { $0 }
    #expect(at.count == order.count && at == at.sorted(), "\(order)")
    #expect(api.events.contains(.home(dust: 0, lamp: .none)))
    // Asked for when the line's words are all said, which is when the first note comes.
    let asked = try #require(h.posted.first { $0.ask.kind == "clicked" })
    let first = try #require(index(lines, said: "+ div.note \"I'm here every night. Come when you like.\""))
    #expect(time(lines[first]) == asked.at)
    #expect(store.get().seen == tonight && store.get().dust == 0 && store.get().homeSeen == true)
    // Her matter is never on this screen, and no lamp row.
    #expect(index(lines, "lamp-row") == nil && index(lines, "Her line.") == nil)
}

@MainActor @Test func aLampLitTonightLeavesNothingToChooseAndTheFlowParksOnceTheLineIsSaid() async throws {
    let h = Harness()
    let (flow, _, api, _) = homeFlow(h, phone(lamp: lamp(sealed: tonight)))
    pick(h)
    let got = await h.run { try await flow.home() }
    #expect(got == nil, "parked")
    #expect(h.stage.prompts.contains { if case .parked = $0.ask { return true } else { return false } })
    #expect(!h.posted.contains { $0.ask.kind == "clicked" })
    let lines = h.lines
    let row = try #require(index(lines, said: "+ div.lamp-row [span.lamp-orb [div.orb.flicker] | span.lamp-text [span.meta \"\(LAMP.meta(1))\" | span.lamp-for \"Lit until tomorrow night\"]]"))
    let line = try #require(index(lines, "+ p.voice.small "))
    let park = try #require(index(lines, said: "park"))
    #expect(row < line && line < park)
    #expect(index(lines, "button.ask") == nil, "one lamp burns at a time")
    #expect(api.events.contains(.home(dust: 0, lamp: .lit)))
}

@MainActor @Test func parkedTheScreenGoesOnAndAFewSpecksFallAfterThePark() async throws {
    let h = Harness()
    // Back the same night, the lamp lit, a speck or two left from earlier (N12's last visit).
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight, dust: 1, lamp: lamp(sealed: tonight)))
    pick(h)
    _ = await h.run { try await flow.home() }
    let lines = h.lines
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let park = try #require(index(lines, said: "park"))
    let sheen = try #require(index(lines, said: "fx sheen #3"))
    #expect(park < sheen && time(lines[sheen]) == screenAt + 700 + 5000)
    #expect(store.get().dust == 0)
}

@MainActor @Test func aDueLampIsTendedFromItsRow() async throws {
    let h = Harness()
    let (flow, _, api, _) = homeFlow(h, phone(lamp: lamp(sealed: tonight.plus(-3), night: 2)))
    pick(h)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .tend)
    #expect(index(h.lines, said: "+ button.lamp-row.due [span.lamp-orb [div.orb.out] | span.lamp-text [span.meta \"Tend the lamp\"]]") != nil)
    #expect(index(h.lines, said: "clicked Tend the lamp") != nil)
    #expect(api.events.contains(.home(dust: 0, lamp: .due)))
}

@MainActor @Test func theRowSaysWhichNightIsDue() async throws {
    for (stored, label, orb) in [(lamp(sealed: tonight.plus(-1), night: 7), "The seventh night", "out"),
                                 (lamp(sealed: tonight.plus(-1), night: 7, vow: "yes"), "Return the vow", "flicker")] {
        let h = Harness()
        let (flow, _, _, _) = homeFlow(h, phone(lamp: stored))
        pick(h)
        let got = try #require(await h.run { try await flow.home() })
        #expect(try got.get() == .tend)
        #expect(index(h.lines, said: "+ button.lamp-row.due [span.lamp-orb [div.orb.\(orb)] | span.lamp-text [span.meta \"\(label)\"]]") != nil, "\(label)")
        #expect(index(h.lines, said: "clicked \(label)") != nil)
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
    #expect(index(h.lines, said: "event home dust=0 lamp=none") != nil)
}

// MARK: - The dust

@MainActor @Test func thickDustHoldsTheLineBackUntilSheHasClearedIt() async throws {
    let h = Harness()
    let (flow, store, api, _) = homeFlow(h, phone(seen: tonight.plus(-4), dust: nil))
    taps(h, [0.5, 1])
    pick(h) { p in (.done, p.at + 2100) }
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let dust = try #require(h.posted.first { $0.ask.kind == "dust" })
    guard case .dust(_, let level) = dust.ask else { Issue.record("not the dust"); return }
    #expect(level == 2 && dust.at == screenAt + 700)
    let lines = h.lines
    // The lines N04 shows: the hint, a flare on the card at each tap, the answer, the hint gone, the event, the sheen,
    // and the line 700 later.
    let hint = try #require(index(lines, said: "hint \"Tap lightly\" @\(JSNumber.format(dust.at + 1800))"))
    let flares = lines.indices.filter { lines[$0].hasSuffix("  fx flare #3 dust") }
    let answered = try #require(index(lines, said: "dust"))
    let gone = try #require(index(lines, said: "remove #6"))
    let event = try #require(index(lines, said: "event dust level=2"))
    let sheen = try #require(index(lines, said: "fx sheen #3"))
    let line = try #require(index(lines, "+ p.voice.small "))
    #expect(flares.count == 2 && hint < flares[0] && flares[1] < answered)
    #expect(flares.map { time(lines[$0]) } == [dust.at + 900, dust.at + 1500])
    #expect(answered < gone && gone < event && event < sheen && sheen < line)
    #expect(time(lines[line]) == dust.at + 2100 + 700)
    // The way in is asked for only once the line is said, so she never leaves with thick dust on the card.
    let asked = try #require(h.posted.first { $0.ask.kind == "clicked" })
    #expect(asked.at > dust.at + 2100 + 700)
    #expect(api.events.contains(.dust(level: 2)))
    #expect(store.get().dust == 0 && store.get().dustLearned == true)
    // Level 2: no "There you are." and no flowers.
    #expect(index(lines, "There you are.") == nil && index(lines, "fx flowers") == nil)
}

@MainActor @Test func aFewSpecksFallByThemselvesAndHoldNothingBack() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight.plus(-1), dust: nil))
    pick(h, after: 9000)
    let got = try #require(await h.run { try await flow.home() })
    #expect(try got.get() == .ask)
    #expect(!h.posted.contains { $0.ask.kind == "dust" }, "nothing is asked of her for a few specks")
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let lines = h.lines
    let line = try #require(index(lines, "+ p.voice.small "))
    let sheen = try #require(index(lines, said: "fx sheen #3"))
    // The line at once; the specks gone 5 s after the card is up (N12).
    #expect(line < sheen && time(lines[line]) == screenAt + 700 && time(lines[sheen]) == screenAt + 700 + 5000)
    #expect(index(lines, "Tap lightly") == nil && index(lines, "event dust") == nil && index(lines, "fx flare") == nil)
    #expect(store.get().dust == 0 && store.get().dustLearned == nil)
}

@MainActor @Test func leavingBeforeAFewSpecksHaveFallenLeavesThemThere() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(seen: tonight.plus(-1), dust: nil))
    pick(h, after: 100)
    _ = await h.run { try await flow.home() }
    await h.settle()
    let screenAt = try #require(h.stage.screens.last?.enteredAt)
    let left = try #require(h.lines.first { $0.hasSuffix("clicked I have something on my mind") }.flatMap(time))
    try #require(left < screenAt + 700 + 5000)
    // Nothing fell: the dust she found stays, and no sheen passes.
    #expect(store.get().dust == 1 && !h.lines.contains { $0.contains("fx sheen") })
}

@MainActor @Test func afterALongAbsenceSheIsGreetedAndTheFlowersFall() async throws {
    let h = Harness()
    let (flow, _, _, _) = homeFlow(h, phone(seen: tonight.plus(-12), dust: nil, learned: true))
    taps(h, [1.0 / 3, 2.0 / 3, 1])
    pick(h, after: 9000) { p in (.done, p.at + 2700) }
    _ = await h.run { try await flow.home() }
    let lines = h.lines
    // Learned: no hint at all, and nothing to remove (N13).
    #expect(index(lines, "Tap lightly") == nil && index(lines, said: "remove #6") == nil)
    #expect(lines.filter { $0.hasSuffix("  fx flare #3 dust") }.count == 3)
    // "There you are." is put down shown (div.note.fade.on): no on line for it.
    let away = try #require(index(lines, said: "+ div.note \"There you are.\""))
    let line = try #require(index(lines, "+ p.voice.small "))
    let flowers = try #require(index(lines, said: "fx flowers n=44 avoid=#3"))
    #expect(away < line && line < flowers && index(lines, said: "on #6") == nil)
    // The flowers fall as the line is said, when the way in is asked for.
    let asked = try #require(h.posted.first { $0.ask.kind == "clicked" })
    #expect(time(lines[flowers]) == asked.at)
}

@MainActor @Test func theFirstVisitSaysSheCanComeWhenSheLikes() async throws {
    let h = Harness()
    let (flow, store, _, _) = homeFlow(h, phone(homeSeen: nil))
    pick(h, after: 9000)
    _ = await h.run { try await flow.home() }
    let lines = h.lines
    let line = try #require(index(lines, "+ p.voice.small "))
    let first = try #require(index(lines, said: "+ div.note \"I'm here every night. Come when you like.\""))
    let on = try #require(index(lines, said: "on #7"))
    #expect(line < first && first < on && time(lines[on]) == time(lines[first]).map { $0 + 60 })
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
    #expect(lines.contains { $0.contains(" · Full moon\"") })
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

/// Asked on a night after the seventh, "It has" is kept with that night as the lamp's last (lamp.js passes seventh
/// `{...lamp, lastDay: today, lastAt: now}` and keeps `{...lamp, vow}`): the main screen shows it lit until tomorrow
/// night, and the vow is returned then (walk N10).
@MainActor @Test func theSeventhAskedANightLaterIsKeptAsTonights() async throws {
    let h = Harness()
    let seventh = lamp(sealed: tonight.plus(-7), night: 7, lastDay: tonight.plus(-1))
    let (flow, store, _, _) = homeFlow(h, phone(lamp: seventh))
    h.replies = { p in
        switch p.ask {
        case .choose: return (.index(0), p.at + 1200)
        case .tap: return (.tap, p.at + 1500)
        default: return nil
        }
    }
    let got = try #require(await h.run { try await flow.nightly(seventh) })
    #expect(try got.get() == .rest)
    #expect(h.lines.contains { $0.hasSuffix("event vow answer=yes") })
    let kept = try #require(store.get().lamp)
    #expect(kept.vow == "yes" && kept.night == 7 && kept.lastDay == tonight && kept.lastAt > 0)
    #expect(Flow.lampState(kept, tonight) == LampState(due: false, night: 7))
    #expect(Flow.lampState(kept, tonight.plus(1)) == LampState(due: true, night: 7, returnVow: true))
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
