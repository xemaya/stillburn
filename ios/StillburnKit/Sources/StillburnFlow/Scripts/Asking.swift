// asking.js (B): a door, a shadow, her words, and the line she recognises.
// docs/review-2026-12-08/08-the-asking.md: we state, she recognises.

import Foundation
import StillburnRules
import StillburnWire

/// What tell resolves with: her words, or the web's `{crisis: true, local: true}` and `{decline, local: true}` when
/// this phone caught them.
public enum Told: Equatable, Sendable {
    case text(String)
    case crisis(local: Bool)
    case decline(DeclineKind, local: Bool)
}

/// What confirm resolves with: the matter she recognised (its line, the guardian's plan for it, its id on the server),
/// or the web's `{crisis}` and `{decline}`, `local` when this phone caught them rather than the server.
public enum Confirmed: Equatable, Sendable {
    case matter(line: String, plan: Plan, matter: String?)
    case crisis(local: Bool)
    case decline(DeclineKind, local: Bool)
}

extension Flow {
    // js: asking.js#planFrom b5f5dbb2
    // asking.js planFrom is the wire's: RestateResult decodes the plan through Plan's init, which keeps it as planFrom
    // does (the route known, the act only for `when`, the occasion's days 0...30), and nil where planFrom returns null.

    // js: asking.js#notNow ede677f8
    /// A quiet way back to the main screen, for every step before her words are given. Each step offers it as its
    /// choice's last value, nil; on the telling screen it is the quiet button, which gives the field nothing.
    func notNow(_ el: Screen) -> Item {
        stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: ASK.notNow, quiet: true)])), fades: true)
    }

    // js: asking.js#doors 74343f7e
    /// The four doors, with what the asking is for above them. `note`, under them: no lamp left, so she knows before she
    /// tells anything (doc 07 §9.1). Nil if she goes back to the main screen.
    public func doors(_ guess: Door, note: String? = nil) async throws -> Door? {
        let el = try await screen()
        keepingEntry(el)
        let v = say(el.main, ASK.bring)
        let what = stage.add(el.main, .note(ASK.what, plain: false), fades: true)
        let row = stage.add(el.main, .doors(DOORS.map { DoorButton(door: $0, label: DOOR_NAMES[$0], lit: $0 == guess) }), fades: true)
        let said = note.map { stage.add(el.main, .note($0, plain: true), fades: true) }
        let away = notNow(el)
        try await v.done
        for x in [what, row, said, away] { set(x, .on) }
        let options: [(ButtonRef, Door?)] = DOORS.enumerated().map { (row.button($0.offset), $0.element) } + [(away.button(0), nil)]
        guard let door = try await choose(options) else {
            event(.notnow(where: "door"))
            return nil
        }
        try await vanish(away, what, ms: 300)
        // The pressed door's `open` class is `row.picked`, set by choose.
        set(row, .chosen)
        event(.door(door, hit: door == guess))
        try await vanish(v.item, said, ms: 400)
        let r = say(el.main, door == guess ? ASK.hit : ASK.miss, style: .small, before: row)
        try await r.done
        try await wait(900)
        return door
    }

    // js: asking.js#shadows 1044e4e0
    /// The shadows on her door. Nil if she goes back to the main screen.
    public func shadows(_ door: Door) async throws -> ShadowKey? {
        let el = try await screen(.top)
        add(el.main, .meta(DOOR_NAMES[door], red: false))
        let v = say(el.main, ASK.shadow, style: .small)
        let cards = SHADOWS[door]
        let list = stage.add(el.main, .cards(cards.map { Card(key: $0.key.rawValue, label: $0.label) }), fades: true)
        let away = notNow(el)
        try await v.done
        set(list, .on)
        set(away, .on)
        let options: [(ButtonRef, ShadowKey?)] = cards.enumerated().map { (list.button($0.offset), $0.element.key) }
            + [(away.button(0), nil)]
        guard let key = try await choose(options) else {
            event(.notnow(where: "shadow"))
            return nil
        }
        remove(away)
        // The pressed card's `on` class is `list.picked`, set by choose.
        set(list, .chosen)
        event(.shadow(door, key))
        try await vanish(v.item, ms: 400)
        list.hidden = Set(cards.indices.filter { $0 != list.picked })
        let line = say(el.main, SHADOW_LINES[door, key] ?? "")
        try await line.done
        try await tap(el.main, delay: 1600)
        return key
    }

    // js: asking.js#tell a40d58d8
    /// Her words. With ai, they will go to the model once she gives them; without, they stay here. Nil if she goes back
    /// to the main screen: the quiet button gives the field nothing (`.text(nil)`).
    public func tell(_ door: Door, _ shadow: ShadowKey, ai: Bool = false) async throws -> Told? {
        let el = try await screen(.top)
        add(el.main, .anchor(Rules.shadowOf(door, shadow)?.label ?? ""))
        let v = say(el.main, ASK.tell, style: .small)
        let starter = (STARTERS[door, shadow] ?? "") + " "
        let ta = add(el.main, .field(FieldSpec(label: INLINE.tellIt, placeholder: "", maxLength: 600, multiline: true, initial: starter,
                                               minWords: Self.words(starter) + 2, kind: .tell)))
        // That an AI reads it is a disclosure, so it is not faint.
        add(el.main, .note(ai ? ASK.tellNote : ASK.tellNoteLocal, plain: ai))
        add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: ASK.give, disabled: true)])))
        let away = notNow(el)
        set(away, .on)
        try await v.done
        let reply = try await ask(.field(item: ta.id, maxLength: 600))
        guard case .text(let given) = reply else { throw StageError.unexpected(reply) }
        guard let typed = given else {
            event(.notnow(where: "tell"))
            return nil
        }
        remove(away)
        let text = JS.trim(typed)
        event(.tell(words: Self.words(text)))
        if Safety.flagsCrisis(text) { return .crisis(local: true) }
        if let no = Bounds.declineOf(text) { return .decline(no, local: true) }
        return .text(text)
    }

    // js: asking.js#listening e52413f4
    @discardableResult func listening() async throws -> Screen {
        let el = try await screen()
        add(el.main, .meta(ASK.listening, red: false))
        add(el.main, .orb(.idle))
        return el
    }

    // js: asking.js#confirm 80f7ccdf
    /// Say it back until she recognises it: at most one question, and after two misses she says it herself. Resolves
    /// with the line, the guardian's plan for it (doc 12 §4) and the matter's id on the server. Without ai her words
    /// are not sent: the prewritten line for the block, and the plain plan.
    public func confirm(door: Door, shadow: ShadowKey, text: String, guardian: GuardianKey, ai: Bool = false) async throws -> Confirmed {
        var rejected: [String] = []
        var probe: ProbeAnswer?
        var attempt = 0
        var matter: String?
        var plan = Plan.plain
        // Her calendar night, for "on Friday": after midnight it is still the night she began.
        let today = Civil.night(of: s.day.now(), in: s.day.zone)
        let block = Rules.shadowOf(door, shadow)?.block
        while true {
            attempt += 1
            try await listening()
            let t0 = stage.clock.now
            var answer: RestateResult?
            if ai {
                let request = RestateRequest(door: door, shadow: shadow, text: text, probe: probe, rejected: rejected, today: today,
                                             matter: matter)
                do {
                    answer = try await s.api.restate(request)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    answer = nil  // the prewritten line
                }
            }
            try await wait(max(0, 1800 - (stage.clock.now - t0)))

            var line = block.map { RESTATE_FALLBACK[$0] } ?? ""
            var source = ai ? "template" : "local"
            switch answer {
            case .crisis?:
                return .crisis(local: false)
            case .declined(let kind, _)?:
                return .decline(kind, local: false)
            case .ask(let q, let p, let m)?:
                matter = m
                plan = p ?? plan
                let el = try await screen(.top)
                let asked = say(el.main, q.question, style: .small)
                let stack = stage.add(el.main, .buttons(ButtonGroup(buttons: q.options.map { ButtonSpec(label: $0) }
                                                                        + [ButtonSpec(label: ASK.none, quiet: true)], stacked: true)), fades: true)
                try await asked.done
                set(stack, .on)
                let picked = try await choose((q.options + [INLINE.noneOfThese]).enumerated().map { (stack.button($0.offset), $0.element) })
                probe = ProbeAnswer(question: q.question, answer: picked)
                continue
            case .line(let said, let src, let p, let m, _)?:
                matter = m
                plan = p ?? plan
                line = said
                source = src.rawValue
            case nil:
                break
            }

            event(.restate(source: source, attempt: attempt))
            let el = try await screen(.top)
            add(el.main, .meta(ASK.isThis, red: false))
            let m = say(el.main, line, style: .matter, stagger: 0)
            let row = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: ASK.yes), ButtonSpec(label: ASK.no, quiet: true)])),
                                fades: true)
            try await m.done
            set(row, .on)
            if try await choose([(row.button(0), true), (row.button(1), false)]) {
                return .matter(line: try await sealMatter(line, guardian, attempt: attempt, edited: false), plan: plan, matter: matter)
            }

            rejected.append(line)
            if rejected.count >= 2 || source != "model" {
                let edited = try await sayItYourWay(line)
                // Her own words now: the same checks as when she first told it.
                if Safety.flagsCrisis(edited) { return .crisis(local: true) }
                if let no = Bounds.declineOf(edited) { return .decline(no, local: true) }
                return .matter(line: try await sealMatter(edited, guardian, attempt: attempt, edited: true), plan: plan, matter: matter)
            }
        }
    }

    // js: asking.js#sayItYourWay 0f01d9f4
    func sayItYourWay(_ line: String) async throws -> String {
        let el = try await screen(.top)
        let v = say(el.main, ASK.yourWay, style: .small)
        let ta = add(el.main, .field(FieldSpec(label: INLINE.theMatter, placeholder: "", maxLength: 240, multiline: true, initial: line,
                                               minWords: 4, kind: .yourWay)))
        add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: ASK.yes)])))
        try await v.done
        let reply = try await ask(.field(item: ta.id, maxLength: 240))
        guard case .text(let typed) = reply else { throw StageError.unexpected(reply) }
        return JS.splitSpaces(JS.trim(typed ?? line)).filter { !$0.isEmpty }.joined(separator: " ")
    }

    // js: asking.js#sealMatter 9af7f1bc
    /// The matter is named and sealed: from here it is the lamp's name.
    func sealMatter(_ line: String, _ guardian: GuardianKey, attempt: Int, edited: Bool) async throws -> String {
        event(.confirm(attempt: attempt, edited: edited))
        let el = try await screen()
        add(el.main, .meta(INLINE.theMatter, red: false))
        add(el.main, .matter(line))
        let seal = add(el.main, .seal(SealSpec(bija: GUARDIANS[guardian].bija, small: true)))
        try await wait(900)
        set(seal, .stamped)
        stage.fx.post(.flare(item: seal.id, use: .stampMatter))
        let v = say(el.main, ASK.sealed, style: .small)
        try await v.done
        try await wait(700)
        return line
    }

    // js: asking.js#declined cbc829fb
    /// Not this one, gently. Nothing is cast, lit or sold, and nothing is used up. Doc 12 §10.
    public func declined(_ kind: DeclineKind) async throws {
        let el = try await screen()
        add(el.main, .meta(DECLINE.meta, red: false))
        let v = say(el.main, DECLINE[kind] ?? DECLINE.health, style: .small)
        try await v.done
        try await wait(900)
        let a = say(el.main, DECLINE.after, style: .small)
        try await a.done
        let again = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: DECLINE.again)])))
        try await clicked(again.button(0))
    }

    // js: asking.js#planAhead 51f9a34d
    /// Before the sky turns, the guardian lays out what it will bring, one tool to a line. Doc 12 §6.3. Each row's
    /// picture is named for the view: the lot, the stars, the guardian's stamped seal, the lamp.
    public func planAhead(plan: Plan, guardian: GuardianKey, sealed: DayKey) async throws {
        let el = try await screen()
        add(el.main, .meta(PLAN.meta, red: false))
        var rows = [PlanRow(icon: "lot", text: PLAN.lot)]
        if plan.route == .when, let act = plan.act { rows.append(PlanRow(icon: "stars", text: PLAN.when(act))) }
        if plan.route == .between { rows.append(PlanRow(icon: "stars", text: PLAN.between)) }
        if let day = Compose.markFor(plan: plan, sealed: sealed) {
            rows.append(PlanRow(icon: "seal:" + GUARDIANS[guardian].bija, text: PLAN.mark(day)))
        }
        rows.append(PlanRow(icon: "lamp", text: PLAN.lamp))
        let list = add(el.main, .plan([]))
        for n in rows.indices {
            update(list, to: .plan(Array(rows[...n])))
            try await wait(60)
            try await wait(1500)
        }
        event(.plan(route: plan.route, act: plan.act, occasion: plan.occasion))
        try await tap(el.main, delay: 600)
    }

    // js: asking.js#theirStar 86a91176
    /// Their birthday, for the current between two stars (doc 12 §5). It is read once, turned into their star, and
    /// dropped: only the pair of kinds goes on. Resolves with the between, or nil if she doesn't know. "Reckon it"
    /// answers the dates; "I don't know" answers nothing (`.text(nil)`).
    public func theirStar(_ natal: Int) async throws -> Between? {
        let el = try await screen()
        let v = say(el.main, BETWEEN.ask, style: .small)
        let top = Civil.night(of: s.day.now(), in: s.day.zone, boundaryHour: 0).y
        let box = stage.add(el.main, .dates(DateSpec(years: Array((1920...top).reversed()), months: INLINE.months,
                                                     labels: [INLINE.month, INLINE.day, INLINE.year])), fades: true)
        let note = stage.add(el.main, .note(BETWEEN.note, plain: false), fades: true)
        let row = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: BETWEEN.reckon, disabled: true),
                                                                    ButtonSpec(label: BETWEEN.dontKnow, quiet: true)])), fades: true)
        try await v.done
        for x in [box, note, row] { set(x, .on) }

        let reply = try await ask(.dates(item: box.id))
        var given: DayKey?
        switch reply {
        case .dates(let d): given = d
        case .text(nil): given = nil
        default: throw StageError.unexpected(reply)
        }
        let line = fading([v.item], ms: 400)
        event(.between(given: given != nil))
        guard let date = given else {
            try await vanish(box, note, row, ms: 300)
            try await faded(line)
            let u = say(el.main, BETWEEN.unknown, style: .small)
            try await u.done
            try await wait(1200)
            return nil
        }

        // Their star is all that is kept. The date turns to light and is gone.
        let theirs = Rules.mansionOf(date)
        let shown = "\(INLINE.monthsShort[date.m - 1]) \(date.d) \(date.y)"
        let big = replace(box, with: .bigDate(shown))
        try await vanish(note, row, ms: 300)
        try await faded(line)
        try await wait(500)
        stage.fx.post(.dissolve(item: big.id, words: [shown], style: .plain))
        try await wait(DissolveStyle.plain.ms)
        stage.fx.post(.flare(item: el.id, use: .theirStar))
        remove(big)
        let t = say(el.main, BETWEEN.theirs(theirs), style: .small)
        try await t.done
        try await wait(1400)
        return Rules.betweenOf(natal, theirs)
    }
}
