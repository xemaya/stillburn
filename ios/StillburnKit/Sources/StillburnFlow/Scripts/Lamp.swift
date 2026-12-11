// lamp.js (C): the lamp. The first night, the nights after, returning the vow. The native parts are marked: the lamp is
// kept on the phone before the server is asked (pending-lamp), a call that fails waits in the outbox (outbox), a 402
// asks for the next lamp before trying again (paywall-402), a 409 takes the server's own lamp (Q7 a), the shop sells
// the packs with StoreKit (storekit-shop), and each later night's first screen raises the line that no person is on
// the other side (disclosure).

import Foundation
import StillburnRules
import StillburnWire

/// lamp.js lampView's three elements: the lamp (its hit and orb are one item), its night, the seven dots.
struct LampView {
    let hit: Item
    let meta: Item
    let nights: Item
}

/// lamp.js lampRoom: a later night's screen, the lamp on it, and below it one place for words.
struct LampRoom {
    let el: Screen
    let view: LampView
    var slot: Region { el.slot }
    var below: Region { el.below }
}

/// What giveToLamp resolves with: the web's true, false or 'crisis'.
enum Given: Equatable { case gave, kept, crisis }

extension Flow {
    // js: lamp.js#lampView df9df30c
    @discardableResult func lampView(_ el: Screen, _ night: Int, lit: Bool = true) -> LampView {
        let hit = add(el.main, .orb(lit ? .flicker : .out))
        let meta = add(el.main, .meta(LAMP.meta(night), red: false))
        let nights = add(el.main, .nights(lit: night))
        return LampView(hit: hit, meta: meta, nights: nights)
    }

    // js: lamp.js#firstLamp 5dfa1533
    /// Light the first lamp, and keep it. Ends at rest (parked). Returns false, with no lamp kept, when a 402 sent her
    /// to the next lamp and she set it down (deviation paywall-402), or when the lamp is gone from the phone by the time
    /// she rests: boot then rests her in the sanctuary, as after lampFor, and she can bring something else (C10).
    @discardableResult public func firstLamp(reading: StoredReading, warm: Warm?) async throws -> Bool {
        var el = try await screen()
        lampView(el, 1)
        guard try await light(reading) else { return false }
        // native: paywall-402. The paywall after a 402 put up its own screen, and she bought the lamp: it is put back
        // before its words, as nightly puts its room back after clearing again (the review of 2026-12-10).
        if el.leftAt != nil {
            el = try await screen()
            lampView(el, 1)
        }
        // The lamp she took in the warm-up foretold this one: said of her first lamp only.
        let first = (s.phone.get().past ?? []).isEmpty
        event(.lamp)
        var words = [LAMP.first]
        if first, warm?.object == .lamp, reading.remedy != .lamp { words.append(READING.foretold(.lamp)) }
        try await say(el.main, words.joined(separator: " "), style: .small, stagger: 1400).done
        try await tap(el.main, text: INLINE.rest)
        guard let lamp = s.phone.get().lamp else { return false }
        try await resting(lamp)
    }

    // native: pending-lamp, outbox, paywall-402, lamp-lit-elsewhere
    /// The web's `api.lamp(...)` then `local.set({ lamp })`. Natively the lamp is kept first, with no server id
    /// (`local` names it for the outbox), and the id is filled in from the answer, so a kill between the two loses
    /// nothing. Offline or failing: kept on the phone, and the outbox asks again. 409 lit: the server's own lit lamp,
    /// when it is this one (its 201 was lost); a lamp she let go whose close can still land is closed first, and this
    /// one asked for once more, behind its close (the review of 2026-12-10); any other lamp burning there: this one is
    /// kept on the phone without an id, as lamp.js keeps it, and nothing more is sent for it. 402: the lamp is not kept
    /// while she is offered the next one (B's paywall); a lamp counted, the same lamp is kept again and asked for once
    /// more; false when she sets it down.
    func light(_ reading: StoredReading) async throws -> Bool {
        let now = s.day.now()
        let lamp = StoredLamp(id: nil, night: 1, lastDay: reading.sealedDay, lastAt: Self.epochMS(now), vow: nil, reading: reading)
        s.phone.set { $0.lamp = lamp }
        let request = LampRequest(sealedDay: reading.sealedDay, door: reading.door, shadow: reading.shadow, block: reading.block,
                                  remedy: reading.remedy, lot: reading.lot.number, grade: reading.lot.grade,
                                  loosenNight: reading.loosen.night, matter: reading.matter)
        let api = s.api, phone = s.phone, outbox = s.outbox
        for attempt in 0..<2 {
            if attempt == 1 { s.phone.set { $0.lamp = lamp } }
            let answer: Result<String?, APIFailure> = try await commit("lightLamp") {
                var again = true
                while true {
                    do {
                        let lit = try await api.lightLamp(request)
                        phone.set { $0.lamp?.id = lit.id }
                        return .success(lit.id)
                    } catch APIFailure.server(.needsLamp) {
                        return .failure(.server(.needsLamp))
                    } catch APIFailure.server(.lit) {
                        guard let me = try? await api.me() else {
                            // Which lamp burns there is not known: the outbox asks again, and sees then.
                            outbox.enqueue(.lightLamp(request, lamp: lamp.local, at: now))
                            return .success(nil)
                        }
                        // Q7 (a): adopt the server's lit lamp when it is this one.
                        if let theirs = me.litLamp, Reconcile.same(lamp, theirs) {
                            phone.set { $0.lamp?.id = theirs.id }
                            return .success(theirs.id)
                        }
                        // 409 lit (a): the lamp she let go is closed first (queued, and sent ahead of this one by
                        // FlushingAPI), and this lamp asked for once more. None burns there any more: asked again too.
                        if again, me.litLamp.map({ outbox.closeFirst($0) }) ?? true {
                            again = false
                            continue
                        }
                        // (b): kept on the phone without an id; nothing more is sent for it.
                        return .success(nil)
                    } catch {
                        outbox.enqueue(.lightLamp(request, lamp: lamp.local, at: now))
                        return .success(nil)
                    }
                }
            }
            guard case .failure = answer else { return true }
            // 402: the ledger is the server's. The lamp is not kept while she decides, nor anything queued for it: a
            // kill on the paywall, or a trip to the App Store and back (Reconcile registers a lamp it finds there),
            // would light a lamp nobody paid for (the review of 2026-12-10). The next lamp is offered once, by the
            // paywall itself: the 402 says the server was asked and her balance is below one (lampFor would let a
            // first lamp through as free when /api/me fails). A lamp counted, ask again.
            s.outbox.drop(lamp: lamp.local)
            s.phone.set { $0.lamp = nil }
            guard attempt == 0, try await paywall() else { break }
        }
        return false
    }

    // js: lamp.js#resting 477692f8
    /// The lamp, lit, until tomorrow night. Parks: the chrome opens the sheets from here (the corner word, and the mark
    /// again: its button is tagged `opens: .mark`, which the views send to StageActions.openMark -> FlowHost.openMark),
    /// and FlowHost starts the next night.
    public func resting(_ lamp: StoredLamp) async throws -> Never {
        let el = try await screen()
        keepingEntry(el)
        lampView(el, lamp.night)
        let words = lamp.night < 7 || lamp.vow == nil ? LAMP.resting : lamp.vow == "yes" ? NIGHTLY.saidYes : NIGHTLY.saidNo
        add(el.main, .voice(.small, sentences: Sentences.split(words)))
        add(el.main, .note(lamp.reading.line, plain: false))
        // The mark given with this lamp, to see again or keep, until the lamp closes.
        if let mark = Compose.markOfLamp(mark: lamp.reading.mark, lot: lamp.reading.lot, chart: s.phone.get().chart) {
            add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.again(mark.label), quiet: true, opens: .mark)])))
        }
        try await park()
    }

    // js: lamp.js#evening 1bf6a3bb
    /// Minutes since six in the evening, so that one in the morning counts as later than eleven at night.
    nonisolated static func evening(_ d: Date, in zone: TimeZone) -> Int {
        let c = Civil.clock(of: d, in: zone)
        return (c.hour * 60 + c.minute - 18 * 60 + 1440) % 1440
    }

    /// nightly's opener (map-flow-back 8.3): missed after a gap of more than one night, else by the hour against last
    /// night's, within half an hour the same.
    nonisolated static func opener(gap: Int, now: Date, lastAt: Date, in zone: TimeZone) -> String {
        let diff = evening(now, in: zone) - evening(lastAt, in: zone)
        return gap > 1 ? NIGHTLY.missed : abs(diff) <= 30 ? NIGHTLY.same : diff < 0 ? NIGHTLY.earlier : NIGHTLY.later
    }

    // js: lamp.js#nightly d1d0425b
    /// Coming back on a later night (doc 12 §7). Nights 2 to 6: a line about tonight, one question about the block, a
    /// word back and what kind of night it is, perhaps the act again, one thing given to the lamp, and the lamp tended.
    /// Night 7 asks whether it has given, or, when it is the night to act, says so and asks on the night after. No
    /// model at night. Returns once the lamp has closed and she can bring something else; parks otherwise.
    public func nightly(_ lamp: StoredLamp) async throws {
        let now = s.day.now()
        let zone = s.day.zone
        let today = Civil.night(of: now, in: zone)
        let last = lamp.lastDay
        if Rules.daysBetween(last, today) <= 0 { try await resting(lamp) }
        if lamp.night >= 7, lamp.vow == "yes" { return try await returnVow(lamp, today) }
        if lamp.night >= 7, lamp.vow == "no" { return letGo(lamp) }

        let gap = Rules.daysBetween(last, today)
        let lastAt = lamp.lastAt > 0 ? Date(timeIntervalSince1970: lamp.lastAt / 1000) : now
        let opener = Self.opener(gap: gap, now: now, lastAt: lastAt, in: zone)
        let rd = lamp.reading
        let chart = s.phone.get().chart
        let loosen = rd.loosen.night > 0 ? rd.loosen.night : 5
        let t = chart.map {
            Rules.tonightOf(TonightInput(natal: $0.natal, sealed: rd.sealedDay, today: today, loosen: loosen, actDay: rd.when?.day,
                                         markDay: rd.mark?.day))
        }

        var room = try await lampRoom(lamp.night, lit: lamp.night >= 7)
        // native: disclosure. The first screen of a later night says no person is on the other side (the chrome's line).
        stage.raiseDisclosure()
        try await speak(room, opener)
        try await wait(900)
        // The seventh night was tended, and she has not said yet whether it gave.
        if lamp.night >= 7 {
            var kept = lamp
            kept.lastDay = today
            kept.lastAt = Self.epochMS(now)
            try await seventh(room, kept, today, past: true)
        }

        if lamp.night + 1 < 7, let t, let chart, !NIGHT_ASK[rd.block].isEmpty {
            let answer = try await askAbout(room, NIGHT_ASK[rd.block])
            let cls = Rules.shadowOf(rd.door, rd.shadow)?.cls ?? "season"
            try await speak(room, NIGHT_REPLY[cls, answer], tonightLine(t, act: rd.when?.act))
            try await tap(room.el.main, delay: 1400)
            var again = false
            if answer == .worse, !t.still, rd.remedy != .lamp {
                try await clearAgain(rd.remedy, line: rd.line, guardian: chart.guardian, intro: NIGHTLY.again)
                again = true
                room = try await lampRoom(lamp.night)
            }
            let gave = try await giveToLamp(room)
            event(.night(answer: answer.rawValue, again: again, gave: gave == .gave))
            if gave == .crisis {
                event(.crisis(where: "phone"))
                try await crisis()
                room = try await lampRoom(lamp.night)
            }
        }

        // The seventh night is the night to act: she is told so, and whether it gave is asked on the night after, once
        // she has done it, not before.
        let act = rd.when?.act
        let actTonight = lamp.night + 1 >= 7 && (t?.act ?? false) && act != nil
        if actTonight, let t {
            try await speak(room, tonightLine(t, act: act))
            try await tap(room.el.main, delay: 1400)
        }

        let next = try await tend(room, lamp, today, now)
        if next.night >= 7, !actTonight { try await seventh(room, next, today) }
        let phase: Phase = t?.phase ?? (next.night < loosen ? .before : next.night == loosen ? .gives : .after)
        try await speak(room, actTonight ? NIGHTLY.tellMe : Self.phaseLine(phase))
        try await tap(room.el.main, text: INLINE.rest)
        try await resting(next)
    }

    /// copy.js NIGHTLY[phase].
    nonisolated static func phaseLine(_ p: Phase) -> String {
        switch p {
        case .before: return NIGHTLY.before
        case .gives: return NIGHTLY.gives
        case .after: return NIGHTLY.after
        }
    }

    // js: lamp.js#seventh cfd87c88
    /// The seventh night: has it given? "It has": the vow is returned on a night after this one. "Not yet": a free
    /// closing, the lamp tied and left with the guardian. No shop and no next lamp here (doc 10 §8). `past`: asked on a
    /// night after the seventh.
    func seventh(_ room: LampRoom, _ lamp: StoredLamp, _ today: DayKey, past: Bool = false) async throws -> Never {
        try await speak(room, past ? NIGHTLY.seventhPast : NIGHTLY.seventh)
        let row = add(room.below, .buttons(ButtonGroup(buttons: [ButtonSpec(label: NIGHTLY.yes), ButtonSpec(label: NIGHTLY.notYet, quiet: true)])))
        let gave = try await choose([(row.button(0), true), (row.button(1), false)])
        event(.vow(yes: gave))
        var kept = lamp
        kept.vow = gave ? "yes" : "no"
        // The web keeps `{...lamp, vow}`: here only what that changes, the vow, on this lamp only, so an id the outbox
        // filled in since the night read the lamp stays (the review of 2026-12-10).
        s.phone.set { [kept] st in
            guard st.lamp?.local == kept.local else { return }
            st.lamp?.vow = kept.vow
        }
        if !gave { closeLamp(kept, .tied, today) }
        try await speak(room, gave ? NIGHTLY.saidYes : NIGHTLY.saidNo)
        try await tap(room.el.main, text: INLINE.rest)
        try await resting(kept)
    }

    // js: lamp.js#returnVow 78e58e8d
    /// The night after "It has" (doc 07 §9.1, doc 12 §6). She holds the lamp one last time; it turns to gold, her matter
    /// goes into it, and the guardian's seal closes over it. Then, and only then, the shop.
    func returnVow(_ lamp: StoredLamp, _ today: DayKey) async throws {
        let chart = s.phone.get().chart
        let room = try await lampRoom(7, lit: true)
        let (el, view) = (room.el, room.view)
        // native: disclosure, as nightly.
        stage.raiseDisclosure()
        try await speak(room, VOW.open)
        try await wait(900)
        try await speak(room, VOW.hold)
        let hl = holdHint(el.main, VOW.hint, delay: 1000)
        try await hold(view.hit, ms: 2400, hint: hl)
        hl.clear()
        // The orb turns gold under its flicker: inside the item, and the flicker still names it, so no line.
        stage.set(view.hit, .gold, logged: false)
        set(view.nights, .gold)
        stage.fx.post(.flare(item: view.hit.id, use: .gold))
        try await stage.vanish(regionItems(room.slot), ms: 400)

        // Her matter, as she confirmed it, goes into the lamp.
        let words = Self.wrap(lamp.reading.line, 26).filter { !$0.isEmpty }
        if !words.isEmpty {
            let shown = stage.add(room.slot, .giftWords(lines: words, vow: true), fades: true)
            try await wait(60)
            set(shown, .on)
            try await wait(2200)
            stage.fx.post(.dissolve(item: shown.id, words: words, to: view.hit.id, style: .vow))
            try await wait(DissolveStyle.vow.ms + DissolveStyle.vow.stagger * Double(words.count - 1))
            remove(shown)
        }

        // The lamp goes up, and the guardian's seal closes over where it stood: the seal goes into the orb, under its
        // flicker, then the flicker comes off (gold names it then); `away` is the orb's own class, not in a signature.
        let bija = chart.map { GUARDIANS[$0.guardian].bija } ?? ""
        let vs = SealSpec(bija: bija, small: true, vow: true)
        update(view.hit, to: .orb(.flicker, vowSeal: vs))
        update(view.hit, to: .orb(.gold, vowSeal: vs))
        stage.set(view.hit, .away, logged: false)
        try await wait(1100)
        // Stamped: the view's state, no line.
        update(view.hit, to: .orb(.gold, vowSeal: SealSpec(bija: bija, small: true, vow: true, stamped: true)))
        stage.fx.post(.flare(item: view.hit.id, use: .stampVow))
        update(view.meta, to: .meta(VOW.meta, red: false))
        closeLamp(lamp, .returned, today)
        archive(lamp, .returned)
        try await speak(room, VOW.taken)
        try await tap(el.main)
        try await shop()
    }

    // js: lamp.js#shop 47eb9781
    // native: storekit-shop
    /// The shop, in the moment after a returned vow, and only then (doc 07 §9.1). The packs are the App Store's, with
    /// its prices; the web's preview note and gift never appear. Buying in the shop is walk P05.
    func shop() async throws {
        let el = try await screen()
        add(el.main, .meta(VOW.shopMeta, red: false))
        try await say(el.main, VOW.shop, style: .small).done
        let packs = stage.add(el.main, .packs(await self.packs().offers), fades: true)
        let row = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: VOW.bring), ButtonSpec(label: VOW.later, quiet: true)])),
                            fades: true)
        try await wait(60)
        for x in [packs, row] { set(x, .on) }
        let choice = try await choose([(row.button(0), "bring"), (row.button(1), "later")])
        event(.shop(choice: choice))
        if choice == "later" { try await sanctuary() }
    }

    // js: lamp.js#sanctuary 480431d0
    /// No lamp burning: the guardian's seal, and one way in.
    public func sanctuary() async throws {
        let chart = s.phone.get().chart
        let el = try await screen()
        keepingEntry(el)
        if let chart {
            // Stamped before it is put down: born so, no line.
            add(el.main, .seal(SealSpec(bija: GUARDIANS[chart.guardian].bija, small: true, stamped: true)))
        }
        try await say(el.main, VOW.rest, style: .small).done
        let go = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: VOW.bring, quiet: true)])))
        try await clicked(go.button(0))
    }

    // js: lamp.js#letGo 1e375f07
    /// Tied on the seventh night, and now a night later: it is over, and nothing is owed.
    func letGo(_ lamp: StoredLamp) {
        sendClose(lamp, .tied, day: lamp.lastDay)
        archive(lamp, .tied)
    }

    // js: lamp.js#closeLamp 6be56ccd
    func closeLamp(_ lamp: StoredLamp, _ outcome: CloseOutcome, _ today: DayKey) {
        event(.close(outcome))
        sendClose(lamp, outcome, day: today)
    }

    // native: outbox
    /// The web's `if (lamp.id) api.close(...).catch(() => {})`, never awaited. Natively the close is written into the
    /// outbox first, as never tried, and a forced flush sends it at once: killed while it is in flight, the app keeps it
    /// there for the next launch's flush, so a lamp she let go is not adopted back with its close lost (the review of
    /// 2026-12-10). The outbox drops it only on a definitive answer. A lamp without a server id yet: the close waits
    /// there behind its lightLamp.
    func sendClose(_ lamp: StoredLamp, _ outcome: CloseOutcome, day: DayKey) {
        let outbox = s.outbox
        let close = CloseRequest(id: serverID(of: lamp) ?? "", outcome: outcome, day: day)
        outbox.enqueue(.close(close, lamp: lamp.local, at: s.day.now()), tried: false)
        background("close") { await outbox.flush(force: true, wait: true) }
    }

    /// The lamp's server id now: the phone's while it holds this lamp, since the outbox or Reconcile may have filled it
    /// in after the night read the lamp (the review of 2026-12-10), else the one it was read with.
    func serverID(of lamp: StoredLamp) -> String? {
        s.phone.get().lamp.flatMap { $0.local == lamp.local ? $0.id : nil } ?? lamp.id
    }

    // js: lamp.js#archive cfc54f4b
    /// The lamp leaves this phone. Her words go with it; only the day and how it ended stay.
    func archive(_ lamp: StoredLamp, _ outcome: CloseOutcome) {
        let ended: PastOutcome = outcome == .returned ? .returned : .tied
        s.phone.set { $0.lamp = nil; $0.past = ($0.past ?? []) + [PastLamp(day: lamp.reading.sealedDay, outcome: ended)] }
    }

    // js: lamp.js#lampRoom 509377bd
    /// A later night's screen: the lamp, its seven nights, and below them one place for words.
    func lampRoom(_ night: Int, lit: Bool = false) async throws -> LampRoom {
        let el = try await screen(.night)
        return LampRoom(el: el, view: lampView(el, night, lit: lit))
    }

    // js: lamp.js#speak f5ee2f25
    /// Clear what is under the lamp, then say these lines, one after the other.
    func speak(_ room: LampRoom, _ lines: String?...) async throws {
        try await stage.vanish(regionItems(room.slot) + regionItems(room.below), ms: 400)
        for (i, text) in lines.compactMap({ $0 }).filter({ !$0.isEmpty }).enumerated() {
            if i > 0 { try await wait(700) }
            try await say(room.slot, text, style: .small, stagger: 1100).done
        }
    }

    /// The items in a region now, in order (the web's `[...region.children]`).
    func regionItems(_ r: Region) -> [Item?] {
        guard let screen = stage.screens.last(where: { $0.id == r.screen }) else { return [] }
        return screen.items.filter { $0.region == r }
    }

    // js: lamp.js#askAbout cf9c28c2
    /// One question about the block, three answers. Resolves with worse, better or same.
    func askAbout(_ room: LampRoom, _ ask: [String]) async throws -> NightAnswer {
        try await speak(room, ask.first)
        let answers = Array(ask.dropFirst())
        let stack = stage.add(room.below, .buttons(ButtonGroup(buttons: answers.map { ButtonSpec(label: $0) }, stacked: true)), fades: true)
        try await wait(60)
        set(stack, .on)
        return try await choose(answers.indices.map { (stack.button($0), ANSWERS[$0]) })
    }

    // js: lamp.js#giveToLamp e4db0a22
    /// One thing from today, given to the lamp. The words burn into it here: they are never sent or kept, and are only
    /// checked on this phone for a crisis.
    func giveToLamp(_ room: LampRoom) async throws -> Given {
        try await speak(room, GIFT.ask)
        // One item: the input, the note under it, and Give (off until there are words, the view's) / Not tonight.
        let box = stage.add(room.below, .giftBox(FieldSpec(label: GIFT.placeholder, placeholder: GIFT.placeholder, maxLength: 90,
                                                           multiline: false, kind: .gift),
                                                 note: GIFT.note,
                                                 buttons: ButtonGroup(buttons: [ButtonSpec(label: GIFT.give, disabled: true),
                                                                                ButtonSpec(label: GIFT.skip, quiet: true)])),
                            fades: true)
        try await wait(60)
        set(box, .on)
        // Give, with her words, or Not tonight (nil).
        let reply = try await ask(.field(item: box.id, maxLength: 90))
        guard case .text(let typed) = reply else { throw StageError.unexpected(reply) }
        guard let given = typed.map(JS.trim), !given.isEmpty else { return .kept }
        if Safety.flagsCrisis(given) { return .crisis }

        // The words, a line at a time, rise into the lamp, and are gone.
        let lines = Self.wrap(given, 24)
        let shown = replace(box, with: .giftWords(lines: lines, vow: false))
        try await stage.vanish(regionItems(room.slot), ms: 400)
        try await wait(400)
        stage.fx.post(.dissolve(item: shown.id, words: lines, to: room.view.hit.id, style: .gift))
        try await wait(DissolveStyle.gift.ms + DissolveStyle.gift.stagger * Double(max(0, lines.count - 1)))
        stage.fx.post(.flare(item: room.view.hit.id, use: .gift))
        remove(shown)
        try await speak(room, GIFT.given)
        try await wait(1000)
        return .gave
    }

    // js: lamp.js#wrap c8c71dfc
    /// Break words into lines of about n characters, at the spaces.
    nonisolated static func wrap(_ text: String, _ n: Int) -> [String] {
        var out: [String] = []
        var line = ""
        for w in splitOnSpaces(text) {
            if !line.isEmpty, line.utf16.count + 1 + w.utf16.count > n {
                out.append(line)
                line = w
            } else {
                line = line.isEmpty ? w : line + " " + w
            }
        }
        if !line.isEmpty { out.append(line) }
        return out
    }

    /// `text.split(/\s+/)`: the JS whitespace set, and empty strings kept at the ends ("" -> [""], " a" -> ["", "a"]).
    nonisolated static func splitOnSpaces(_ text: String) -> [String] {
        var out: [String] = []
        var word = String.UnicodeScalarView()
        var inSpace = false
        for u in text.unicodeScalars {
            if JS.isSpace(u) {
                if !inSpace { out.append(String(word)); word = String.UnicodeScalarView(); inSpace = true }
            } else {
                word.append(u)
                inSpace = false
            }
        }
        out.append(String(word))
        return out
    }

    // js: lamp.js#tend e9b907ae
    /// Hold the lamp until it's bright again, and count the night. Resolves with the lamp as kept.
    func tend(_ room: LampRoom, _ lamp: StoredLamp, _ today: DayKey, _ now: Date) async throws -> StoredLamp {
        try await speak(room, LAMP.tend)
        let (el, view) = (room.el, room.view)
        let hl = holdHint(el.main, LAMP.tendHint, delay: 1000)
        try await hold(view.hit, ms: 1400, hint: hl)
        hl.clear()
        // The orb inside the hit: `out` comes off, then `flicker` goes on, one line each.
        update(view.hit, to: .orb(.held))
        update(view.hit, to: .orb(.flicker))
        stage.fx.post(.flare(item: view.hit.id, use: .lamp))

        let next = try await countNight(lamp, today, now)
        event(.tend(night: next.night))
        update(view.meta, to: .meta(LAMP.meta(next.night), red: false))
        update(view.nights, to: .nights(lit: next.night))
        return next
    }

    // native: outbox
    /// tend's server-then-phone step, shielded from a restart (Flow.commit): the server's count when it answers, else
    /// one more here, and the call waits in the outbox (a lamp without a server id waits for its lightLamp there).
    /// The night read the lamp at launch; the outbox (a lightLamp answered) or Reconcile may have given it its server
    /// id since. So the id is the phone's, and only the night, lastDay and lastAt are written, on this lamp only: the
    /// id stays, and a lamp closed meanwhile does not come back (the review of 2026-12-10).
    func countNight(_ lamp: StoredLamp, _ today: DayKey, _ now: Date) async throws -> StoredLamp {
        let api = s.api, phone = s.phone, outbox = s.outbox
        let nowMS = Self.epochMS(now)
        let local = lamp.local
        return try await commit("tend") {
            var night = lamp.night + 1
            if let id = phone.get().lamp.flatMap({ $0.local == local ? $0.id : nil }) ?? lamp.id {
                do {
                    switch try await api.tend(TendRequest(id: id, day: today)) {
                    case .tended(let n, _), .already(let n): night = n
                    case .done: night = 7
                    }
                } catch {
                    outbox.enqueue(.tend(TendRequest(id: id, day: today), lamp: lamp.local, at: now))
                }
            } else {
                outbox.enqueue(.tend(TendRequest(id: "", day: today), lamp: lamp.local, at: now))
            }
            phone.set { st in
                guard st.lamp?.local == local else { return }
                st.lamp?.night = night
                st.lamp?.lastDay = today
                st.lamp?.lastAt = nowMS
            }
            var next = phone.get().lamp.flatMap { $0.local == local ? $0 : nil } ?? lamp
            next.night = night
            next.lastDay = today
            next.lastAt = nowMS
            return next
        }
    }

    /// `Date.now()`: epoch milliseconds.
    nonisolated static func epochMS(_ d: Date) -> Double { (d.timeIntervalSince1970 * 1000).rounded(.down) }
}
