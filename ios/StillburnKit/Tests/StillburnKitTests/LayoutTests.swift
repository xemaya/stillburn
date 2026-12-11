// The phone sizes (S0: Metrics as declared in 3.12), and D's layout: text-wrap balance on the web's own line, fit-content
// boxes, rows of buttons, the keyboard lift, the date wheels, the field faces, the notice's rest, the help box and the
// gift box, the big lot over the ring, the date that dissolves, and the shell: the root inside the safe area, the API
// base, the minute timer. Where a box lands against
// the web's is the snapshot catalogue's job (`ios/test.sh --snapshots`, layout-diff.json).

import Testing
import SwiftUI
import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow
import StillburnTestSupport
@testable import StillburnKit

@Test func metricsSizes() {
    #expect(Metrics.pro == Metrics(width: 402, height: 874, top: 62, bottom: 34))
    #expect(Metrics.se.compact)
    #expect(!Metrics.pro.compact)
    #expect(!Metrics.max.compact)
}

@Test func metricsViewportUnits() {
    #expect(Metrics.pro.vw(10) == 40.2)
    #expect(Metrics.se.clamp(20, vw: 10, 30) == 30)
    #expect(Metrics.pro.clamp(50, vw: 10, 60) == 50)
}

/// A stage on virtual time, moved only while every task is parked (as the walk runner moves it).
private final class LayoutStage {
    let clock = VirtualClock()
    let stage: Stage

    init(_ stage: Stage? = nil) { self.stage = stage ?? Stage(clock: clock, record: false) }

    func run(_ body: @escaping () async throws -> Void) async {
        let task = stage.spawn(body)
        var idle = 0
        for _ in 0..<100_000 where task.result == nil {
            if clock.ledger.quiet {
                if clock.advance() { idle = 0; continue }
                idle += 1
                if idle > 50 { return }
            } else {
                idle = 0
            }
            await Task.yield()
        }
    }
}

@Suite struct LayoutChecks {
    @Test func theViewportUnitsClampAsTheCssDoes() {
        // The voice: clamp(21px, 5.6vw, 26px); the title: clamp(30px, 8.2vw, 38px). Pro, SE, Max.
        #expect(abs(Metrics.pro.clamp(21, vw: 5.6, 26) - 22.512) < 1e-9)
        #expect(Metrics.se.clamp(21, vw: 5.6, 26) == 21)
        #expect(abs(Metrics.max.clamp(21, vw: 5.6, 26) - 24.64) < 1e-9)
        #expect(abs(Metrics.se.clamp(30, vw: 8.2, 38) - 30.75) < 1e-9)
        #expect(abs(Metrics.max.clamp(30, vw: 8.2, 38) - 36.08) < 1e-9)
        #expect(Metrics(width: 600, height: 900, top: 0, bottom: 0).clamp(30, vw: 8.2, 38) == 38)
        // The column: 26 in from each side of a screen box at most 460 wide.
        #expect(Metrics.pro.column == 350 && Metrics.se.column == 323)
        #expect(Metrics(width: 800, height: 900, top: 0, bottom: 0).column == 408)
        #expect(abs(Metrics.pro.vh(7) - 61.18) < 1e-9)
    }

    @Test func balancedTextFindsTheNarrowestWidthThatKeepsTheLines() {
        // One line of 300 in 350 stays 300 wide; 500 in 350 takes two lines, balanced at 250.
        func lines(_ total: Double) -> (Double) -> Double { { w in (total / w).rounded(.up) } }
        #expect(abs(BalancedText.narrowest(350, height: lines(300)) - 300) <= 0.25)
        #expect(abs(BalancedText.narrowest(350, height: lines(500)) - 250) <= 0.25)
        #expect(BalancedText.narrowest(.infinity, height: lines(500)) == .infinity)
    }

    @Test func balancedTextBreaksTheSkyLineWhereTheWebDoes() {
        // Ref 25-sky-lot: the voice (Cormorant italic at clamp(21, 5.6vw, 26)) in the 350 pt column. Greedy breaking
        // would carry "Maiden. For" on the first line; text-wrap: balance breaks before "Maiden.", as the web shows it.
        let role = TextRole.voiceSmall(.pro)
        let font = role.ctFont()
        let words = "Tonight the sky stands at The Maiden. For you, a Break night.".split(separator: " ").map(String.init)
        let widths = words.map { Faces.width($0, font, kerning: role.kerning) }
        let space = Faces.width(" ", font, kerning: role.kerning)
        func text(_ ls: [[Int]]) -> [String] { ls.map { $0.map { words[$0] }.joined(separator: " ") } }
        #expect(text(WordFlow.lines(widths, space: space, width: 350)) == ["Tonight the sky stands at The Maiden. For", "you, a Break night."])
        let w = BalancedText.narrowest(350) { Double(WordFlow.lines(widths, space: space, width: $0).count) }
        #expect(text(WordFlow.lines(widths, space: space, width: w)) == ["Tonight the sky stands at The", "Maiden. For you, a Break night."])
    }

    @Test func boxesFitTheirContentUpToTheRoom() {
        // CSS width: fit-content under max-width: the content's own width, no wider than the room or the max.
        #expect(FitContent.width(room: 350, max: nil, ideal: 120) == 120)
        #expect(FitContent.width(room: 350, max: 300, ideal: 500) == 300)
        #expect(FitContent.width(room: 200, max: 300, ideal: 500) == 200)
        #expect(FitContent.width(room: nil, max: nil, ideal: 90) == 90)
    }

    @Test func buttonsWrapIntoRowsAsTheWebsDo() {
        // A row of buttons 10 apart (`.row { gap: 10px; flex-wrap: wrap }`): what does not fit starts the next row.
        let sizes = [CGSize(width: 100, height: 46), CGSize(width: 120, height: 46), CGSize(width: 140, height: 46)]
        let runs = RowFlow.lines(sizes, width: 300, spacing: 10)
        #expect(runs.map(\.items) == [[0, 1], [2]])
        #expect(runs.map(\.width) == [230, 140])
        #expect(RowFlow.lines(sizes, width: 400, spacing: 10).map(\.items) == [[0, 1, 2]])
    }

    @Test func theKeyboardLiftsTheFormClearOfIt() {
        // The form's foot 16 above the keyboard; nothing moves without a keyboard or when the form is clear of it; the
        // field's top never rises past the top inset.
        #expect(ScreenView.lift(form: FormBounds(top: 300, bottom: 600), keyboard: 300, height: 874, top: 62) == 42)
        #expect(ScreenView.lift(form: FormBounds(top: 300, bottom: 600), keyboard: 0, height: 874, top: 62) == 0)
        #expect(ScreenView.lift(form: FormBounds(top: 300, bottom: 400), keyboard: 300, height: 874, top: 62) == 0)
        #expect(ScreenView.lift(form: nil, keyboard: 300, height: 874, top: 62) == 0)
        #expect(ScreenView.lift(form: FormBounds(top: 120, bottom: 800), keyboard: 336, height: 874, top: 62) == 58)
        #expect(ScreenView.lift(form: FormBounds(top: .infinity, bottom: 600), keyboard: 300, height: 874, top: 62) == 42)
    }

    @Test func theDateWheelsKnowTheMonths() {
        #expect(DateWheels.days(DateParts()) == 31)
        #expect(DateWheels.days(DateParts(month: 2)) == 29)
        #expect(DateWheels.days(DateParts(month: 2, year: 2023)) == 28)
        #expect(DateWheels.days(DateParts(month: 2, year: 2024)) == 29)
        #expect(DateWheels.days(DateParts(month: 2, year: 1900)) == 28)
        #expect(DateWheels.days(DateParts(month: 2, year: 2000)) == 29)
        #expect(DateWheels.days(DateParts(month: 4, year: 1999)) == 30)
        #expect(DateWheels.days(DateParts(month: 12)) == 31)
    }

    @Test func eachFieldTakesTheFaceOfItsKind() {
        // design-script's kinds: asking.js's telling box and the line said her own way (both `textarea.tell`), the
        // invitation code, a gift's line. The kind decides, not the length or the lines.
        let field = { (kind: FieldSpec.Kind, multiline: Bool) in
            FieldsView.face(FieldSpec(label: "", placeholder: "", maxLength: 600, multiline: multiline, kind: kind))
        }
        #expect(field(.tell, true) == .tell)
        #expect(field(.yourWay, true) == .tell)
        #expect(field(.code, false) == .code)
        #expect(field(.gift, false) == .gift)
        #expect(field(.gift, true) == .gift)
        #expect(FieldsView.face(FieldSpec(label: "", placeholder: "", maxLength: 12, multiline: false)) == .gift)
    }

    @Test func aSheetHeadingIsSetOffAndItsMetaIsNot() async {
        // keeping.js: the sheet's h2s are headings (`.sheet h2`, 18 above, first or not); its meta is a plain meta.
        let d = LayoutStage()
        let stage = d.stage
        var sheet: Screen?, meta = 0, heading = 0
        await d.run {
            let s = stage.openSheet(.keeping)
            meta = stage.add(s.main, .meta("Privacy & help", red: false)).id
            heading = stage.add(s.main, .heading("Your words and the model")).id
            sheet = s
        }
        guard let s = sheet else { Issue.record("no sheet"); return }
        let item = { (id: Int) in s.items.first { $0.id == id }! }
        #expect(Bay.margins(.item(item(heading)), after: .item(item(meta)), screen: s, sheet: .keeping) == 18)
        #expect(Bay.margins(.item(item(heading)), after: nil, screen: s, sheet: .keeping) == 18)
        #expect(Bay.margins(.item(item(meta)), after: nil, screen: s, sheet: .keeping) == 0)
    }

    /// A notice screen as consent.js builds it: the body, then the rest.
    private func notice(_ d: LayoutStage, ticksOnly: Bool = false) async -> (body: Item, rest: Item)? {
        let stage = d.stage
        var out: (Item, Item)?
        await d.run {
            let s = try await stage.screen(.scroll, .notice)
            let body = stage.add(s.main, .notice(NoticeSpec(provider: "", version: "", paragraphs: ["What happens to her words."],
                                                            ticks: [])), fades: true)
            let rest = stage.add(s.main, .noticeRest(ticks: ["I agree to my words being sent.", "I understand what I write may say something about my health."],
                                                     links: ticksOnly ? [] : ["Privacy notice", "Health data", "Terms"],
                                                     buttons: ticksOnly ? [] : ["Agree", "Keep my words here"],
                                                     foot: ticksOnly ? "" : "If you keep them here, nothing you write leaves this phone."),
                                 fades: true)
            out = (body, rest)
        }
        return out
    }

    @Test func theNoticeRestGivesTheAgreementsOnceBothAreOn() async {
        // consent.js: Agree opens only when both ticks are on and sends both; "Keep my words here" sends neither. The
        // prompt may be asked of the rest or of the body: the ticks are the rest's either way.
        let d = LayoutStage()
        let stage = d.stage
        guard let (body, rest) = await notice(d) else { Issue.record("no notice"); return }
        #expect(Submit.ticks(body, stage)?.item == rest.id)
        #expect(Submit.ticks(rest, stage)?.count == 2)
        await d.run {
            _ = stage.spawn { _ = try await stage.ask(.notice(item: body.id)) }
            try await stage.wait(10)
        }
        let drafts = Drafts()
        guard let submit = Submit.bound(rest, stage, drafts: drafts) else { Issue.record("no open notice"); return }
        #expect(submit.value(t: 0) == nil)
        drafts.ticks[rest.id] = [1]
        #expect(submit.value(t: 0) == nil)
        drafts.ticks[rest.id] = [0, 1]
        #expect(submit.value(t: 0) == .notice(ai: true, health: true))
        #expect(submit.nothing == .notice(ai: false, health: false))
    }

    @Test func theNoticeRestLaysItsPartsOutAsTheWebDoes() async {
        // `.notice-rest`: 10 apart; the row 6 further down, Agree over the quiet one 4 apart (48 + 4 + 48). ref
        // 14-notice: the second tick ends at 670.4, the links run 680.4 to 718.4, the row 734.4 to 834.4, the foot at
        // 844.4. A part the rest does not have takes no room (the controls sheet's ticks alone).
        #expect(Faces.register())
        for ticksOnly in [false, true] {
            let d = LayoutStage()
            guard let (_, rest) = await notice(d, ticksOnly: ticksOnly) else { Issue.record("no notice"); return }
            final class Parts { var all: [String: CGRect] = [:]; var size = CGSize.zero }
            let parts = Parts()
            let view = ItemView(stage: d.stage, item: rest, t: 5000)
                .environment(\.metrics, .pro)
                .environment(\.drafts, Drafts())
                .environment(\.renderMode, .snapshot)
                .frame(width: 350)
                .overlayPreferenceValue(PartBoundsKey.self) { anchors in
                    GeometryReader { g in
                        let _ = { parts.all = anchors.mapValues { g[$0] }; parts.size = g.size }()
                        Color.clear
                    }
                }
            let r = ImageRenderer(content: view)
            r.proposedSize = ProposedViewSize(width: 350, height: nil)
            #expect(r.cgImage != nil)
            let p = { (name: String) in parts.all["\(rest.id).\(name)"] ?? .null }
            #expect(p("tick0").minY == 0)
            #expect(abs(p("tick1").minY - (p("tick0").maxY + 10)) < 0.5)
            if ticksOnly {
                #expect(Set(parts.all.keys) == ["\(rest.id).tick0", "\(rest.id).tick1"])
                #expect(abs(parts.size.height - p("tick1").maxY) <= 0.5)
            } else {
                #expect(abs(p("links").minY - (p("tick1").maxY + 10)) < 0.5)
                #expect(abs(p("row").minY - (p("links").maxY + 16)) < 0.5)
                #expect(abs(p("row").height - 100) < 0.5)
                #expect(abs(p("foot").minY - (p("row").maxY + 10)) < 0.5)
                #expect(abs(parts.size.height - p("foot").maxY) <= 0.5)   // laid out on the half point
            }
        }
    }

    /// Each part's box (PartBoundsKey), the item drawn alone at the column's width where `place` puts it, at the
    /// snapshots' scale (layout rounds to the pixel).
    private func parts(_ d: LayoutStage, _ item: Item, place: Place) -> (all: [String: CGRect], height: Double) {
        final class Parts { var all: [String: CGRect] = [:]; var size = CGSize.zero }
        let parts = Parts()
        let view = ItemView(stage: d.stage, item: item, t: 5000)
            .environment(\.metrics, .pro)
            .environment(\.drafts, Drafts())
            .environment(\.renderMode, .snapshot)
            .environment(\.place, place)
            .frame(width: 350)
            .overlayPreferenceValue(PartBoundsKey.self) { anchors in
                GeometryReader { g in
                    let _ = { parts.all = anchors.mapValues { g[$0] }; parts.size = g.size }()
                    Color.clear
                }
            }
        let r = ImageRenderer(content: view)
        r.scale = 2
        r.proposedSize = ProposedViewSize(width: 350, height: nil)
        #expect(r.cgImage != nil)
        return (parts.all, Double(parts.size.height))
    }

    @Test func theHelpBoxIsSetAsTheSheetSetsIt() async {
        // keeping.js's help view: `div.help.helpbox`, 18 apart, `.sheet h1` keeping its 4 below and `.sheet p` the
        // sheet's 14.5 / 1.55 (both written after `.help`'s). ref 48-privacy-help: h1 123.2 + 71.3, p at 216.5, 44.9 tall.
        #expect(Faces.register())
        let d = LayoutStage()
        var box: Item?, sheet: Screen?
        await d.run {
            let s = d.stage.openSheet(.help)
            box = d.stage.add(s.main, .helpLines(.at(.US, body: KEEPING.helpBody)))
            sheet = s
        }
        guard let box, let s = sheet else { Issue.record("no box"); return }
        let place = Place(kind: s.kind, tags: s.tags, slot: .main, sheet: .help, family: Family.of(s, sheet: .help, .pro))
        let (all, height) = parts(d, box, place: place)
        let p = { (i: Int) in all["\(box.id).part\(i)"] ?? .null }
        let count = HelpBox.at(.US).parts.count
        #expect(all.count == count)
        #expect(p(0).minY == 0)
        #expect(abs(p(1).minY - (p(0).maxY + 22)) < 0.5)
        for i in 2..<count { #expect(abs(p(i).minY - (p(i - 1).maxY + 18)) < 0.5) }
        let line = 14.5 * 1.55
        #expect(abs(p(1).height - (p(1).height / line).rounded() * line) < 0.6)
        #expect(abs(height - p(count - 1).maxY) <= 0.5)
        // The crisis page's paragraphs are `.help p`; the sheet's, its box's included, are `.sheet p`.
        #expect(KeepingSheet.para(place) == .sheetPara)
        #expect(KeepingSheet.para(Place(kind: .help)) == .helpPara)
    }

    @Test func theGiftBoxGivesItsWordsOnceThereAreSome() async {
        // lamp.js giveToLamp: Give is off until the words are more than spaces, then gives them; Not tonight gives none.
        let d = LayoutStage()
        let stage = d.stage
        var box: Item?
        await d.run {
            let s = try await stage.screen(.night)
            let it = stage.add(s.below, .giftBox(FieldSpec(label: "", placeholder: "One thing from today", maxLength: 90, multiline: false),
                                                 note: "It burns here.",
                                                 buttons: ButtonGroup(buttons: [ButtonSpec(label: "Give it", disabled: true),
                                                                                ButtonSpec(label: "Not tonight", quiet: true)])),
                               fades: true)
            _ = stage.spawn { _ = try await stage.ask(.field(item: it.id, maxLength: 90)) }
            try await stage.wait(10)
            box = it
        }
        guard let box else { Issue.record("no box"); return }
        let drafts = Drafts()
        guard let submit = Submit.bound(box, stage, drafts: drafts) else { Issue.record("no open field"); return }
        #expect(submit.value(t: 0) == nil && !FieldsView.hasWords(""))
        drafts.text[box.id] = "   "
        #expect(submit.value(t: 0) == nil && !FieldsView.hasWords("   "))
        drafts.text[box.id] = " a long day "
        #expect(submit.value(t: 0) == .text("a long day") && FieldsView.hasWords(" a long day "))
        #expect(submit.nothing == .text(nil))
    }

    @Test func theGiftBoxLaysItsPartsOutAsTheWebDoes() async {
        // `.giftbox`: 12 apart, centred. ref 37-night-gift: the field 456.1 + 44, the note at 512.1 (18.8), the row at
        // 542.9 (48), the box's foot at 590.9.
        #expect(Faces.register())
        let d = LayoutStage()
        var box: Item?
        await d.run {
            let s = try await d.stage.screen(.night)
            box = d.stage.add(s.below, .giftBox(FieldSpec(label: "", placeholder: "One thing from today", maxLength: 90, multiline: false),
                                                note: "It burns here. It never leaves this phone.",
                                                buttons: ButtonGroup(buttons: [ButtonSpec(label: "Give it", disabled: true),
                                                                               ButtonSpec(label: "Not tonight", quiet: true)])))
        }
        guard let box else { Issue.record("no box"); return }
        let (all, height) = parts(d, box, place: Place(kind: .night, slot: .below))
        let p = { (name: String) in all["\(box.id).\(name)"] ?? .null }
        #expect(p("field").minY == 0 && abs(p("field").height - 44) < 0.5 && abs(p("field").width - 320) < 0.5)
        #expect(abs(p("note").minY - (p("field").maxY + 12)) < 0.5)
        #expect(abs(p("row").minY - (p("note").maxY + 12)) < 0.5 && abs(p("row").height - 48) < 0.5)
        #expect(abs(height - p("row").maxY) <= 0.5)
    }

    @Test func wordsAreCountedAsTheWebCountsThem() {
        // copy.js words(): runs of non-space; give opens from a field's minWords.
        #expect(Submit.words("  I keep   losing\tthe thread \n") == 5)
        #expect(Submit.words("") == 0)
        #expect(Submit.words("   ") == 0)
    }

    @Test func theBigLotSitsOverTheRingNotInTheColumn() async {
        // reading.js turnSky: the lot goes in the ring's own box (`.ring-center > .hex`), centred on it.
        let d = LayoutStage()
        let stage = d.stage
        var ids: (ring: Int, big: Int, small: Int, screen: Screen?) = (0, 0, 0, nil)
        await d.run {
            let s = try await stage.screen(.top)
            let main = Region(screen: s.id, slot: .main)
            ids.ring = stage.add(main, .ring(RingSpec(natal: 15, tonight: 19, labels: []))).id
            ids.big = stage.add(main, .hexagram(HexagramSpec(lines: [1, 0, 0, 1, 1, 0], moving: 6, large: true))).id
            ids.small = stage.add(main, .hexagram(HexagramSpec(lines: [1, 0, 0, 1, 1, 0], moving: 6))).id
            ids.screen = s
        }
        guard let s = ids.screen else { Issue.record("no screen"); return }
        let item = { (id: Int) in s.items.first { $0.id == id }! }
        #expect(Bay.onRing(item(ids.big), in: s))
        #expect(!Bay.onRing(item(ids.small), in: s))
        #expect(!Bay.onRing(item(ids.ring), in: s))
        let blocks = Bay.of(s, Family.of(s, sheet: nil, .pro), sheet: nil).map(\.id)
        #expect(blocks == ["i\(ids.ring)", "i\(ids.small)"])
    }

    @Test func theDateHidesFromTheMomentItDissolves() async {
        // fx.js dissolveToPoint sets the date's opacity to 0 as its dots take over (opening.js, asking.js).
        let d = LayoutStage()
        let stage = d.stage
        var date = 0, other = 0
        await d.run {
            let s = try await stage.screen(.centred)
            let main = Region(screen: s.id, slot: .main)
            date = stage.add(main, .bigDate("March 2 1994")).id
            other = stage.add(main, .meta("Your star", red: false)).id
            try await stage.wait(500)
            stage.fx.post(.dissolve(item: date, words: ["March 2 1994"], style: .plain))
        }
        #expect(!MetaView.dissolving(stage, date, t: 499))
        #expect(MetaView.dissolving(stage, date, t: 500))
        #expect(MetaView.dissolving(stage, date, t: 2000))
        #expect(!MetaView.dissolving(stage, other, t: 2000))
    }

    @Test func thePacksAreCentredAsTheScreenCentresThem() {
        // B's look at the next lamp (refs 20-paywall, 43-shop): `.pack` sets no text-align, so the screen's
        // `text-align: center` puts its name and its line in the middle of the pack. They were drawn flush left; the
        // layout check compares the web's blocks, which are the pack's width either way, so it could not tell. Each
        // pack is drawn alone, 150 wide as two packs are in the column.
        #expect(Faces.register())
        for (i, (product, words)) in zip(ProductID.allCases, VOW.packs).enumerated() {
            final class Parts { var all: [String: CGRect] = [:]; var size = CGSize.zero }
            let parts = Parts()
            let offer = PackOffer(product: product, title: words[0], line: words[1], displayPrice: nil)
            let view = PackFace(offer: offer, item: 1, index: i)
                .environment(\.metrics, .pro)
                .environment(\.renderMode, .snapshot)
                .frame(width: 150)
                .overlayPreferenceValue(PartBoundsKey.self) { anchors in
                    GeometryReader { g in
                        let _ = { parts.all = anchors.mapValues { g[$0] }; parts.size = g.size }()
                        Color.clear
                    }
                }
            let r = ImageRenderer(content: view)
            r.scale = 2
            r.proposedSize = ProposedViewSize(width: 150, height: nil)
            #expect(r.cgImage != nil)
            guard let name = parts.all["1.name\(i)"], let line = parts.all["1.line\(i)"] else {
                Issue.record("no parts for \(words[0]): \(parts.all.keys.sorted())"); continue
            }
            let middle = Double(parts.size.width) / 2
            #expect(abs(name.midX - middle) < 0.5, "\(words[0]): the name's middle at \(name.midX), the pack's at \(middle)")
            #expect(abs(line.midX - middle) < 0.5, "\(words[0]): the line's middle at \(line.midX), the pack's at \(middle)")
            #expect(name.width < parts.size.width - 30)
        }
    }
}

@Suite struct ShellChecks {
    /// A host on virtual time over S0's world: no server, a fresh phone, no App Store.
    private func host(_ clock: VirtualClock) -> FlowHost {
        let api = NullAPI()
        let day = SystemDayClock()
        let services = Services(api: api, tokens: MemoryTokenStore(), phone: MemoryPhoneStore(),
                                outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day), day: day, purchases: NoPurchases(),
                                haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                                languages: ["en-US"], session: .invite)
        return FlowHost(services: services, clock: clock, flags: FlowFlags())
    }

    @Test func theRootPlacesTheStageInsideTheSafeArea() async {
        // The root reads the insets where the safe area is respected and lays the stage out over the whole screen:
        // the corner word at T + 6 (map-look 1.6), on Pro and on SE.
        for m in [Metrics.pro, Metrics.se] {
            let clock = VirtualClock()
            let host = host(clock)
            let d = LayoutStage(host.stage)
            var corner = 0
            await d.run {
                let s = try await host.stage.screen(.top)
                corner = host.stage.add(Region(screen: s.id, slot: .corner), .corner("menu")).id
            }
            final class Boxes { var all: [Int: CGRect] = [:] }
            let boxes = Boxes()
            let view = StillburnRoot(model: AppModel(host: host))
                .safeAreaPadding(EdgeInsets(top: m.top, leading: 0, bottom: m.bottom, trailing: 0))
                .frame(width: m.width, height: m.height)
                .overlayPreferenceValue(ItemBoundsKey.self) { anchors in
                    GeometryReader { g in
                        let _ = { boxes.all = anchors.mapValues { g[$0] } }()
                        Color.clear
                    }
                }
            let r = ImageRenderer(content: view)
            r.proposedSize = ProposedViewSize(width: m.width, height: m.height)
            #expect(r.cgImage != nil)
            let box = boxes.all[corner]
            #expect(box != nil)
            #expect(abs((box?.minY ?? 0) - (m.top + 6)) < 0.5, "corner at \(box?.minY ?? -1) on \(m.height)")
        }
    }

    @Test func theAddressComesOnlyFromTheBuild() {
        // Info.plist API_BASE_URL: an https URL with a host; plain http only in DEBUG (the tests' build); an unset
        // build variable is no address.
        #expect(Live.apiBase("https://127.0.0.1")?.host == "127.0.0.1")
        #expect(Live.apiBase(" https://127.0.0.1/ ")?.host == "127.0.0.1")
        #expect(Live.apiBase("") == nil)
        #expect(Live.apiBase("$(API_BASE_URL)") == nil)
        #expect(Live.apiBase("https" + "://") == nil)
        #expect(Live.apiBase("ftp" + "://127.0.0.1") == nil)
        #if DEBUG
        #expect(Live.apiBase("http://127.0.0.1:8080")?.port == 8080)
        #endif
    }

    @Test func theMinuteTimerWakesJustPastEachMinute() {
        // So the 04:00 turn is seen at 04:00 (host.dayTick, 3.10).
        #expect(AppModel.untilNextMinute(Date(timeIntervalSinceReferenceDate: 120)) == 60.25)
        #expect(AppModel.untilNextMinute(Date(timeIntervalSinceReferenceDate: 119.5)) == 0.75)
        #expect(AppModel.untilNextMinute(Date(timeIntervalSinceReferenceDate: 150)) == 30.25)
    }
}

/// The review of the C and D merges (2026-12-10): what D's views and shell got wrong, pinned.
@Suite struct ReviewChecks {
    @Test func aHelpRowOpensItsLinkAsCopyJsWritesIt() {
        // help.js opens a row's href as written: the text lines keep their keyword (`sms:741741?&body=HOME`, item 4).
        let links = SystemLinks(base: URL(string: "https://127.0.0.1")!)
        var bodies = 0
        for c in [HelpCountry.US, .GB, .CA, .AU, .IE, .NZ, .other] {
            for part in HelpBox.at(c).parts {
                guard case .helpLine(let line) = part else { continue }
                #expect(links.url(for: HelpView.target(line))?.absoluteString == line.href, "\(c): \(line.what)")
                if line.href.contains("body=") { bodies += 1 }
            }
        }
        #expect(bodies == 3)
    }

    @Test func aSheetClearedWithoutLeavingIsNotDrawn() {
        // Item 2: Erase everything (or a restart) clears the stage with the sheet up and no leftAt. The sheet is not
        // drawn at any later moment; a sheet that leaves fades from its stamp, still open, then closed, then is gone.
        let clock = VirtualClock()
        let stage = Stage(clock: clock, record: false)
        _ = stage.openSheet(.keeping)
        guard let s = stage.sheet else { Issue.record("no sheet"); return }
        let at = s.screen.enteredAt
        #expect(SheetFade.opacity(s, open: true, t: at) == 0)
        #expect(SheetFade.opacity(s, open: true, t: at + Tempo.sheet) == 1)
        #expect(SheetFade.cover(stage.sheet, t: at + Tempo.sheet) == 1)
        stage.clear()
        for later in [0.0, 1, 400, 10_000] { #expect(SheetFade.opacity(s, open: false, t: at + Tempo.sheet + later) == nil) }
        #expect(SheetFade.cover(stage.sheet, t: at + Tempo.sheet) == 0)

        _ = stage.openSheet(.keeping)
        guard let left = stage.sheet else { Issue.record("no second sheet"); return }
        stage.leaveSheet()
        guard let from = left.screen.leftAt else { Issue.record("no stamp"); return }
        #expect(SheetFade.opacity(left, open: true, t: from) == 1)
        let half = SheetFade.opacity(left, open: true, t: from + 200) ?? -1
        #expect(half > 0 && half < 1)
        stage.closeSheet()
        #expect(left.screen.leftAt == from)
        #expect((SheetFade.opacity(left, open: false, t: from + 200) ?? -1) == half)
        #expect(SheetFade.opacity(left, open: false, t: from + Tempo.sheet) == nil)
    }

    @Test func oneSaveTapAnswersTheChooseAndTheSheetFollows() async {
        // Item 1: mark.js's loop, choose(Save, Next) then keep. The Save tap answers the choose (ButtonsView.press); the
        // keep prompt that follows is the presenter's at once, with no second tap, and no row button is bound to it.
        let d = LayoutStage()
        let stage = d.stage
        var row: Item?
        var canvas: Item?
        await d.run {
            let s = try await stage.screen(.centred)
            // Stands for the mark: MarkImage is E's, so a canvas that is no mark gives no picture.
            let c = stage.add(s.main, .meta("the mark", red: false))
            let r = stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Keep the mark"),
                                                                     ButtonSpec(label: "Light the lamp", quiet: true)])))
            canvas = c
            row = r
            _ = stage.spawn {
                _ = try await stage.choose([(r.button(0), "save"), (r.button(1), "next")])
                _ = try await stage.ask(.keep(mark: c.id))
            }
            try await stage.wait(10)
        }
        guard let row, let canvas, let choose = stage.prompts.last else { Issue.record("no choose"); return }
        #expect(KeepShare.prompt(stage) == nil)
        stage.answer(choose.id, .index(0))
        await d.run { try await stage.wait(10) }
        guard let keep = KeepShare.prompt(stage) else { Issue.record("no keep after one tap"); return }
        #expect(keep.ask == .keep(mark: canvas.id))
        #expect(Submit.bound(row, stage, drafts: Drafts()) == nil)
        #expect(KeepShare.picture(keep, stage) == nil)
    }

    @Test func theTellingScreenKeepsItsNoteAndGiveAboveTheKeyboard() async {
        // Item 3: asking.js tell, `screen('top')` with the anchor, the line, `textarea.tell`, the AI note and Give as
        // blocks of their own (golden F02). Live, the editor keeps the web's 150 (ref 15-tell: textarea h 150) instead
        // of the whole column, and the lift brings the note and Give, not just the field, above the keyboard (SE with
        // QuickType about 260, Pro about 336, map-look 7.5), the field's top still below the top inset.
        #expect(Faces.register())
        for (m, keyboard) in [(Metrics.se, 260.0), (Metrics.pro, 336.0)] {
            let d = LayoutStage()
            var field: Item?, note: Item?, give: Item?
            var screen: Screen?
            await d.run {
                let s = try await d.stage.screen(.top)
                d.stage.add(s.main, .anchor("Losing the thread"))
                d.stage.add(s.main, .voice(.small, sentences: ["Tell it the way you would to someone who already knows you."]))
                field = d.stage.add(s.main, .field(FieldSpec(label: "Tell it", placeholder: "", maxLength: 600, multiline: true,
                                                             initial: "I keep ", minWords: 4, kind: .tell)))
                note = d.stage.add(s.main, .note("An AI model reads this, not a person.", plain: true))
                give = d.stage.add(s.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: "Give it to me", disabled: true)])))
                screen = s
            }
            guard let screen, let field, let note, let give else { Issue.record("no telling screen"); return }
            #expect(ScreenView.form(screen.items) == [field.id, note.id, give.id])
            final class Boxes { var all: [Int: CGRect] = [:] }
            let boxes = Boxes()
            let view = ScreenView(stage: d.stage, screen: screen, t: 10_000)
                .environment(\.metrics, m)
                .environment(\.drafts, Drafts())
                .environment(\.renderMode, .live)
                .frame(width: m.width, height: m.height)
                .overlayPreferenceValue(ItemBoundsKey.self) { anchors in
                    GeometryReader { g in
                        let _ = { boxes.all = anchors.mapValues { g[$0] } }()
                        Color.clear
                    }
                }
            let r = ImageRenderer(content: view)
            r.proposedSize = ProposedViewSize(width: m.width, height: m.height)
            #expect(r.cgImage != nil)
            guard let fb = boxes.all[field.id], let nb = boxes.all[note.id], let gb = boxes.all[give.id] else {
                Issue.record("no boxes on \(m.height)"); return
            }
            #expect(abs(fb.height - FieldsView.tellHeight) < 0.5, "the field is \(fb.height) tall on \(m.height)")
            #expect(nb.minY > fb.maxY && gb.minY > nb.maxY)
            let lift = ScreenView.lift(form: FormBounds(top: fb.minY, bottom: gb.maxY), keyboard: keyboard, height: m.height, top: m.top)
            let over = m.height - keyboard
            #expect(gb.maxY - lift + 16 <= over + 0.5, "Give's foot at \(gb.maxY - lift) against the keyboard at \(over) on \(m.height)")
            #expect(nb.maxY - lift <= over && fb.minY - lift >= m.top - 0.5)
        }
    }

    @Test func aTapPromptGoesOnFromItsLayerAndItsHintIsItsButton() async {
        // Item 8: ui.js tap(), the shadow's line on a `screen('top')`. The words' gesture is on only while a tap prompt
        // of this layer is open; the hint is that prompt's button to VoiceOver; going on waits for the arming.
        let d = LayoutStage()
        let stage = d.stage
        var region: Region?
        await d.run {
            let s = try await stage.screen(.top)
            stage.say(s.main, "It keeps its distance, and you keep yours.")
            region = s.main
        }
        guard let region else { Issue.record("no screen"); return }
        #expect(ScreenView.tapPrompt(stage, sheet: false) == nil)
        #expect(!HintView.goesOn(stage, text: INLINE.tapToGoOn, sheet: false))
        let task = stage.spawn { try await stage.tap(region, delay: 0) }
        await d.run { try await stage.wait(1) }
        guard let p = ScreenView.tapPrompt(stage, sheet: false) else { Issue.record("no tap prompt"); return }
        #expect(ScreenView.tapPrompt(stage, sheet: true) == nil)
        #expect(HintView.goesOn(stage, text: INLINE.tapToGoOn, sheet: false))
        #expect(!HintView.goesOn(stage, text: INLINE.tapToGoOn, sheet: true))
        #expect(!HintView.goesOn(stage, text: "Hold to keep it", sheet: false))
        ScreenView.goOn(stage, sheet: false, t: p.armAt - 1)
        #expect(ScreenView.tapPrompt(stage, sheet: false) != nil)
        ScreenView.goOn(stage, sheet: false, t: p.armAt)
        await d.run { try await stage.wait(1) }
        #expect(ScreenView.tapPrompt(stage, sheet: false) == nil)
        #expect(task.result != nil)
    }

    @Test func theMenuIsOnEveryScreenAfterTheFirstRunAndNothingLiesOverASheet() async {
        // Item 6 (E12): no entry before the first lamp; none where the web draws its own corner word; otherwise on the
        // top screen, with its fade. Item 11: the entry and the no-person line both go under a sheet.
        var phone = PhoneState()
        #expect(!ChromeMenu.ranOnce(phone))
        phone.past = [PastLamp(day: DayKey(y: 2026, m: 12, d: 1)!, outcome: .returned)]
        #expect(ChromeMenu.ranOnce(phone))
        #expect(ChromeMenu.word == KEEPING.entry)

        let d = LayoutStage()
        let stage = d.stage
        var resting: Screen?
        await d.run {
            let s = try await stage.screen(.centred)
            stage.add(Region(screen: s.id, slot: .corner), .corner(KEEPING.entry))
            resting = s
        }
        guard let resting else { Issue.record("no resting screen"); return }
        #expect(ChromeMenu.opacity(stage, ranOnce: true, t: resting.enteredAt + Tempo.screen) == 0)
        var telling: Screen?
        await d.run {
            let s = try await stage.screen(.top)
            stage.add(s.main, .anchor("Losing the thread"))
            telling = s
            try await stage.wait(Tempo.screen)
        }
        guard let telling else { Issue.record("no telling screen"); return }
        let settled = telling.enteredAt + Tempo.screen
        #expect(ChromeMenu.opacity(stage, ranOnce: false, t: settled) == 0)
        #expect(ChromeMenu.opacity(stage, ranOnce: true, t: telling.enteredAt) == 0)
        #expect(ChromeMenu.opacity(stage, ranOnce: true, t: settled) == 1)

        stage.raiseDisclosure()
        guard let raised = stage.disclosureAt else { Issue.record("no line"); return }
        await d.run { try await stage.wait(Tempo.fadeOn) }
        let up = raised + Tempo.fadeOn
        #expect(Disclosure.shown(stage, t: up) && Disclosure.opacity(stage, t: up) == 1)
        _ = stage.openSheet(.keeping)
        guard let sheet = stage.sheet else { Issue.record("no sheet"); return }
        let rising = sheet.screen.enteredAt + Tempo.sheet / 2
        let line = Disclosure.opacity(stage, t: rising), entry = ChromeMenu.opacity(stage, ranOnce: true, t: rising)
        #expect(line > 0 && line < 1 && entry > 0 && entry < 1)
        let open = sheet.screen.enteredAt + Tempo.sheet
        #expect(!Disclosure.shown(stage, t: open) && Disclosure.opacity(stage, t: open) == 0)
        #expect(ChromeMenu.opacity(stage, ranOnce: true, t: open) == 0)
    }
}
