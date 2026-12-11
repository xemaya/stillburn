// The phone sizes (S0: Metrics as declared in 3.12), and D's layout: text-wrap balance on the web's own line, fit-content
// boxes, rows of buttons, the keyboard lift, the date wheels, the field faces, the big lot over the ring, the date that
// dissolves, and the shell: the root inside the safe area, the API base, the minute timer. Where a box lands against
// the web's is the snapshot catalogue's job (`ios/test.sh --snapshots`, layout-diff.json).

import Testing
import SwiftUI
import Foundation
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

    @Test func theKeyboardLiftsTheFieldClearOfIt() {
        // The field's foot 16 above the keyboard; nothing moves without a keyboard or when the field is clear of it.
        #expect(ScreenView.lift(fieldBottom: 600, keyboard: 300, height: 874) == 42)
        #expect(ScreenView.lift(fieldBottom: 600, keyboard: 0, height: 874) == 0)
        #expect(ScreenView.lift(fieldBottom: 400, keyboard: 300, height: 874) == 0)
        #expect(ScreenView.lift(fieldBottom: nil, keyboard: 300, height: 874) == 0)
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
        // asking.js's telling box (multiline), the invitation code (short), a gift's line (one line).
        #expect(FieldsView.face(FieldSpec(label: "", placeholder: "", maxLength: 600, multiline: true)) == .tell)
        #expect(FieldsView.face(FieldSpec(label: "", placeholder: "", maxLength: 12, multiline: false)) == .code)
        #expect(FieldsView.face(FieldSpec(label: "", placeholder: "", maxLength: 80, multiline: false)) == .gift)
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
