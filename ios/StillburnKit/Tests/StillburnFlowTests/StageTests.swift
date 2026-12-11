// The Stage's primitives against ui.js (architecture.md 3.8): say timings, the screen cross-fade, tap arming, hold,
// vanish; and the Flow's event line and shielded commit. S0.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

@Test func sentencesMatchTheWeb() {
    #expect(Sentences.split("There's a shadow on it. Which one?") == ["There's a shadow on it.", "Which one?"])
    #expect(Sentences.split("Not that one, then. That one can wait. This one first.").count == 3)
    #expect(Sentences.split("No stop at the end") == ["No stop at the end"])
    #expect(Sentences.split("She said \"go.\" Then nothing.") == ["She said \"go.\"", "Then nothing."])
    #expect(Sentences.split("Wait... what?! Yes.") == ["Wait...", "what?!", "Yes."])
    #expect(Sentences.split("   ") == [])
}

/// ui.js:52 trims with JS trim (WhiteSpace and LineTerminator): U+FEFF goes, U+0085 stays (S0 review SF3).
@Test func sentencesTrimAsJSTrims() {
    let ideographicSpace = String(Unicode.Scalar(0x3000)!)
    #expect(Sentences.split("A.\u{FEFF}") == ["A."])
    #expect(Sentences.split("\u{FEFF}") == [])
    #expect(Sentences.split("A. \u{FEFF}B.") == ["A.", "B."])
    #expect(Sentences.split("A.\u{85}") == ["A.", "\u{85}"])
    #expect(Sentences.split("Hi.\u{85}There.") == ["Hi.", "\u{85}There."])
    #expect(Sentences.split(ideographicSpace + "A.\u{2028}") == ["A."])
}

@Test func sayRevealsSentenceBySentence() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> [StageMS] in
        let s = try await h.stage.screen()
        try await h.stage.wait(100)
        let line = h.stage.say(s.main, "One. Two. Three.")
        #expect(line.item.revealAt == [160, 1160, 2160])
        #expect(line.doneAt == 2960)
        let quick = h.stage.say(s.main, "One. Two.", style: .small, stagger: 500)
        #expect(quick.item.revealAt == [160, 660])
        try await line.done
        return [h.clock.now]
    }
    #expect(try r?.get() == [2960])
    #expect(h.lines.contains("100  + p.voice \"One. Two. Three.\""))
    #expect(h.lines.contains("100  + p.voice.small \"One. Two.\""))
}

@Test func sayBeforeInsertsAboveTheItem() async throws {
    let h = Harness()
    await h.run {
        let s = try await h.stage.screen()
        let row = h.stage.add(s.main, .meta("row", red: false))
        let line = h.stage.say(s.main, "Above.", before: row)
        #expect(s.items.map(\.id) == [line.item.id, row.id])
        #expect(line.item.order == 2)
    }
}

@Test func theOldScreenFadesForFiveHundredSixtyThenGoes() async throws {
    let h = Harness()
    await h.run {
        let first = try await h.stage.screen()
        #expect(first.enteredAt == 0)
        try await h.stage.wait(1000)
        let fading = h.stage.spawn { try await h.stage.screen(.top, .reading) }
        try await h.stage.wait(100)
        #expect(first.leftAt == 1000)
        #expect(h.stage.screens.map(\.id) == [first.id])
        try await h.stage.wait(500)
        let second = try #require(fading.result).get()
        #expect(second.enteredAt == 1560)
        #expect(h.stage.screens.map(\.id) == [second.id])
    }
    #expect(h.lines == ["0  screen centred", "1560  screen top.reading"])
}

@Test func tapArmsAfterRaw350AndClearsItsHint() async throws {
    for pace in [Pace.normal, .fast] {
        let h = Harness(pace: pace)
        h.replies = { p in
            guard case .tap = p.ask else { return nil }
            return (.tap, p.armAt)
        }
        await h.run {
            let s = try await h.stage.screen()
            try await h.stage.tap(s.main, delay: 1600)
        }
        let p = try #require(h.posted.first)
        #expect(p.armAt == pace.stage(raw: 350))
        guard case .tap(let hint, let delay) = p.ask else { Issue.record("not a tap: \(p.ask)"); continue }
        #expect(hint == "Tap to go on" && delay == 1600)
        let armed = String(Int((pace.stage(raw: 350) + 0.5).rounded(.down)))
        #expect(h.lines == ["0  screen centred", "0  hint \"Tap to go on\" @1600", "\(armed)  tap", "\(armed)  remove #1"])
        #expect(h.stage.screens.first?.items.isEmpty == true)
    }
}

/// ui.js hold with holdHint: the press at +600 takes the hint away; the hold ends at the frame where it has been held
/// 1500 ms, which logs the answer; the script clears the hint itself (S0 review SF1).
@Test func holdRemovesItsHintAtThePressAndEndsAtItsFrame() async throws {
    let h = Harness()
    h.events = { p in [(.down, p.at + 600)] }
    h.replies = { p in
        guard case .hold(_, let ms, _) = p.ask else { return nil }
        return (.held([ms]), p.at + 600 + ms)
    }
    let r = await h.run { () async throws -> StageProgress? in
        let s = try await h.stage.screen()
        let orb = h.stage.add(s.main, .orb(.idle))
        let hint = h.stage.holdHint(s.below, "Hold", delay: 1000)
        try await h.stage.hold(orb, ms: 1500, hint: hint)
        hint.clear()
        return orb.progress
    }
    #expect(try r?.get() == StageProgress(value: 1, at: 2100))
    guard case .hold(_, let ms, let accumulate)? = h.posted.first?.ask, ms == 1500, !accumulate else { Issue.record("not a hold"); return }
    #expect(h.lines.suffix(3) == ["0  hint \"Hold\" @1000", "600  remove #2", "2100  hold 1500"])
}

/// An early release brings the hint back 1400 ms later as a new item, and a plain hold starts again from 0; the
/// script's onDown, onUp and onProgress run at the events' times (ui.js hold, opening.js:92-94).
@Test func anEarlyReleaseBringsTheHintBack() async throws {
    let h = Harness()
    h.events = { p in [(.down, p.at + 600), (.progress(0.5), p.at + 900), (.up, p.at + 1000), (.down, p.at + 3000)] }
    h.replies = { p in (.held([400, 1500]), p.at + 4500) }
    var seen: [Double] = []
    var downs: [StageMS] = []
    var ups: [StageMS] = []
    var halfway: StageProgress?
    await h.run {
        let s = try await h.stage.screen()
        let seal = h.stage.add(s.main, .orb(.idle))
        let hint = h.stage.holdHint(s.below, "Hold", delay: 1000)
        try await h.stage.hold(seal, ms: 1500, hint: hint, onDown: { downs.append(h.clock.now) },
                               onUp: { ups.append(h.clock.now) },
                               onProgress: { p in
                                   seen.append(p)
                                   if p == 0.5 { halfway = seal.progress }
                               })
        hint.clear()
    }
    #expect(seen == [0.5, 0, 1])
    #expect(downs == [600, 3000] && ups == [1000])
    #expect(halfway == StageProgress(value: 0.5, at: 900))
    #expect(h.lines.suffix(5) == ["0  hint \"Hold\" @1000", "600  remove #2", "1000  hint \"Hold\" @2400", "3000  remove #3",
                                  "4500  hold 400 1500"])
}

/// ask(_:onEvent:) hands the script each event before the answer (each object lifted, each press that calls the lights
/// back); events for
/// a prompt that is gone are ignored, and `.progress` is put on the prompt's item without a transcript line.
@Test func askHandsTheScriptItsEvents() async throws {
    let h = Harness()
    h.events = { p in [(.pick(2), p.at + 700), (.progress(0.3), p.at + 800), (.pick(0), p.at + 900)] }
    h.replies = { p in (.done, p.at + 1200) }
    var picks: [Int] = []
    var progress: [StageProgress?] = []
    await h.run {
        let s = try await h.stage.screen()
        let plate = h.stage.add(s.main, .orb(.idle))
        _ = try await h.stage.ask(.gather(item: plate.id, ms: 4200)) { e in
            if case .pick(let i) = e { picks.append(i) }
            if case .progress = e { progress.append(plate.progress) }
        }
        h.stage.press(PromptID(raw: 999), .pick(1))
    }
    #expect(picks == [2, 0])
    #expect(progress == [StageProgress(value: 0.3, at: 800)])
    #expect(h.lines.last == "1200  gather")
}

/// Stage.update: one line when the content changes, none when it is the same (S0 review B6).
@Test func updatesAreLoggedOnlyWhenTheContentChanges() async throws {
    let h = Harness()
    await h.run {
        let s = try await h.stage.screen()
        let line = h.stage.add(s.main, .meta("Not yet", red: false))
        h.stage.update(line, to: .meta("Saved", red: false))
        h.stage.update(line, to: .meta("Saved", red: false))
        h.stage.update(line, to: .nights(lit: 3))
    }
    #expect(h.lines.suffix(2) == ["0  update #1 div.meta \"Saved\"", "0  update #1 div.nights lit=3"])
}

/// The error screen is the only .err screen; FlowHost reads showsError on .active (S0 review C8).
@Test func theErrorScreenIsKnown() async throws {
    let h = Harness()
    await h.run {
        _ = try await h.stage.screen()
        #expect(!h.stage.showsError)
        _ = try await h.stage.screen(.err)
        #expect(h.stage.showsError)
        _ = try await h.stage.screen()
        #expect(!h.stage.showsError)
    }
}

/// cancelAll ends every prompt, wait and tracked task, and leaves no effect to draw (S0 review B3).
@Test func cancelAllLeavesNothingRunning() async throws {
    let h = Harness()
    var ended = 0
    _ = h.stage.spawn {
        do { try await h.stage.wait(10_000) } catch { ended += 1 }
    }
    let asking = h.stage.spawn { () async throws -> Reply in
        let s = try await h.stage.screen()
        let orb = h.stage.add(s.main, .orb(.idle))
        h.stage.fx.post(.embers(item: orb.id, count: 12))
        return try await h.stage.ask(.breath(orb: orb.id)) { _ in }
    }
    await h.settle(until: { !h.stage.prompts.isEmpty })
    #expect(h.stage.fx.posted.count == 1)
    h.stage.cancelAll()
    await h.settle(until: { asking.result != nil && ended == 1 })
    #expect(h.stage.prompts.isEmpty)
    #expect(h.stage.fx.posted.isEmpty)
    #expect(h.clock.ledger.live == 0 && h.clock.ledger.blocked == 0)
    if case .failure(let e)? = asking.result { #expect(e is CancellationError) } else { Issue.record("not cancelled") }
}

/// The effects carry map-look 4.5's parameters by name, say so in the transcript without her words, and leave the
/// queue when they are over; a dissolve's words are handed over once (S0 review B7, E3, E10).
@Test func effectsAreNamedTimedAndForgotten() async throws {
    let h = Harness()
    await h.run {
        let s = try await h.stage.screen()
        let words = h.stage.add(s.main, .giftWords(lines: ["for you"], vow: false))
        let lamp = h.stage.add(s.main, .orb(.idle))
        h.stage.fx.post(.flare(item: lamp.id, use: .stampSeal))
        h.stage.fx.post(.flare(item: lamp.id, use: .star, star: 4, at: Point2(x: 0.5, y: 0.34)))
        h.stage.fx.post(.dissolve(item: words.id, words: ["for", "you"], to: lamp.id, style: .gift))
        h.stage.fx.post(.spin(item: lamp.id, fromDeg: 0, toDeg: 1013.3333333333334, ms: 4221.333333333334))
        h.stage.fx.post(.dust(true))
        h.stage.fx.post(.dust(false))
        #expect(h.stage.fx.posted.count == 5)
        let first = h.stage.fx.take(since: 0)
        #expect(first.count == 5)
        if case .dissolve(_, let w, _, _, _)? = first.first(where: { if case .dissolve = $0.fx { return true } else { return false } })?.fx {
            #expect(w == ["for", "you"])
        }
        if case .dissolve(_, let w, _, _, _)? = h.stage.fx.posted.first(where: { if case .dissolve = $0.fx { return true } else { return false } })?.fx {
            #expect(w == ["", ""])
        }
        try await h.stage.wait(6000)
        let seen = first.map(\.serial).max() ?? 0
        #expect(h.stage.fx.take(since: seen).isEmpty)
        #expect(h.stage.fx.posted.map(\.fx) == [.dust(false)])
    }
    #expect(FlareUse.stampSeal.r == 70 && FlareUse.stampSeal.ms == 900 && FlareUse.gift.color == "#F6C9A8")
    #expect(DissolveStyle.gift.ms == 1900 && DissolveStyle.gift.stagger == 220 && DissolveStyle.vow.color == "#F6D79A")
    #expect(FXRequest.dissolve(item: 1, words: ["a", "b", "c"], style: .vow).lifetime == 2400)
    #expect(h.lines.suffix(6) == ["0  fx flare #2 stampSeal", "0  fx flare #2 star star=4 at=0.5,0.34",
                                  "0  fx dissolve #1 gift words=2 to=#2", "0  fx spin #2 0 1013.3333333333334 4221.333333333334",
                                  "0  fx dust true", "0  fx dust false"])
}

/// fx.js spin: the turns, where it stops (tonight's mansion at the top) and how long it takes (S0 review E6).
@Test func theRingSpinsAsTheWebSpins() {
    func plan(_ rot: Double, _ i: Int, _ v: Double, _ reduced: Bool) -> [Double] {
        let p = RingSpin.plan(fromDeg: rot, target: i, velocity: v, reduced: reduced)
        return [p.endDeg, p.ms]
    }
    #expect(plan(0, 5, 0.8, false) == [1013.3333333333334, 4221.333333333334])
    #expect(plan(-37.5, 0, -1.4, false) == [-1080, 4268])
    #expect(plan(123.4, 26, 3.0, false) == [1813.3333333333333, 5303.893333333333])
    #expect(plan(10, 3, 0.02, true) == [680, 600])
    #expect(plan(-200, 13, 0, false) == [186.66666666666663, 3218.6666666666665])
}

/// ECMA-262 Number::toString, as a template string writes numbers into the transcript (S0 review B8).
@Test func numbersAreWrittenAsJSWritesThem() {
    let cases: [(Double, String)] = [
        (850, "850"), (0.5, "0.5"), (0.000001, "0.000001"), (1e-7, "1e-7"), (123456789012345683968, "123456789012345680000"),
        (1e21, "1e+21"), (1.5e300, "1.5e+300"), (2.0 / 3, "0.6666666666666666"), (-0.0, "0"), (0.1 + 0.2, "0.30000000000000004"),
        (123e-20, "1.23e-18"), (4.35, "4.35"), (100, "100"), (1e20, "100000000000000000000"), (5e-324, "5e-324"),
        (1.7976931348623157e308, "1.7976931348623157e+308"), (0.00001234, "0.00001234"), (12345.678, "12345.678"),
        (-2.5, "-2.5"), (.infinity, "Infinity"), (.nan, "NaN"),
    ]
    for (x, js) in cases { #expect(JSNumber.format(x) == js, "\(x)") }
}

@Test func vanishFadesTogetherThenRemoves() async throws {
    let h = Harness()
    await h.run {
        let s = try await h.stage.screen()
        let a = h.stage.add(s.main, .meta("a", red: false))
        let b = h.stage.add(s.main, .note("b", plain: true))
        try await h.stage.vanish(a, nil, b, ms: 400)
        #expect(a.fade == Fade(at: 0, ms: 400))
        #expect(s.items.isEmpty)
        try await h.stage.vanish(nil, nil, ms: 400)
        #expect(h.clock.now == 400)
    }
    #expect(h.lines.suffix(2) == ["0  vanish #1 400", "0  vanish #2 400"])
}

@Test func flagsAreLoggedOnceAndOnlyOnStage() async throws {
    let h = Harness()
    await h.run {
        let s = try await h.stage.screen()
        let a = h.stage.add(s.main, .meta("a", red: false))
        h.stage.set(a, .on)
        h.stage.set(a, .on)
        h.stage.unset(a, .on)
        h.stage.remove(a)
        h.stage.set(a, .lit)
    }
    #expect(h.lines.suffix(3) == ["0  on #1", "0  unset on #1", "0  remove #1"])
}

@Test func chooseResolvesWithTheValueAndRecordsThePick() async throws {
    let h = Harness()
    h.replies = { p in (.index(2), p.at + 1200) }
    let r = await h.run { () async throws -> Door in
        let s = try await h.stage.screen()
        let row = h.stage.add(s.main, .doors(Door.allCases.map { DoorButton(door: $0, label: $0.rawValue, lit: false) }))
        let door = try await h.stage.choose(Door.allCases.enumerated().map { (row.button($0.offset), $0.element) })
        #expect(row.picked == 2)
        return door
    }
    #expect(try r?.get() == .family)
    #expect(h.posted.first?.values == ["work", "love", "family", "myself"])
    #expect(h.lines.last == "1200  choose -> family")
}

@Test func eventsAreLoggedWithSortedProps() async throws {
    let h = Harness()
    let api = NullAPI()
    let flow = h.flow(api: api)
    await h.run {
        flow.event(.shadow(.love, .left))
        flow.event(.door(.work, hit: true))
        try await h.stage.wait(10)
    }
    #expect(h.lines == ["0  event shadow door=love shadow=left", "0  event door door=work hit=true"])
    #expect(api.events == [.shadow(.love, .left), .door(.work, hit: true)])
}

@Test func commitOutlivesItsCancelledCaller() async throws {
    let h = Harness()
    let flow = h.flow()
    var done = false
    let caller = h.stage.spawn { () async throws -> Int in
        let n = try await flow.commit("lamp") { () async throws -> Int in
            try await h.stage.wait(1000)
            done = true
            return 7
        }
        try await h.stage.wait(1)
        return n
    }
    h.clock.schedule(at: 500) { caller.cancel() }
    await h.settle(until: { caller.result != nil })
    #expect(done)
    #expect(h.clock.now == 1000)
    guard case .failure(let e)? = caller.result else { Issue.record("the caller finished"); return }
    #expect(e is CancellationError)
}

@Test func parkWaitsUntilCancelled() async throws {
    let h = Harness()
    let main = h.stage.spawn { () async throws -> Void in try await h.stage.park() }
    await h.settle()
    #expect(h.stage.prompts.count == 1)
    #expect(h.lines == ["0  park"])
    main.cancel()
    await h.settle(until: { main.result != nil })
    #expect(h.stage.prompts.isEmpty)
    #expect(h.clock.ledger.live == 0 && h.clock.ledger.blocked == 0)
}

@Test func transcriptRendersAsTheGrammarSays() {
    let t = Transcript()
    t.append(0, "screen centred")
    t.append(2059.5, "choose -> Love")
    t.append(12, "api POST /api/lamp {\"appAccountToken\":\"0F8FAD5B-D9CB-469F-A165-70867728950E\",\"id\":\"7C9E6679-7425-40DE-944B-E07FC1F90AE7\"} -> 201")
    t.append(13, "lamp 7c9e6679-7425-40de-944b-e07fc1f90ae7")
    #expect(t.render() == """
              0  screen centred
           2060  choose -> Love
             12  api POST /api/lamp {"appAccountToken":"<acct>","id":"<id:1>"} -> 201
             13  lamp <id:1>

        """)
    #expect(Transcript.masked("     0  + p.voice \"Hi.\"\n") == "     0  + p.voice \"\u{2026}\"\n")
}

// THE REVIEW OF 2026-12-10 (the C and D merges): the sheet starts to leave on the tap, the no-person line ends at her
// first answer after its raise, and a button's sheet tag stays out of its signature.

@Test func aSheetStartsToLeaveOnTheTapAndIsWrittenClosedWhenItGoes() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> [StageMS?] in
        _ = try await h.stage.screen()
        let sheet = h.stage.openSheet(.keeping)
        try await h.stage.wait(500)
        h.stage.leaveSheet()
        let left = sheet.leftAt
        try await h.stage.wait(100)
        h.stage.leaveSheet()
        let again = sheet.leftAt
        try await h.stage.wait(300)
        h.stage.closeSheet()
        return [left, again, sheet.leftAt]
    }
    let stamps = try #require(r).get()
    let left = try #require(stamps[0])
    #expect(stamps[1] == left, "leaving twice changes nothing")
    #expect(stamps[2] == left, "closeSheet keeps the leave's stamp, so the fade runs on from the tap")
    let sheetLines = h.lines.filter { $0.contains("sheet") }
    #expect(sheetLines.count == 2, "the leave writes no line: \(sheetLines)")
    #expect(sheetLines.last == "\(Int(left + 400))  sheet close")
}

@Test func theNoPersonLineEndsAtTheFirstAnswerToAPromptOpenedAfterItsRaise() async throws {
    let h = Harness()
    h.replies = { p in (.index(0), p.at + 300) }
    let r = await h.run { () async throws -> [Bool] in
        let s = try await h.stage.screen()
        let a = h.stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "a")])))
        // Raised while a prompt is already open: answering that prompt leaves it up.
        let raiseAt = h.clock.now + 100
        h.clock.schedule(at: raiseAt) { h.stage.raiseDisclosure() }
        _ = try await h.stage.choose([(a.button(0), 0)])
        let upAfterTheOlder = h.stage.disclosureAt == raiseAt && h.stage.disclosureEnd == nil
        // The first answer to a prompt opened after the raise ends it.
        let b = h.stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "b")])))
        let opened = h.clock.now
        _ = try await h.stage.choose([(b.button(0), 0)])
        let ended = h.stage.disclosureEnd.map { $0 >= opened } ?? false
        // A new raise starts it again.
        h.stage.raiseDisclosure()
        let upAgain = h.stage.disclosureEnd == nil && h.stage.disclosureAt == h.clock.now
        return [upAfterTheOlder, ended, upAgain]
    }
    #expect(try #require(r).get() == [true, true, true])
    h.stage.clear()
    #expect(h.stage.disclosureAt == nil && h.stage.disclosureEnd == nil)
    #expect(!h.lines.contains { $0.contains("disclos") }, "view-only: nothing is logged")
}

@Test func aButtonsSheetTagStaysOutOfItsSignature() {
    let plain = Content.buttons(ButtonGroup(buttons: [ButtonSpec(label: "Your mark for today", quiet: true)]))
    let tagged = Content.buttons(ButtonGroup(buttons: [ButtonSpec(label: "Your mark for today", quiet: true, opens: .mark)]))
    #expect(plain.signature == tagged.signature)
    #expect(plain != tagged, "the views still see the tag")
}
