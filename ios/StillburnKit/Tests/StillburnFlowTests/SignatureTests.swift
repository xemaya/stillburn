// The contents the lead changed on B's and D's requests (Content.swift), written as the web oracle writes them.
// The expected lines are F02's golden lines from B's gate (Walks/golden/F02.txt on B's branch), with shorter copy
// where only the shape matters. Lead-owned.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport

@Test func theReadingsLotLineIsTheWebsComposite() {
    let lot = Content.readingPart(.lot(number: 54, name: "Thunder Over the Lake", gradeName: "Your Hand on It",
                                       clause: "Slow, but it is in your hands.", lines: [1, 1, 0, 1, 0, 0], moving: 6))
    #expect(lot.signature == #"div.lotline [svg.hexagram [1 1 0 1 0 0] moving=6 | div [div.meta "Lot 54 · Thunder Over the Lake" | div.meta.red "Your Hand on It" | div.note "Slow, but it is in your hands."]]"#)
    #expect(lot.strings == ["Lot 54 · Thunder Over the Lake", "Your Hand on It", "Slow, but it is in your hands."])
    #expect(Content.readingPart(.loosen("It gives on the fifth night.")).signature == #"p.gives "It gives on the fifth night.""#)
    #expect(Content.spacer(20).signature == "div")
}

@Test func thePaperIsItsOneLineAsText() {
    // F02's golden, line 255: the send-off's paper (clearing.js builds `h('div.paperline', {}, line)`).
    let line = "The one above you takes your work into rooms you are not in, and you have gone quiet."
    let paper = Content.paper(PaperSpec(lines: [line]))
    #expect(paper.signature == "div.paperline \"" + line + "\"")
    #expect(paper.strings == [line])
}

@Test func theSkysRingAndCaptionsAreWrittenAsTheOracleWritesThem() {
    #expect(Content.ring(RingSpec(natal: 15, tonight: nil, labels: [])).signature == "svg.ring natal=15")
    #expect(Content.ring(RingSpec(natal: 15, tonight: 19, labels: [])).signature == "svg.ring natal=15 tonight=19")
    let star = Content.caption("Your star", "Antares, the red star of Scorpius", note: true)
    #expect(star.signature == #"div.fade [div.meta "Your star" | div.note "Antares, the red star of Scorpius"]"#)
    #expect(star.strings == ["Your star", "Antares, the red star of Scorpius"])
    let cast = Content.caption("Lot 54 · Thunder Over the Lake", "Cast from the night, your star, and your words", note: false)
    #expect(cast.signature == #"div.fade [div.meta "Lot 54 · Thunder Over the Lake" | div.meta "Cast from the night, your star, and your words"]"#)
}

@Test func theOrbAndTheTwoSealsKeepTheirClasses() {
    #expect(Content.orb(.held).signature == "div.orb")
    #expect(Content.orb(.idle).signature == "div.orb.idle")
    // The bija is a stand-in: only the classes matter here.
    #expect(Content.seal(SealSpec(bija: "b")).signature == #"div.seal "b""#)
    #expect(Content.seal(SealSpec(bija: "b", small: true)).signature == #"div.seal.small "b""#)
    #expect(Content.seal(SealSpec(bija: "b", small: true, vow: true)).signature == #"div.vow-seal.small "b""#)
}

@Test func theRestOfTheNoticeIsOneItem() {
    let rest = Content.noticeRest(ticks: ["I agree.", "I understand."], links: ["Privacy notice", "Health data", "Terms"],
                                  buttons: ["Agree", "Keep my words here"], foot: "You can change this.")
    #expect(rest.signature == #"div.fade.notice-rest [button.tick [span.box | span "I agree."] | button.tick [span.box | span "I understand."] | div.links [Privacy notice | Health data | Terms] | div.row [Agree | Keep my words here] | p.notice-foot "You can change this."]"#)
    #expect(rest.strings == ["I agree.", "I understand.", "Privacy notice", "Health data", "Terms", "Agree",
                             "Keep my words here", "You can change this."])
}

@Test func aSheetHeadingIsAnH2AndAFieldKnowsItsKind() {
    #expect(Content.heading("What it keeps").signature == #"h2 "What it keeps""#)
    #expect(Content.heading("What it keeps").strings == ["What it keeps"])
    #expect(FieldSpec(label: "", placeholder: "", maxLength: 12, multiline: false).kind == .gift)
    #expect(FieldSpec(label: "", placeholder: "", maxLength: 600, multiline: true, kind: .tell).kind == .tell)
}

@Test func anItemMadeWithFadeSaysSoAndTheTranscriptDoesNot() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> (Bool, Bool) in
        let s = try await h.stage.screen()
        let plain = h.stage.add(s.main, .meta("Plain", red: false))
        let faded = h.stage.add(s.below, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Take it")])), fades: true)
        return (plain.fades, faded.fades)
    }
    let (plain, faded) = try #require(try r?.get())
    #expect(!plain)
    #expect(faded)
    #expect(h.lines.contains { $0.hasSuffix(#"+ button.btn "Take it""#) })
}

// The signature audit of 2026-12-10: each line below is what the oracle's shim writes for the element as the real web
// code builds it (the auditors ran keeping.js, help.js, lamp.js, clearing.js, mark.js and reading.js on the shim).

@Test func aPlainH1IsTheSheetsAndTheCrisisPagesTitle() {
    // keeping.js:62, :101, :123 and help.js:17 build h('h1', {}, ...): the shim's generic `h1 "..."`.
    #expect(Content.title("What is kept").signature == #"h1 "What is kept""#)
}

@Test func theHelpBoxIsOneItemAndTheCrisisPageIsItsParts() {
    let call = HelpLine(what: "Call 911", service: CRISIS.emergencyName, href: "tel:911")
    let box = HelpBox(title: CRISIS.title, body: KEEPING.helpBody, lines: Where.lines(for: .US), danger: CRISIS.danger,
                      call: call, more: CRISIS.everywhere)
    let rows = #"a ["Call or text 988" | span "988 Lifeline"] | a ["Text HOME to 741741" | span "Crisis Text Line"]"#
    #expect(Content.helpLines(box).signature == "div.help.helpbox [h1 \"" + CRISIS.title + "\" | p \"" + KEEPING.helpBody
        + "\" | " + rows + " | p \"" + CRISIS.danger + "\" | a [\"Call 911\" | span \"" + CRISIS.emergencyName + "\"] | a.more \""
        + CRISIS.everywhere + "\"]")
    #expect(Content.helpLines(box).strings.contains(CRISIS.everywhere))
    // A country without its own number: the danger line says so, and there is no call row.
    let other = HelpBox(title: CRISIS.title, body: CRISIS.body, lines: Where.lines(for: .other), danger: CRISIS.dangerElsewhere,
                        call: nil, more: CRISIS.everywhere)
    #expect(Content.helpLines(other).signature.hasSuffix(" | p \"" + CRISIS.dangerElsewhere + "\" | a.more \"" + CRISIS.everywhere + "\"]"))
    // help.js crisis() appends the same elements to the page, one item each.
    #expect(Content.helpLine(Where.lines(for: .US)[0]).signature == #"a ["Call or text 988" | span "988 Lifeline"]"#)
    #expect(Content.helpMore("Lines in other countries").signature == #"a.more "Lines in other countries""#)
    #expect(box.parts.count == 7 && other.parts.count == 5)
    #expect(HelpBox.at(.US, body: KEEPING.helpBody) == box && HelpBox.at(.other) == other)
    // The shim on keeping.js's help view for IE (two numbers) and for a country without one.
    #expect(Content.helpLines(.at(.IE, body: KEEPING.helpBody)).signature == #"div.help.helpbox [h1 "You don't have to carry this alone tonight." | p "If tonight is heavier than a lamp can hold, reach someone now. They are there all night." | a ["Call 116 123" | span "Samaritans"] | a ["Text TALK to 50808" | span "Text About It"] | p "If you are in danger right now:" | a ["Call 112 or 999" | span "Emergency"] | a.more "Lines in other countries"]"#)
    #expect(Content.helpLines(.at(.other, body: KEEPING.helpBody)).signature == #"div.help.helpbox [h1 "You don't have to carry this alone tonight." | p "If tonight is heavier than a lamp can hold, reach someone now. They are there all night." | a ["Find a line where you are" | span "Find A Helpline"] | p "If you are in danger right now, call your local emergency number." | a.more "Lines in other countries"]"#)
    #expect(HelpBox.at(.IE).call?.href == "tel:112")
    // The shim on help.js crisis() for the US: the same elements, one item each.
    #expect(HelpBox.at(.US).parts.map(\.signature) == [
        #"h1 "You don't have to carry this alone tonight.""#,
        #"p "What you wrote sounds heavier than a lamp can hold. Please reach someone now. They are there all night.""#,
        #"a ["Call or text 988" | span "988 Lifeline"]"#, #"a ["Text HOME to 741741" | span "Crisis Text Line"]"#,
        #"p "If you are in danger right now:""#, #"a ["Call 911" | span "Emergency"]"#, #"a.more "Lines in other countries""#])
}

@Test func theGiftBoxIsOneItemWithItsNoteAndButtons() {
    // lamp.js:302-309: div.giftbox.fade [input | div.note | div.row [Give it | Not tonight]].
    let box = Content.giftBox(FieldSpec(label: "", placeholder: GIFT.placeholder, maxLength: 90, multiline: false, kind: .gift),
                              note: GIFT.note,
                              buttons: ButtonGroup(buttons: [ButtonSpec(label: GIFT.give, disabled: true), ButtonSpec(label: GIFT.skip, quiet: true)]))
    #expect(box.signature == #"div.giftbox.fade [input max=90 | div.note "It burns here. It never leaves this phone." | div.row [Give it | Not tonight]]"#)
    #expect(box.buttonLabel(0) == "Give it" && box.buttonLabel(1) == "Not tonight")
}

@Test func theMatterIsItsSentencesJoinedAndTheChartLineIsAMeta() {
    // shim.mjs writes any p.matter as sentences(text).join(' ').
    #expect(Content.matter("He left at 9 a.m. on the 3.5 mile walk...and never came back").signature
        == #"p.matter "He left at 9 a. m. on the 3. 5 mile walk... and never came back""#)
    // F02's golden, line 178, unchanged by it.
    let line = "The one above you takes your work into rooms you are not in, and you have gone quiet."
    #expect(Content.matter(line).signature == "p.matter \"" + line + "\"")
    #expect(Content.matter("I said it twice. It did not land (not once.) Then I stopped").signature
        == #"p.matter "I said it twice. It did not land (not once. ) Then I stopped""#)
    // F02's golden, line 236: reading.js:184 builds the chart line as a div.meta.
    #expect(Content.readingPart(.byChart("Your star The Heart · Tonight The Maiden · Edge night")).signature
        == #"div.meta "Your star The Heart · Tonight The Maiden · Edge night""#)
}

@Test func theVowSealSitsInsideTheOrbAndTheActsSealInItsHolder() {
    // lamp.js:195-198: the vow seal is appended into the orb-hit; the orb reads flicker, then gold.
    let vow = SealSpec(bija: "b", small: true, vow: true)
    #expect(Content.orb(.flicker, vowSeal: vow).signature == #"div.orb.flicker [div.vow-seal.small "b"]"#)
    #expect(Content.orb(.gold, vowSeal: vow).signature == #"div.orb.gold [div.vow-seal.small "b"]"#)
    #expect(Content.orb(.gold, vowSeal: vow).strings == ["b"] && Content.orb(.gold, vowSeal: vow).allowsDevanagari)
    #expect(Content.orb(.gold).strings.isEmpty && !Content.orb(.gold).allowsDevanagari)
    // clearing.js:67-69: the seal act's seal in a bare holder div.
    #expect(Content.seal(SealSpec(bija: "b", held: true)).signature == #"div [div.seal "b"]"#)
    // Stamped is the view's: not in the signature.
    #expect(Content.seal(SealSpec(bija: "b", small: true, stamped: true)).signature == #"div.seal.small "b""#)
}

@Test func theBacksCanvasesGiftWordsAndCallBack() {
    // clearing.js:157-159: the call-back is div.gather > div.orb.
    #expect(Content.lights(count: 70).signature == "div.gather [div.orb]")
    // mark.js:205 and :314: a canvas has no text.
    let glyph = MarkGlyph(bija: "b", lines: [1, 1, 0, 1, 0, 0], moving: 6, natal: 15, label: "For Friday", day: nil, stamp: "S")
    #expect(Content.mark(glyph, traced: false).signature == "canvas.mark")
    #expect(Content.mark(glyph, traced: true).signature == "canvas.mark.lit")
    #expect(Content.mark(glyph, traced: false).strings == ["b", Rules.mansionName(15).uppercased()])
    // lamp.js:323-326 and :182-188: the words wrapped into lines.
    #expect(Content.giftWords(lines: ["SENTINEL-GIFT a long day", "at the office with no", "end"], vow: false).signature
        == #"div.giftwords [div.giftline "SENTINEL-GIFT a long day" | div.giftline "at the office with no" | div.giftline "end"]"#)
    #expect(Content.giftWords(lines: ["The one above you takes", "gone quiet."], vow: true).signature
        == #"div.giftwords.fade [div.giftline.dim "The one above you takes" | div.giftline.dim "gone quiet."]"#)
    // An empty paper line: the bare element.
    #expect(Content.paper(PaperSpec(lines: [""])).signature == "div.paperline")
}

@Test func thePlansStringsAreWhatShows() {
    let plan = Content.plan([PlanRow(icon: "lot", text: "A."), PlanRow(icon: "seal:b", text: "M."), PlanRow(icon: "lamp", text: "L.")])
    #expect(plan.signature == "div.plan [A. | M. | L.]")
    // asking.js planAhead puts the plan up empty and appends a row at a time: `+ div.plan []`, then an update per row.
    #expect(Content.plan([]).signature == "div.plan []")
    #expect(plan.strings == ["A.", "b", "M.", "L."])
    #expect(plan.allowsDevanagari)
    #expect(!Content.plan([PlanRow(icon: "lot", text: "A.")]).allowsDevanagari)
}

@Test func anUpdateThatKeepsTheSignatureWritesNothing() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> Bool in
        let s = try await h.stage.screen()
        // keeping.js:110-111: both buttons off while the erase is asked for; the oracle writes nothing.
        let erase = h.stage.add(s.below, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Yes, erase it all", left: true, danger: true)])))
        h.stage.update(erase, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Yes, erase it all", disabled: true, left: true, danger: true)])))
        // A seal stamped writes nothing; a new bija does.
        let seal = h.stage.add(s.main, .seal(SealSpec(bija: "b", small: true)))
        h.stage.update(seal, to: .seal(SealSpec(bija: "b", small: true, stamped: true)))
        h.stage.update(seal, to: .seal(SealSpec(bija: "c", small: true, stamped: true)))
        return true
    }
    #expect(try #require(r).get())
    let updates = h.lines.filter { $0.contains(" update #") }
    #expect(updates.count == 1)
    #expect(updates.first?.hasSuffix(#"div.seal.small "c""#) == true)
}

// LEAD REQUESTS C-2, C-3, C-10 (2026-12-10): what the oracle never writes. A class on an element inside an item, a
// style transition and an element appended inside another item change the views, and write no line.

@Test func anInnerClassAStyleAndAPartWriteNothing() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> Bool in
        let s = try await h.stage.screen()
        let orb = h.stage.add(s.main, .orb(.flicker))
        h.stage.set(orb, .away, logged: false)
        h.stage.set(orb, .on)
        h.stage.style(orb, .fadeTo(0.35), ms: 400)
        let lot = h.stage.addPart(s.main, .hexagram(HexagramSpec(lines: [1, 0, 1, 1, 0, 0], moving: 3, large: true)))
        let after = h.stage.add(s.main, .meta("after", red: false))
        return orb.flags[.away] != nil && orb.motion.count == 1 && lot?.order == 0 && after.order == 2
    }
    #expect(try #require(r).get())
    #expect(!h.lines.contains { $0.contains("away") || $0.contains("hexagram") || $0.contains(" fx ") })
    #expect(h.lines.contains { $0.hasSuffix("on #1") })
    #expect(h.lines.contains { $0.hasSuffix(#"+ div.meta "after""#) })
}

/// Every sheet is `sheet open keeping` in the transcript, as the shim names it; the look (the mark's centred sheet,
/// the notice's class on the sheet) changes the views only (the review of 2026-12-10).
@Test func everySheetIsKeepingInTheTranscriptAndItsLookChangesNothing() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> Bool in
        _ = try await h.stage.screen()
        _ = h.stage.openSheet(.mark)
        let wasMark = h.stage.sheet?.kind == .mark
        h.stage.setSheetLook(.notice)
        let isNotice = h.stage.sheet?.kind == .notice
        h.stage.closeSheet()
        h.stage.setSheetLook(.keeping)
        return wasMark && isNotice && h.stage.sheet == nil
    }
    #expect(try #require(r).get())
    #expect(h.lines.contains { $0.hasSuffix("sheet open keeping") })
    #expect(!h.lines.contains { $0.contains("sheet open mark") || $0.contains("notice") })
}
