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
