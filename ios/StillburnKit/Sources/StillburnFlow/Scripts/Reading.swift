// reading.js (C): turning the sky, casting the lot, and the reading itself. The rules decide almost all of it
// (StillburnRules); the model fills two slots (the server's oracle). compose() and actNight() are A's
// (Compose.reading, Compose.actNight).

import Foundation
import StillburnRules
import StillburnWire

/// What turnAndRead resolves with: the reading, once she chooses to clear it, or the web's `{crisis: true}` and
/// `{decline: kind}` when the server caught her words.
nonisolated public enum ReadingOutcome: Equatable, Sendable {
    case reading(StoredReading)
    case crisis
    case decline(DeclineKind)
}

extension Flow {
    // js: reading.js#turnAndRead 3e116edf
    /// Turn the sky, cast the lot, and read. Resolves with the reading once she chooses to clear it. `sealed` is the
    /// civil night she came on (main.js passes it; the web's default is today's).
    public func turnAndRead(chart: Chart, warm: Warm?, door: Door, shadow: ShadowKey, text: String, line: String,
                            plan: Plan, between: Between? = nil, matter: String?, sealed: DayKey? = nil,
                            ai: Bool = false) async throws -> ReadingOutcome {
        let sealed = sealed ?? Civil.night(of: s.day.now(), in: s.day.zone)
        let sk = try Rules.skeleton(SkeletonInput(door: door, shadowKey: shadow, line: line, natal: chart.natal, sealed: sealed))
        // Without ai her words are not sent, and the reading is the rules' and the prewritten lines'.
        let api = s.api
        let request = ReadingRequest(door: door, shadow: shadow, grade: sk.lot.grade, line: line, text: text,
                                     object: warm?.object, still: sk.still, matter: matter)
        let asked = ai ? spawn { try await api.reading(request) } : nil

        try await turnSky(sk, chart)

        // A late answer (16 s, real time: deviation deadline-unscaled) or a failed one reads as no answer.
        var answer: ReadingResult?
        if let asked { answer = try await value(of: asked, within: .unscaled(16000)) }
        let r: ReadingSlots
        switch answer {
        case .crisis?:
            return .crisis
        case .declined(let kind, _)?:
            return .decline(kind)
        case .slots(let got)?:
            r = ReadingSlots(block: got.block, focus: got.focus, line: got.line, source: got.source.rawValue, remedy: got.remedy,
                             foretold: got.foretold)
        case nil:
            guard let sh = Rules.shadowOf(door, shadow) else { throw RulesError.unknownShadow }
            let picked = Rules.chooseRemedy(candidates: sh.remedies, object: warm?.object, pick: nil, still: sk.still)
            r = ReadingSlots(block: Rules.blockFor(sh, sk.lot.grade), focus: nil, line: nil, source: ai ? "offline" : "local",
                             remedy: picked.remedy, foretold: picked.foretold)
        }
        event(.reading(source: r.source, grade: sk.lot.grade, lot: sk.lot.number))
        let composed = Compose.reading(ComposeInput(sk: sk, r: r, chart: chart, object: warm?.object, sealed: sealed, line: line,
                                                    plan: plan, between: between))
        let reading = StoredReading(composed, plan: plan, matter: matter, mark: nil)
        try await showReading(reading)
        return .reading(reading)
    }

    // js: reading.js#turnSky c2327adb
    func turnSky(_ sk: Skeleton, _ chart: Chart) async throws {
        let el = try await screen()
        // The lines above the ring take turns in one slot, and the caption under it is set out from the start, so the
        // ring never moves while she looks at it. The ring rests with her star at the top until the turn (SkyRing).
        let ring = stage.add(el.main, .ring(RingSpec(natal: chart.natal, tonight: nil, labels: MANSIONS)), fades: true)
        let yours = stage.add(el.main, .caption(TURN.yourStar, MANSION_STARS[chart.natal], note: true), fades: true)

        // Her star first, under the marker: the night she was born. Tonight is reckoned from it.
        let born = say(el.slot, TURN.born(chart.natal), style: .small, stagger: 1300)
        try await wait(80)
        set(ring, .on)
        try await born.done
        stage.fx.post(.flare(item: ring.id, use: .star, star: chart.natal))
        set(yours, .on)
        try await wait(2200)
        try await vanish(born.item, ms: 500)

        let v = say(el.slot, TURN.prompt)
        try await v.done
        let swipe = hint(el.main, TURN.hint, delay: 1800)
        let turned = try await ask(.ring(item: ring.id))
        guard case .velocity(let speed, let releaseDeg) = turned else { throw StageError.unexpected(turned) }
        // fx.js drag(): a let-go too slow to count turns the sky at 0.6 deg/ms.
        let velocity = abs(speed) < 0.05 ? 0.6 : speed
        remove(swipe)
        event(.turn)
        unset(yours, .on)
        // fx.js spin runs on real time (requestAnimationFrame), so its length is raw ms.
        let spin = RingSpin.plan(fromDeg: releaseDeg, target: sk.tonight, velocity: velocity, reduced: stage.clock.pace == .reduced)
        let spinMS = stage.clock.pace.stage(raw: spin.ms)
        stage.fx.post(.spin(item: ring.id, fromDeg: releaseDeg, toDeg: spin.endDeg, ms: spinMS))
        try await wait(spinMS)
        update(ring, to: .ring(RingSpec(natal: chart.natal, tonight: sk.tonight, labels: MANSIONS)))
        // Her star's name and tonight's would run together side by side; tonight's keeps the place. The web quiets the
        // ring's own text (`text.natal`), inside the item: no line.
        if [1, 26].contains((sk.tonight - chart.natal + 27) % 27) { stage.set(ring, .quiet, logged: false) }
        stage.fx.post(.flare(item: ring.id, use: .star, star: sk.tonight))
        try await vanish(v.item, ms: 400)
        let tonight = say(el.slot, TURN.tonight(sk.tonight) + " " + TURN.forYou(sk.kind), style: .small, stagger: 1300)
        try await tonight.done

        // The lot forms in the middle of the sky, bottom line first (`r.center.append(hex)`, a line `on` every 420 ms).
        let lot = stage.addPart(el.main, .hexagram(HexagramSpec(lines: sk.lot.lines, moving: sk.lot.moving, large: true)))
        var at = stage.clock.now
        lot?.revealAt = sk.lot.lines.map { _ in
            at += 420
            return at
        }
        for _ in sk.lot.lines {
            try await wait(420)
        }
        try await wait(500)
        let caption = replace(yours, with: .caption(INLINE.lotCaption(String(sk.lot.number), LOTS[sk.lot.number].first ?? ""), TURN.cast,
                                                    note: false))
        caption.fades = true
        try await wait(60)
        set(caption, .on)
        try await wait(1400)
        try await tap(el.main, delay: 1200)
    }

    // js: reading.js#cap dd91d047
    /// The block's name as a heading: its first letter upper-cased.
    static func cap(_ s: String) -> String { JS.capitalised(s) }

    // js: reading.js#showReading d3e69fd5
    /// The reading, part by part, each shown 650 ms after the one before (250 for a meta). `review`: without the button
    /// that clears it.
    public func showReading(_ rd: StoredReading, review: Bool = false) async throws {
        let el = try await screen(.scroll, .reading)
        var parts: [(item: Item, meta: Bool)] = []
        @discardableResult func put(_ c: Content, meta: Bool = false) -> Item {
            let item = add(el.main, c)
            parts.append((item, meta))
            return item
        }

        put(.readingPart(.date(READING.meta + " \u{B7} " + rd.dateLabel)), meta: true)
        put(.readingPart(.lot(number: rd.lot.number, name: rd.lot.name, gradeName: rd.lot.gradeName, clause: rd.lot.clause,
                              lines: rd.lot.lines, moving: rd.lot.moving)))
        put(.readingPart(.poem(rd.lot.poem)))
        put(.rule)
        put(.readingPart(.block(Self.cap(rd.blockName))))
        put(.readingPart(.verdict(rd.verdict)))
        if let special = rd.special, !special.isEmpty { put(.readingPart(.special(special))) }
        put(.meta(READING.gives, red: false), meta: true)
        put(.readingPart(.loosen(rd.loosenText)))
        let more: [(meta: String, lines: [String])?] = [rd.when.map { ($0.meta, $0.lines) }, rd.between.map { ($0.meta, $0.lines) }]
        for case let part? in more {
            put(.meta(part.meta, red: false), meta: true)
            put(.readingPart(.loosen(part.lines.first ?? "")))
            if part.lines.count > 1, !part.lines[1].isEmpty { put(.readingPart(.special(part.lines[1]))) }
        }
        put(.rule)
        put(.readingPart(.bijaMark(rd.bija)))
        put(.readingPart(.guardian(rd.guardianLine)))
        if rd.still { put(.readingPart(.special(SPECIAL[.still] + " " + READING.still))) }
        if let foretold = rd.foretold, !foretold.isEmpty { put(.readingPart(.foretold(foretold))) }
        let go = review ? nil : put(.buttons(ButtonGroup(buttons: [ButtonSpec(label: REMEDIES[rd.remedy].verb)])))
        put(.readingPart(.byChart(rd.byChart)), meta: true)
        put(.spacer(20))

        for p in parts {
            try await wait(p.meta ? 250 : 650)
            set(p.item, .on)
        }
        if let go { try await clicked(go.button(0)) }
    }
}
