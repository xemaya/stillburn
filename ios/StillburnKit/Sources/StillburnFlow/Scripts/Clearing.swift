// clearing.js (C): six ways to break it, each a small act done on the spot. Burn, seal, untie (it comes loose at its
// heart), lamp, send-off (like an old guest), call back. What each act's view reads is E's (E-native-scenes-fx, "for
// C"); the timings are the web's.

import Foundation
import StillburnRules

extension Flow {
    // js: clearing.js#clearing 748afac6
    /// The act the reading chose, then its after line and a tap.
    public func clearing(_ remedy: Remedy, line: String, guardian: GuardianKey) async throws {
        let R = REMEDIES[remedy]
        let el = try await screen()
        let v = say(el.main, R.say, style: .small)
        try await act(remedy, el, line: line, guardian: guardian, ready: v, hintText: R.hint)
        event(.clear(remedy))
        try await vanish(v.item, ms: 500)
        let after = say(el.main, R.after)
        try await after.done
        try await tap(el.main)
    }

    // js: clearing.js#clearAgain 22dc5043
    /// Once more, smaller (doc 12 §7): on a later night when it pressed, and the night is not a still one, the same act
    /// again with half the hold. It counts as part of the night, not as a new clearing.
    public func clearAgain(_ remedy: Remedy, line: String, guardian: GuardianKey, intro: String) async throws {
        let R = REMEDIES[remedy]
        let el = try await screen()
        let v = say(el.main, intro, style: .small)
        try await act(remedy, el, line: line, guardian: guardian, ready: v, hintText: R.hint, k: 0.5)
        try await vanish(v.item, ms: 500)
        try await say(el.main, R.after, style: .small).done
        try await wait(1200)
    }

    /// clearing.js ACTS[remedy]. `ready` is the line the act waits for; `k` shortens the holds, for the smaller act on
    /// a later night.
    private func act(_ remedy: Remedy, _ el: Screen, line: String, guardian: GuardianKey, ready: Line, hintText: String,
                     k: Double = 1) async throws {
        switch remedy {
        case .burn: try await burnAct(el, line: line, ready: ready, hintText: hintText, k: k)
        case .seal: try await sealAct(el, line: line, guardian: guardian, ready: ready, hintText: hintText)
        case .untie: try await untieAct(el, ready: ready, hintText: hintText, k: k)
        case .lamp: try await lampAct(el, ready: ready, hintText: hintText)
        case .sendoff: try await sendoffAct(el, line: line, ready: ready, hintText: hintText)
        case .callback: try await callbackAct(el, ready: ready, hintText: hintText, k: k)
        }
    }

    // js: clearing.js#ACTS.burn a5819d01
    /// The words burn from the bottom while she holds them; embers rise from the edge every 45 ms (real time).
    private func burnAct(_ el: Screen, line: String, ready: Line, hintText: String, k: Double) async throws {
        let paper = add(el.main, .paper(PaperSpec(lines: [line])))
        try await ready.done
        let hl = holdHint(el.main, hintText, delay: 1400)
        let stage = self.stage
        var lastEmber: StageMS = 0
        try await hold(paper, ms: 2800 * k, accumulate: true, hint: hl, onProgress: { p in
            let now = stage.clock.now
            if p > 0 && p < 1 && now - lastEmber > stage.clock.pace.stage(raw: 45) {
                lastEmber = now
                stage.fx.post(.embers(item: paper.id, count: 5))
            }
        })
        hl.clear()
        try await wait(900)
        remove(paper)
    }

    // js: clearing.js#ACTS.seal ab377b1a
    /// The guardian's seal, held, flies to the paper and stamps it; the paper dims.
    private func sealAct(_ el: Screen, line: String, guardian: GuardianKey, ready: Line, hintText: String) async throws {
        let paper = add(el.main, .paper(PaperSpec(lines: [line])))
        // The web's holder (`h('div', {}, seal)`), right after the paper: E flies the seal from it once the hold is done.
        let s = add(el.main, .seal(SealSpec(bija: GUARDIANS[guardian].bija)))
        try await ready.done
        let hl = holdHint(el.main, hintText, delay: 1200)
        try await hold(s, ms: 900, hint: hl)
        hl.clear()
        try await wait(480)
        // The web stamps the seal inside its holder: no line.
        quietly(s, .stamped)
        stage.fx.post(.flare(item: paper.id, use: .stampSeal))
        try await wait(1200)
        quietly(paper, .fadeTo(0.35), ms: 1000)
    }

    // js: clearing.js#ACTS.untie 46bdd2ba
    /// The knot loosens while she holds its heart (E draws it from the hold's progress), then fades.
    private func untieAct(_ el: Screen, ready: Line, hintText: String, k: Double) async throws {
        let knot = add(el.main, .knot)
        try await wait(30)
        try await ready.done
        let hl = holdHint(el.main, hintText, delay: 1200)
        try await hold(knot, ms: 2400 * k, accumulate: true, hint: hl)
        hl.clear()
        quietly(knot, .fadeTo(0), ms: 1200)
        try await wait(1000)
        remove(knot)
    }

    // js: clearing.js#ACTS.lamp 18a3c76a
    /// The wick, touched once, catches.
    private func lampAct(_ el: Screen, ready: Line, hintText: String) async throws {
        let hit = add(el.main, .orb(.out))
        try await ready.done
        let hl = hint(el.main, hintText, delay: 1200)
        // The web waits for one pointerdown on the lamp: a hold of no length, answered at the press.
        try await hold(hit, ms: 0)
        remove(hl)
        // The orb inside the hit: `out` comes off, then `flicker` goes on, one line each.
        update(hit, to: .orb(.held))
        update(hit, to: .orb(.flicker))
        stage.fx.post(.flare(item: hit.id, use: .lamp))
        try await wait(1400)
    }

    // js: clearing.js#ACTS.sendoff 38738a59
    /// Up and away: she drags the words up past 70 pt (at the press when holds are taps), and they go.
    private func sendoffAct(_ el: Screen, line: String, ready: Line, hintText: String) async throws {
        let paper = add(el.main, .paper(PaperSpec(lines: [line])))
        try await ready.done
        let hl = holdHint(el.main, hintText, delay: 1200)
        _ = try await ask(.swipe(item: paper.id, past: 70)) { e in
            switch e {
            case .down: hl.down()
            case .up: hl.up()
            case .progress, .pick: break
            }
        }
        hl.clear()
        set(paper, .away)
        try await wait(2200)
        remove(paper)
    }

    // js: clearing.js#ACTS.callback ccffd9f7
    /// The scattered lights come home while she holds the centre. The view answers when the hold is done or every
    /// light is home, whichever comes first, with the share home as the progress.
    private func callbackAct(_ el: Screen, ready: Line, hintText: String, k: Double) async throws {
        let hit = add(el.main, .lights(count: 70))
        try await ready.done
        try await wait(50)
        stage.fx.post(.scattered(item: hit.id))
        let hl = holdHint(el.main, hintText, delay: 1200)
        _ = try await ask(.gather(item: hit.id, ms: 4200 * k)) { e in
            switch e {
            case .down: hl.down()
            case .up: hl.up()
            case .progress, .pick: break
            }
        }
        hl.clear()
        // The hold was done first: the rest are still pulled home, for 1500 ms at most.
        if (hit.progress?.value ?? 1) < 1 { try await wait(1500) }
        // The core grows to 2.8 (a style on the orb inside the item: no line).
        quietly(hit, .done)
        stage.fx.post(.flare(item: hit.id, use: .callBack))
        try await wait(1200)
    }
}

// MARK: - What the web changes inside an item

// The oracle writes a line for a class on an item and for a change of its signature, nothing else: a class on an
// element inside an item, a style transition, an element appended inside another item. The views still need those
// changes, so they go on the item without a line. LEAD REQUESTS C-2 and C-3 ask for them on Stage.

extension Flow {
    /// A class the web puts on an element inside the item (the seal in its holder, the ring's own name, the gathered
    /// core): the item's flag, with its time, and no line. Adding it twice changes nothing.
    func quietly(_ i: Item, _ f: Flag) {
        guard i.flags[f] == nil else { return }
        i.flags[f] = stage.clock.now
    }

    /// A style transition the web starts and does not wait for (the sealed paper dimming to .35, the knot fading): a
    /// motion for the views, no line and no wait.
    func quietly(_ i: Item, _ m: Motion, ms: StageMS) {
        i.motion.append(MotionRun(motion: m, at: stage.clock.now, ms: ms))
    }

    /// A change the web makes that no signature shows (a button's `disabled`): the item's content for the views, no
    /// line (LEAD REQUEST C-4 asks Stage.update to log only a changed signature).
    func quietly(_ i: Item, to c: Content) {
        i.content = c
    }

    /// An element the web appends inside another item (reading.js's big lot, in the ring's centre). The oracle sees
    /// only the host's signature, so it is neither numbered nor written; the views draw it all the same (D's
    /// `Bay.onRing` lays a large hexagram over the ring). Nil when the screen is gone.
    func part(_ r: Region, _ c: Content) -> Item? {
        guard let screen = stage.screens.last(where: { $0.id == r.screen }) else { return nil }
        let item = Item(id: stage.nextID(), region: r, at: stage.clock.now, order: 0, content: c)
        screen.items.append(item)
        return item
    }
}
