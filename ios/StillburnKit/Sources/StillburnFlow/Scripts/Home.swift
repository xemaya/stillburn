// home.js (C, 51d7779): the main screen. Her guardian's card, tonight's line, the lamp if one is lit, and, when none
// is, a quiet way in for when something is on her mind (one lamp burns at a time). Dust settles on the card's edges
// while she is away. Privacy & help is in the top corner; the mark given with the lamp is here too.
// lines.js lineFor and dust.js dustLevel are A's: until A lands, the stand-ins at the end of this file (STUB(A)).

import Foundation
import StillburnRules
import StillburnWire

/// What she chose on the main screen: something on her mind (`ask`), or the lamp that is due tonight (`tend`).
public enum HomePick: String, Sendable, Equatable { case ask, tend }

/// home.js lampState: where the lamp stands tonight. When due, at most one of `seventh` (whether it gave is asked) and
/// `returnVow` (the night after "It has"). `letGo`: tied on the seventh night, and a night has passed since.
struct LampState: Equatable {
    var due: Bool
    var night: Int
    var seventh = false
    var returnVow = false
    var letGo = false
}

/// One visit to the main screen: whether she has left it, the card's dust, and the run of what comes once the screen
/// is up (the web's async block), which stopping the thick dust ends.
final class HomeVisit {
    var left = false
    var field: DustField?
    var after: Spawned<Void>?
}

/// dust.js dustOn's handle, as the flow keeps it: how much still rests on the card, and stop().
final class DustField {
    /// The share of the specks still resting on the card, 0...1 (dust.js `left()`).
    var left: Double = 1
    /// Every speck has fallen (dust.js `done`).
    var done = false
    /// What waits for it: the main screen's run, under the thick dust's prompt, or the few specks' own run.
    var waiter: Spawned<Void>?

    /// dust.js stop(): the dust is taken away, and its `done` never comes.
    func stop() {
        if !done { waiter?.cancel() }
    }
}

/// What home.js's async block works with.
struct HomeScene {
    let card: Item
    let words: Region
    let ask: Item?
    let key: GuardianKey
    let today: DayKey
    let level: Int
    let first: Bool
    let moonFlowers: Bool
    /// She has cleared thick dust before: no hint.
    let learned: Bool
}

nonisolated enum HomeError: Error, Equatable {
    /// The main screen comes after the birth: a phone without a chart never reaches it.
    case noChart
}

extension Flow {
    // js: home.js#lampState 0233aee2
    nonisolated static func lampState(_ lamp: StoredLamp?, _ today: DayKey) -> LampState? {
        guard let lamp else { return nil }
        let due = Rules.daysBetween(lamp.lastDay, today) > 0
        if lamp.night >= 7, lamp.vow == "no" { return due ? LampState(due: false, night: 7, letGo: true) : LampState(due: false, night: 7) }
        if lamp.night >= 7, lamp.vow == "yes" { return LampState(due: due, night: 7, returnVow: due) }
        if lamp.night >= 7 { return LampState(due: due, night: lamp.night, seventh: due) }
        return LampState(due: due, night: lamp.night)
    }

    // js: home.js#dustTonight c4557fc6
    /// How thick the dust is tonight. Back again the same day: whatever she left on it is still there.
    nonisolated static func dustTonight(_ saved: PhoneState, _ today: DayKey) -> Int {
        if saved.seen == today { return saved.dust ?? 0 }
        guard let last = saved.seen ?? saved.lamp?.lastDay else { return 0 }
        return dustLevel(Rules.daysBetween(last, today))
    }

    // js: home.js#home f7137117
    /// Shows the main screen and returns what she chose. With a lamp lit until tomorrow night there is nothing to
    /// choose: the web's promise never settles, and the flow parks here (FlowHost starts the next night).
    public func home() async throws -> HomePick {
        let saved = s.phone.get()
        guard let chart = saved.chart else { throw HomeError.noChart }
        let key = chart.guardian
        let now = s.day.now()
        let today = Civil.night(of: now, in: s.day.zone)
        let level = Self.dustTonight(saved, today)
        let first = saved.homeSeen != true
        var lamp = Self.lampState(saved.lamp, today)
        // Tied on the seventh night and left with the guardian: a night later it is over, quietly.
        if lamp?.letGo == true, let stored = saved.lamp {
            letGo(stored)
            lamp = nil
        }
        let full = Rules.isFullMoon(now)
        // Flowers at the full moon fall once that day, not on every return to this screen.
        let moonFlowers = full && saved.flowersDay != today
        s.phone.set {
            $0.seen = today
            $0.dust = level
            $0.homeSeen = true
        }

        let el = try await screen(.home)
        keepingEntry(el)
        add(el.main, .meta(Self.homeMeta(today, full: full), red: false))
        let card = add(el.main, .homeCard(HomeCard(guardian: key, dust: level)))
        add(el.main, .cardName(GUARDIANS[key].name))
        // div.home-words: the dust's hint, the notes and tonight's line.
        let words = el.slot

        // The lamp row says only where the lamp stands. Her matter is never on this screen.
        var lampRow: Item?
        if let lamp {
            let label = lamp.returnVow ? HOME.returnVow : lamp.seventh ? HOME.seventh : lamp.due ? HOME.tend : LAMP.meta(lamp.night)
            lampRow = add(el.main, .homeLamp(HomeLamp(night: lamp.night, due: lamp.due, label: label, forLine: lamp.due ? nil : HOME.lit,
                                                     orb: lamp.due && !lamp.returnVow ? .out : .flicker)))
            // The mark given with this lamp, to see again or keep, until the lamp closes. Its click is the chrome's:
            // the button is tagged `opens: .mark` (FlowHost.openMark).
            if let stored = saved.lamp,
               let mark = Compose.markOfLamp(mark: stored.reading.mark, lot: stored.reading.lot, chart: saved.chart) {
                add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.again(mark.label), quiet: true, opens: .mark)])))
            }
        }
        // One lamp burns at a time: something new is brought once this one has closed.
        let ask = lamp == nil ? add(el.main, .ask(HOME.ask), fades: true) : nil

        var options: [(ButtonRef, HomePick)] = []
        if let ask { options.append((ask.button(0), .ask)) }
        if let lampRow, lamp?.due == true { options.append((lampRow.button(0), .tend)) }
        event(.home(dust: level, lamp: lamp.map { $0.due ? .due : .lit } ?? .none))

        let visit = HomeVisit()
        let scene = HomeScene(card: card, words: words, ask: ask, key: key, today: today, level: level, first: first,
                              moonFlowers: moonFlowers, learned: saved.dustLearned == true)
        visit.after = spawn { [weak self] in try await self?.homeAfter(scene, visit) }

        guard !options.isEmpty else { try await park() }
        let pick = try await choose(options)
        visit.left = true
        // Leaving before it has all fallen: what she knocked off stays off.
        if let field = visit.field {
            let rest = field.left
            if rest < 1 { s.phone.set { $0.dust = rest > 0 ? max(1, Int((Double(level) * rest).rounded())) : 0 } }
            field.stop()
        }
        return pick
    }

    /// home.js's async block: once the card is up, the way in shows, the dust is cleared or drifts off, then tonight's
    /// line, the notes and the flowers. Once she has left, only what the web still does follows (the first note).
    private func homeAfter(_ v: HomeScene, _ visit: HomeVisit) async throws {
        try await wait(700)
        if visit.left { return }
        set(v.ask, .on)
        let card = v.card
        if v.level >= 2 {
            // Thicker dust: the line waits under it, and its place says how, until she has learned it. Once she has
            // cleared it before, the hint is never shown.
            let hl = add(v.words, .hint(HOME.dustHint))
            let shown: Spawned<Void>? = v.learned ? nil : spawn { [weak self] in
                guard let self else { return }
                try await self.wait(self.stage.clock.pace.stage(raw: 1800))
                self.set(hl, .on)
            }
            let field = DustField()
            field.waiter = visit.after
            visit.field = field
            try await dustField(field, card: card, level: v.level)
            shown?.cancel()
            remove(hl)
            s.phone.set {
                $0.dust = 0
                $0.dustLearned = true
            }
            event(.dust(level: v.level))
            stage.fx.post(.sheen(item: card.id))
            try await wait(700)
        } else if v.level == 1 {
            // A few specks after a night or two: the line is there at once, and the specks fall at a touch or drift off
            // by themselves (dust.js drift 5000). Their ask is open beside the line, never waited for.
            let field = DustField()
            visit.field = field
            field.waiter = spawn { [weak self] in
                guard let self else { return }
                try await self.dustField(field, card: card, level: v.level)
                self.s.phone.set { $0.dust = 0 }
                if !visit.left { self.stage.fx.post(.sheen(item: card.id)) }
            }
        }
        if visit.left { return }
        if v.level >= 3 {
            let note = add(v.words, .note(HOME.away, plain: false), fades: true)
            set(note, .on, logged: false)
        }
        try await say(v.words, Self.lineFor(v.key, v.today), style: .line, stagger: 1100).done
        if v.first {
            let note = add(v.words, .note(HOME.first, plain: false), fades: true)
            try await wait(60)
            set(note, .on)
        }
        // Flowers fall after a long absence and at the full moon.
        if !visit.left, v.level >= 3 || v.moonFlowers {
            stage.fx.post(.flowers(avoid: [card.id], count: 44))
            if v.moonFlowers { s.phone.set { [today = v.today] in $0.flowersDay = today } }
        }
    }

    /// dust.js dustOn on the card: waits until every speck has fallen. The views (live) and the walk policy (headless)
    /// knock the specks off at her taps and post each tap's flare where she touched (FlareUse .dust, or .dustDrift for
    /// a few specks), drift a few specks off by themselves 5 s after the card is up, and report each fall as the share
    /// fallen.
    private func dustField(_ field: DustField, card: Item, level: Int) async throws {
        _ = try await ask(.dust(card: card.id, level: level)) { e in
            if case .progress(let p) = e { field.left = max(0, 1 - p) }
        }
        field.done = true
        field.left = 0
    }

    nonisolated static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    nonisolated static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
                                     "October", "November", "December"]

    /// The main screen's meta: the civil day's weekday, its month and day, and "Full moon" when it is.
    nonisolated static func homeMeta(_ today: DayKey, full: Bool) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? cal.timeZone
        let date = cal.date(from: DateComponents(year: today.y, month: today.m, day: today.d)) ?? Date(timeIntervalSince1970: 0)
        let weekday = weekdays[(cal.component(.weekday, from: date) + 6) % 7]
        return ([weekday, "\(months[today.m - 1]) \(today.d)"] + (full ? [HOME.fullMoon] : [])).joined(separator: " · ")
    }

    // STUB(A): dust.js dustLevel is A's (StillburnRules). This stands in, as dust.js has it, until A lands.
    nonisolated static func dustLevel(_ daysAway: Int) -> Int {
        if daysAway <= 0 { return 0 }
        if daysAway <= 2 { return 1 }
        if daysAway <= 6 { return 2 }
        return 3
    }

    // STUB(A): lines.js lineFor is A's (StillburnRules, with the lines). Until A lands, the guardian's own line: what
    // lineFor gives for a guardian with no lines.
    nonisolated static func lineFor(_ guardian: GuardianKey, _ civil: DayKey) -> String {
        GUARDIANS[guardian].own
    }
}

// STUB(A): copy.js HOME (51d7779), word for word, until make-words generates it into Words.generated.swift. Private to
// this file, so the generated HOME takes over once this is deleted.
nonisolated private enum HOME {
    static let ask = "I have something on my mind"
    static let dustHint = "Tap lightly"
    static let away = "There you are."
    static let first = "I'm here every night. Come when you like."
    static let tend = "Tend the lamp"
    static let lit = "Lit until tomorrow night"
    static let returnVow = "Return the vow"
    static let seventh = "The seventh night"
    static let fullMoon = "Full moon"
}
