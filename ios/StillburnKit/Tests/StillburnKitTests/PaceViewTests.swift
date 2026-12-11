// How the stage paces what it draws (D; architecture.md 2.2, map-look 4.2). S0 wrote the first case (S0 review SF2):
// a screen fades in and out over 550 stage ms on the CSS `ease` curve, as app.css's transition does. D adds the rest:
// every fade is written in stage ms, so the pace (Reduce Motion halves waits and fades, Q32) scales them all; the
// hint breathes; Reduce Motion reaches the live clock.

import Testing
import StillburnWire
import StillburnFlow
import StillburnTestSupport
@testable import StillburnKit

@Test func screensFadeOverTheWebsTimeOnItsCurve() {
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 1000) == 0)
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 1550) == 1)
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 9000) == 1)
    #expect(ScreenFade.opacity(enteredAt: 0, leftAt: 2000, t: 2000) == 1)
    #expect(ScreenFade.opacity(enteredAt: 0, leftAt: 2000, t: 2550) == 0)
    // cubic-bezier(.25, .1, .25, 1) at a half and a quarter of the way.
    #expect(abs(ScreenFade.opacity(enteredAt: 0, leftAt: nil, t: 275) - 0.80240338758) < 1e-9)
    #expect(abs(Ease.css(0.25) - 0.40851059136) < 1e-9)
}

@Suite struct PaceChecks {
    @Test func fadesScaleWithThePace() {
        // The live clock turns real ms into stage ms by the pace (Pace.stage(raw:)): the same real moment lies twice as
        // far into every fade when Reduce Motion halves them, and further still at the debug fast pace.
        let screen = { (p: Pace, real: Double) in ScreenFade.opacity(enteredAt: 0, leftAt: nil, t: p.stage(raw: real)) }
        #expect(abs(screen(.normal, 275) - 0.80240338758) < 1e-9)
        #expect(screen(.reduced, 275) == 1)
        #expect(screen(.reduced, 137.5) == screen(.normal, 275))
        #expect(screen(.fast, 66) == 1)
        // An item that fades in (`.fade` -> `.on`, 1.1 s), and one that fades out (vanish, 600 ms), by the same rule.
        let on = { (p: Pace, real: Double) in Transition.rise(from: 0, t: p.stage(raw: real), ms: Tempo.fadeOn) }
        #expect(on(.normal, 550) < 1 && on(.reduced, 550) == 1)
        #expect(on(.reduced, 275) == on(.normal, 550))
    }

    @Test func anItemFadesOnItsOwnClock() async {
        // ItemLook reads only stage time: the guardian's name fades in over 1.1 s of stage time, whatever the wall clock did.
        let clock = VirtualClock(pace: .reduced)
        let stage = Stage(clock: clock, record: false)
        var shown: Item?
        let task = stage.spawn {
            let s = try await stage.screen(.top)
            let it = stage.add(Region(screen: s.id, slot: .main), .guardianName(name: "Akasagarbha", deva: ""))
            stage.set(it, .on)
            shown = it
        }
        for _ in 0..<10_000 where task.result == nil {
            if clock.ledger.quiet, !clock.advance() { break }
            await Task.yield()
        }
        guard let it = shown, let on = it.flags[.on] else { Issue.record("no name"); return }
        let look = { (t: StageMS) in ItemLook.of(it, place: Place(kind: .top), t: t).opacity }
        #expect(look(on) == 0)
        #expect(abs(look(on + 550) - Ease.css(0.5)) < 1e-9)
        #expect(look(on + Tempo.fadeOn) == 1)
    }

    @Test func anItemTheWebMadeWithFadeWaitsForOn() async {
        // D lead request 1: a button, a note or a meta fades only where the web made it with `.fade` (04-take's "Take
        // it"); the script says so with `fades:`, as the content alone cannot.
        let clock = VirtualClock()
        let stage = Stage(clock: clock, record: false)
        var plain: Item?, faded: Item?
        let task = stage.spawn {
            let s = try await stage.screen(.centred)
            plain = stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Not yet")])))
            let it = stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Take it")])), fades: true)
            faded = it
            try await stage.wait(400)
            stage.set(it, .on)
        }
        for _ in 0..<10_000 where task.result == nil {
            if clock.ledger.quiet, !clock.advance() { break }
            await Task.yield()
        }
        guard let plain, let faded, let on = faded.flags[.on] else { Issue.record("no buttons"); return }
        let look = { (it: Item, t: StageMS) in ItemLook.of(it, place: Place(), t: t).opacity }
        #expect(!ItemLook.fades(faded.content))
        #expect(look(plain, 0) == 1)
        #expect(look(faded, on - 1) == 0)
        #expect(abs(look(faded, on + 550) - Ease.css(0.5)) < 1e-9)
        #expect(look(faded, on + Tempo.fadeOn) == 1)
        // What the web always makes with `.fade`: the gift box (`div.giftbox.fade`) and the vow night's words, not the
        // gift's own.
        #expect(ItemLook.fades(.giftBox(FieldSpec(label: "", placeholder: "", maxLength: 90, multiline: false), note: "",
                                        buttons: ButtonGroup(buttons: []))))
        #expect(ItemLook.fades(.giftWords(lines: ["gone quiet."], vow: true)))
        #expect(!ItemLook.fades(.giftWords(lines: ["a long day"], vow: false)))
    }

    @Test func theHintBreathesFromTheMomentItIsOn() {
        // `.hint.on`: breathe 3.4 s between full and .35; with motion off, a plain rise over 1 s.
        #expect(HintView.opacity(showAt: 1000, t: 999, still: false) == 0)
        #expect(HintView.opacity(showAt: 1000, t: 1000, still: false) == 1)
        #expect(abs(HintView.opacity(showAt: 1000, t: 1000 + 1700, still: false) - 0.35) < 1e-9)
        #expect(HintView.opacity(showAt: 1000, t: 1000 + 3400, still: false) == 1)
        #expect(HintView.opacity(showAt: 1000, t: 1500, still: true) == Transition.rise(from: 1000, t: 1500, ms: 1000))
        #expect(HintView.opacity(showAt: 1000, t: 2000, still: true) == 1)
    }

    @Test func reduceMotionReachesTheLiveClock() {
        // AppModel.reduceMotion: the live pace follows the system setting, and leaves a debug pace alone.
        func model(_ pace: Pace) -> AppModel {
            let api = NullAPI()
            let day = SystemDayClock()
            let services = Services(api: api, tokens: MemoryTokenStore(), phone: MemoryPhoneStore(),
                                    outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day), day: day, purchases: NoPurchases(),
                                    haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                                    languages: ["en-US"], session: .invite)
            return AppModel(host: FlowHost(services: services, clock: LiveClock(pace: pace), flags: FlowFlags()))
        }
        let factor = { (m: AppModel) in (m.host.stage.clock as? LiveClock)?.pace.factor }
        let m = model(.normal)
        m.reduceMotion(true)
        #expect(factor(m) == Pace.reduced.factor)
        m.reduceMotion(false)
        #expect(factor(m) == Pace.normal.factor)
        let fast = model(.fast)
        fast.reduceMotion(true)
        #expect(factor(fast) == Pace.fast.factor)
    }
}
