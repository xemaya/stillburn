// opening.js (B): the door, the warm-up (the hour, the breath, the object) and inviting the guardian (the birth night,
// the haze, the eyes, the name, the seal). docs/review-2026-12-08/09-the-opening.md

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // MARK: The door

    // js: opening.js#gate 40c17be9
    /// The door. The launch's invitation is tried first; without one, or if the server refuses it, the door asks for
    /// the code until the server gives a session. A refused code says why under the field.
    @discardableResult public func gate(_ code: String?) async throws -> SessionResponse {
        if let code, let joined = try? await s.api.join(invite: code) { return joined }
        let el = try await screen()
        add(el.main, .meta(INLINE.stillburn, red: false))
        let v = say(el.main, GATE.line)
        let input = add(el.main, .field(FieldSpec(label: GATE.placeholder, placeholder: GATE.placeholder, maxLength: 12,
                                                  multiline: false, initial: code ?? "", kind: .code)))
        // The web's blank note is one no-break space.
        let msg = add(el.main, .note("\u{00A0}", plain: false))
        add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: GATE.enter)])))
        try await v.done
        while true {
            let reply = try await ask(.field(item: input.id, maxLength: 12))
            guard case .text(let typed) = reply else { throw StageError.unexpected(reply) }
            do {
                return try await s.api.join(invite: typed ?? "")
            } catch let APIFailure.server(e) where e == .busy || e == .limit {
                update(msg, to: .note(GATE.busy, plain: false))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                update(msg, to: .note(GATE.wrong, plain: false))
            }
        }
    }

    // MARK: Beat 1: the hour she came

    // js: opening.js#arrival e223b2a5
    /// The day, the time and the moon, then the line for the moment she came.
    public func arrival() async throws {
        let now = s.day.now()
        let clock = Civil.clock(of: now, in: s.day.zone)
        let el = try await screen()
        let meta = stage.add(el.main, .meta(arrivalMeta(hour: clock.hour, minute: clock.minute, weekday: clock.weekday,
                                                        phase: Rules.moonPhase(now)), red: false), fades: true)
        try await wait(700)
        set(meta, .on)
        try await wait(1200)
        let v = say(el.main, arrivalLine(hour: clock.hour, weekday: clock.weekday,
                                         holiday: Rules.holidayOf(Civil.night(of: now, in: s.day.zone)),
                                         fullMoon: Rules.isFullMoon(now)))
        try await v.done
        try await tap(el.main)
        event(.arrive(hour: clock.hour))
    }

    // MARK: Beat 2: the breath

    // js: opening.js#breath f1780608
    /// She rests her thumb on the light and lets go when she is full. Resolves with how long (ms, rounded) and its
    /// bucket. The orb grows while it is held (the view's, from the press).
    public func breath() async throws -> (ms: Double, bucket: BreathBucket) {
        let el = try await screen()
        let prompt = say(el.main, BREATH_PROMPT, style: .small)
        let orb = add(el.main, .orb(.idle))
        try await prompt.done
        let nudge = hint(el.main, INLINE.pressAndHoldTheLight, delay: 5000)
        let reply = try await ask(.breath(orb: orb.id)) { [weak self] e in
            guard case .down = e, let self else { return }
            self.remove(nudge)
            self.update(orb, to: .orb(.held))
            self.set(prompt.item, .dim)
        }
        guard case .breath(let ms) = reply else { throw StageError.unexpected(reply) }
        try await vanish(prompt.item, ms: 500)
        let b = breathOf(ms)
        event(.breath(bucket: b.key.rawValue))
        let v = say(el.main, b.line, before: orb)
        try await v.done
        try await tap(el.main)
        return (JS.round(ms), b.key)
    }

    // MARK: Beat 3: take one

    /// The label under the objects before one is lifted: a no-break space, which keeps the line's height (opening.js).
    static let blank = "\u{00A0}"

    // js: opening.js#take 03397367
    /// Four objects; she lifts one, may change her mind, and takes it. Resolves with the one taken, the first lifted,
    /// how long before the first lift (ms, rounded) and whether she switched.
    public func take() async throws -> (object: WarmObject, first: WarmObject?, ms: Double, switched: Bool) {
        let el = try await screen()
        let prompt = say(el.main, TAKE_PROMPT)
        let keys: [WarmObject] = [.lamp, .key, .thread, .paper]
        let grid = stage.add(el.main, .objects(keys.map { ObjectChoice(object: $0, name: OBJECTS[$0].name) }), fades: true)
        let label = add(el.main, .meta(Self.blank, red: false))
        let keep = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: INLINE.takeIt)])), fades: true)
        try await prompt.done
        set(grid, .on)
        let reply = try await ask(.take(grid: grid.id)) { [weak self] e in
            guard case .pick(let i) = e, let self, keys.indices.contains(i) else { return }
            self.set(grid, .hasLift)
            self.update(label, to: .meta(OBJECTS[keys[i]].name, red: false))
            self.set(keep, .on)
        }
        guard case .take(let object, let first, let firstMs) = reply else { throw StageError.unexpected(reply) }
        let ms = JS.round(firstMs)
        let switched = first != object

        // The web keeps `.lifted` on the object taken, and `.objects.taken` hides the rest: the frame after the take
        // shows only that object.
        grid.picked = keys.firstIndex(of: object)
        set(grid, .taken)
        try await vanish(keep, ms: 300)
        try await vanish(prompt.item, ms: 300)
        update(label, to: .meta(Self.blank, red: false))
        event(.take(object: object, switched: switched))
        let extra = hesitationLine(ms: ms, first: first, taken: object)
        let v = say(el.main, OBJECTS[object].line + (extra.map { " " + $0 } ?? ""), style: .small, stagger: 1300)
        try await v.done
        try await tap(el.main)
        return (object, first, ms, switched)
    }

    // js: opening.js#warmClose 7343ac33
    public func warmClose() async throws {
        let el = try await screen()
        let v = say(el.main, WARM_CLOSE, stagger: 1400)
        try await v.done
        try await tap(el.main)
    }

    // MARK: The birth night

    // js: opening.js#birth d3f4f12f
    // native: age-day
    /// Her birth date. The wheels offer this year - 18 down to 1930, as the web's; the whole date is then checked, so
    /// anyone under 18 today is stopped (Native.swift underAge) and nothing is kept. The date turns to light and goes
    /// up to the one who will know her by it. Her star is not shown here: she first sees it when she turns the sky.
    public func birth() async throws -> Chart {
        let el = try await screen()
        let v = say(el.main, INVITE.birth, style: .small)
        let today = Civil.night(of: s.day.now(), in: s.day.zone, boundaryHour: 0)
        let box = stage.add(el.main, .dates(DateSpec(years: Rules.birthYears(today: today), months: INLINE.months,
                                                     labels: [INLINE.month, INLINE.day, INLINE.year])), fades: true)
        let note = stage.add(el.main, .note(INVITE.birthNote, plain: false), fades: true)
        let give = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: INVITE.give, disabled: true)])), fades: true)
        try await v.done
        for x in [box, note, give] { set(x, .on) }

        let reply = try await ask(.dates(item: box.id))
        guard case .dates(let date) = reply else { throw StageError.unexpected(reply) }
        guard Rules.isAdult(birth: date, today: today) else { try await underAge() }
        let chart = Rules.chartOf(birth: date)
        // fx.js preloadLight fetches the guardian's light ahead of its appearing; here it ships with the app, and the
        // view opens it when the appearing is posted.
        let line = fading([v.item], ms: 500)
        event(.birth)

        let shown = "\(INLINE.months[date.m - 1]) \(date.d) \(date.y)"
        let big = replace(box, with: .bigDate(shown))
        try await vanish(note, give, ms: 300)
        try await faded(line)
        try await wait(700)
        // 16 % of the screen's height above its centre.
        let p = Point2(x: 0.5, y: 0.5 - 0.16)
        stage.fx.post(.dissolve(item: big.id, words: [shown], at: p, style: .plain))
        try await wait(DissolveStyle.plain.ms)
        stage.fx.post(.flare(item: el.id, use: .birth, at: p))
        remove(big)
        try await wait(900)
        return Chart(birth: date, natal: chart.natal, guardian: chart.guardian)
    }

    // MARK: Inviting the guardian

    // js: opening.js#inviteGuardian 515ef992
    /// The haze wiped from its plate, its eyes opened, its name, its first words (who was watching, what it saw in her
    /// breath, what it is), and its seal.
    public func inviteGuardian(_ chart: Chart, _ warm: Warm?) async throws {
        let g = GUARDIANS[chart.guardian]
        let el = try await screen(.plate)
        let plate = add(el.main, .plate(PlateSpec(guardian: chart.guardian, eyes: g.eyes, haze: true)))

        // Wipe away the haze.
        var line = say(el.slot, INVITE.wipe, style: .small)
        try await line.done
        let wipeHint = hint(el.main, INVITE.wipeHint, delay: 1600)
        _ = try await ask(.wipe(plate: plate.id, need: 0.55))
        remove(wipeHint)
        update(plate, to: .plate(PlateSpec(guardian: chart.guardian, eyes: g.eyes, haze: false)))
        event(.wipe)

        // Open its eyes. First move in on the face, so the eyes are big enough to touch on a phone.
        try await vanish(line.item, ms: 400)
        set(plate, .closeup)
        let t0 = stage.clock.now
        line = say(el.slot, INVITE.eyes, style: .small)
        try await line.done
        try await wait(max(0, t0 + 1500 - stage.clock.now))
        let eyeHint = hint(el.main, INVITE.eyesHint, delay: 1400)
        // Where each eye sits once the image is scaled 2.8 times about the face, in the plate's unit square.
        let face = Point2(x: (g.eyes[0].x + g.eyes[1].x) / 2, y: (g.eyes[0].y + g.eyes[1].y) / 2)
        let zoom = 2.8
        let spots = g.eyes.map { e in Point2(x: (face.x + (e.x - face.x) * zoom) / 100, y: (face.y + (e.y - face.y) * zoom) / 100) }
        var opened = Set<Int>()
        _ = try await ask(.eyes(plate: plate.id, count: spots.count)) { [weak self] e in
            guard case .pick(let i) = e, let self, spots.indices.contains(i), !opened.contains(i) else { return }
            opened.insert(i)
            self.stage.fx.post(.flare(item: plate.id, use: .eye, at: spots[i]))
        }
        remove(eyeHint)
        event(.eyes)
        try await wait(600)
        set(plate, .awake)
        try await wait(2000)
        unset(plate, .closeup)
        try await wait(1500)

        // Its name, then its first words: who was watching, what it saw, what it is.
        try await vanish(line.item, ms: 400)
        let name = stage.add(el.slot, .guardianName(name: g.name, deva: g.deva), fades: true)
        try await wait(60)
        set(name, .on)
        try await wait(1800)
        set(plate, .small)
        try await wait(900)
        let saw = (BREATH.entries.first { $0.key == warm?.bucket } ?? BREATH.entries[1]).callback
        let words = say(el.main, INVITE.watching + " " + saw + " " + g.own, style: .small, stagger: 1500)
        try await words.done
        try await tap(el.main)

        // The seal.
        try await vanish(plate, words.item, name, ms: 600)
        line = say(el.main, INVITE.seal, style: .small)
        let seal = add(el.main, .seal(SealSpec(bija: g.bija)))
        try await line.done
        let sealHint = hint(el.main, INVITE.sealHint, delay: 1200)
        try await hold(seal, ms: 900)
        remove(sealHint)
        set(seal, .stamped)
        stage.fx.post(.flare(item: seal.id, use: .stampSeal))
        event(.seal)
        try await wait(1800)
    }
}
