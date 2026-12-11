// home.js (C, 51d7779): the main screen. Her guardian's card, tonight's line, the lamp if one is lit, and, when none
// is, a quiet way in for when something is on her mind (one lamp burns at a time). Dust settles on the card's edges
// while she is away. Privacy & help is in the top corner; the mark given with the lamp is here too.
// lines.js lineFor and dust.js dustLevel are A's (Compose, LinesDust.swift).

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

/// One visit to the main screen: whether she has left it, and the card's dust.
final class HomeVisit {
    var left = false
    var field: DustField?
}

/// dust.js dustOn's handle, as the flow keeps it: how much still rests on the card, and stop().
final class DustField {
    /// The share of the specks still resting on the card, 0...1 (dust.js `left()`).
    var left: Double = 1
    /// Every speck has fallen (dust.js `done`).
    var done = false
    /// stop() was called (dust.js `stopped`): a drift that wakes after it does nothing.
    var stopped = false
    /// A few specks' drift, which stop() ends.
    var drift: Spawned<Void>?

    /// dust.js stop(): the dust is taken away, and its `done` never comes.
    func stop() {
        stopped = true
        if !done { drift?.cancel() }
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
        return Compose.dustLevel(Rules.daysBetween(last, today))
    }

    // js: home.js#home d6eccb1c
    /// Shows the main screen and returns what she chose. Her one control, the way in or the lamp row when it is due, is
    /// asked for once tonight's line is said, as the other screens ask after their words and as the oracle records it.
    /// With a lamp lit until tomorrow night there is nothing to choose: the web's promise never settles, and the flow
    /// parks here (FlowHost starts the next night) while the rest of the screen goes on.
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

        event(.home(dust: level, lamp: lamp.map { $0.due ? .due : .lit } ?? .none))

        let visit = HomeVisit()
        let scene = HomeScene(card: card, words: words, ask: ask, key: key, today: today, level: level, first: first,
                              moonFlowers: moonFlowers, learned: saved.dustLearned == true)
        try await homeLine(scene, visit)
        // The rest of home.js's block goes on beside her choice: the first note, then the flowers.
        _ = spawn { [weak self] in try await self?.homeAfterLine(scene, visit) }
        let pick: HomePick
        if let ask {
            try await clicked(ask.button(0))
            pick = .ask
        } else if let lampRow, lamp?.due == true {
            try await clicked(lampRow.button(0))
            pick = .tend
        } else {
            try await park()
        }
        visit.left = true
        // Leaving before it has all fallen: what she knocked off stays off.
        if let field = visit.field {
            let rest = field.left
            if rest < 1 { s.phone.set { $0.dust = rest > 0 ? max(1, Int((Double(level) * rest).rounded())) : 0 } }
            field.stop()
        }
        return pick
    }

    /// home.js's async block up to tonight's line: once the card is up the way in shows, thick dust is cleared or a
    /// few specks are left to drift, "There you are." after a long absence, then the line.
    private func homeLine(_ v: HomeScene, _ visit: HomeVisit) async throws {
        try await wait(700)
        set(v.ask, .on)
        let card = v.card
        if v.level >= 2 {
            // Thicker dust: the line waits under it, and its place says how, until she has learned it. Once she has
            // cleared it before, there is no hint at all.
            let hl = v.learned ? nil : hint(v.words, HOME.dustHint, delay: 1800)
            let field = DustField()
            visit.field = field
            try await dustField(field, card: card, level: v.level)
            remove(hl)
            s.phone.set {
                $0.dust = 0
                $0.dustLearned = true
            }
            event(.dust(level: v.level))
            stage.fx.post(.sheen(item: card.id))
            try await wait(700)
        } else if v.level == 1 {
            // A few specks after a night or two: the line is there at once, and the specks fall on their own.
            let field = DustField()
            visit.field = field
            field.drift = spawn { [weak self] in try await self?.drift(field, card: card, visit: visit) }
        }
        if v.level >= 3 { add(v.words, .note(HOME.away, plain: false)) }
        try await say(v.words, Compose.lineFor(v.key, v.today), style: .line, stagger: 1100).done
    }

    /// The end of home.js's block, beside her choice: the first note, then the flowers after a long absence or on a
    /// full moon's day (once that day). Once she has left, the first note goes onto a screen that is gone.
    private func homeAfterLine(_ v: HomeScene, _ visit: HomeVisit) async throws {
        if v.first {
            let note = add(v.words, .note(HOME.first, plain: false), fades: true)
            try await wait(60)
            set(note, .on)
        }
        if !visit.left, v.level >= 3 || v.moonFlowers {
            stage.fx.post(.flowers(avoid: [v.card.id], count: 44))
            if v.moonFlowers { s.phone.set { [today = v.today] in $0.flowersDay = today } }
        }
    }

    /// dust.js dustOn on the card, thick: waits until every speck has fallen. Each tap's fall comes as the share fallen
    /// (from the views at her taps, or the walk policy), and with it the tap's flare on the card (FlareUse .dust).
    private func dustField(_ field: DustField, card: Item, level: Int) async throws {
        let fx = stage.fx
        _ = try await ask(.dust(card: card.id, level: level)) { e in
            guard case .progress(let p) = e else { return }
            field.left = max(0, 1 - p)
            fx.post(.flare(item: card.id, use: .dust))
        }
        field.done = true
        field.left = 0
    }

    /// dust.js dustOn with `drift: 5000`, a few specks that nothing asks her to touch: 5 s after the card is up they
    /// fall by themselves and the field is done (its `left()` 1 until then, 0 after); a sheen passes over the clean card
    /// if she is still there.
    private func drift(_ field: DustField, card: Item, visit: HomeVisit) async throws {
        try await wait(5000)
        // dust.js clearTimeout(drifting): stopped while the timer ran, it never fires.
        guard !field.stopped else { return }
        field.left = 0
        field.done = true
        s.phone.set { $0.dust = 0 }
        if !visit.left { stage.fx.post(.sheen(item: card.id)) }
    }

    /// The main screen's meta: the civil day's weekday, its month and day, and "Full moon" when it is.
    nonisolated static func homeMeta(_ today: DayKey, full: Bool) -> String {
        ([INLINE.weekdays[Rules.weekdayOf(today)], "\(INLINE.months[today.m - 1]) \(today.d)"] + (full ? [HOME.fullMoon] : []))
            .joined(separator: INLINE.metaJoin)
    }
}
