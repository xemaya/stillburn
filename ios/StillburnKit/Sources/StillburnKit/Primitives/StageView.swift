// The stage, drawn (architecture.md 3.12). Views are functions of (stage, stage time): live, a TimelineView supplies
// the time; snapshots fix it with `\.stageTime`. Reads `\.metrics`, `\.stageTime`, `\.access` and `\.renderMode`.
//
// S0 keeps two things here (S0 review D1, E1): StageView, which picks the time source, and ItemView, the one
// exhaustive switch from Content to a view type. Every view it names has the init `(stage:item:t:)` and lives in its
// owner's file (2.2): D's in Primitives/ and App/Chrome.swift, E's in Scenes/. S0 created each as a stub that draws
// the Placeholder until its owner writes it, so D and E never edit this file. The frame (map-look 1.7's layers, the
// screens and their fades, the sheet) is StageFrame, D's, in Primitives/StageBody.swift. Views answer prompts with
// `stage.answer(_:_:)` and reach the app only through `\.stageActions` (3.12 as amended); staged copy is drawn with
// `Text(verbatim:)` (R12).

import SwiftUI
import StillburnRules
import StillburnFlow

public struct StageView: View {
    let stage: Stage
    @Environment(\.stageTime) private var source

    public init(stage: Stage) { self.stage = stage }

    public var body: some View {
        switch source {
        case .fixed(let t):
            StageFrame(stage: stage, t: t)
        case .live:
            TimelineView(.animation) { _ in StageFrame(stage: stage, t: stage.clock.now) }
        }
    }
}

/// Where each item is drawn, by item id. ItemView publishes it; StageFrame reads it with `overlayPreferenceValue`
/// and hands it to the particle layer, so an effect finds its item (`FXRequest.item`) on screen (S0 review E1).
nonisolated public struct ItemBoundsKey: PreferenceKey {
    public static var defaultValue: [Int: Anchor<CGRect>] { [:] }
    public static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Content -> view type. The switch is exhaustive on purpose: a new Content case does not compile until it is drawn.
struct ItemView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        drawn.anchorPreference(key: ItemBoundsKey.self, value: .bounds) { [item.id: $0] }
    }

    @ViewBuilder private var drawn: some View {
        switch item.content {
        case .voice: SayView(stage: stage, item: item, t: t)                  // D: Primitives/SayView.swift
        case .meta, .heading, .note, .title, .anchor, .matter, .bigDate, .caption, .rule, .guardianName:
            MetaView(stage: stage, item: item, t: t)                          // D: Primitives/Meta.swift
        case .hint: HintView(stage: stage, item: item, t: t)                  // D: Primitives/HintView.swift
        case .corner: CornerView(stage: stage, item: item, t: t)              // D: App/Chrome.swift (the web's corner; menu-everywhere is ChromeMenu)
        case .buttons: ButtonsView(stage: stage, item: item, t: t)            // D: Primitives/Buttons.swift
        case .field, .giftBox: FieldsView(stage: stage, item: item, t: t)     // D: Primitives/Fields.swift
        case .dates: DateWheels(stage: stage, item: item, t: t)               // D: Primitives/DateWheels.swift
        case .doors: DoorsView(stage: stage, item: item, t: t)                // D: Primitives/Doors.swift
        case .cards: CardsView(stage: stage, item: item, t: t)                // D: Primitives/Cards.swift
        case .objects: ObjectsView(stage: stage, item: item, t: t)            // D: Primitives/Objects.swift
        case .plan, .readingPart: ReadingView(stage: stage, item: item, t: t) // D: Primitives/ReadingView.swift
        case .packs: PacksView(stage: stage, item: item, t: t)                // D: Primitives/Packs.swift
        case .notice, .noticeRest: NoticeView(stage: stage, item: item, t: t) // D: Primitives/NoticeView.swift
        case .helpLines, .helpLine, .helpMore: HelpView(stage: stage, item: item, t: t) // D: Primitives/HelpView.swift
        case .links: LinksView(stage: stage, item: item, t: t)                // D: Primitives/Links.swift
        case .para, .status: KeepingSheet(stage: stage, item: item, t: t)     // D: Primitives/KeepingSheet.swift
        case .orb: OrbView(stage: stage, item: item, t: t)                    // E: Scenes/Orb.swift
        case .nights: LampView(stage: stage, item: item, t: t)                // E: Scenes/LampView.swift
        case .seal: SealView(stage: stage, item: item, t: t)                  // E: Scenes/Seal.swift
        case .hexagram: HexagramView(stage: stage, item: item, t: t)          // E: Scenes/Hexagram.swift
        case .ring: SkyRing(stage: stage, item: item, t: t)                   // E: Scenes/SkyRing.swift
        case .plate: PlateView(stage: stage, item: item, t: t)                // E: Scenes/Plate.swift
        case .paper: PaperView(stage: stage, item: item, t: t)                // E: Scenes/Paper.swift
        case .knot: KnotView(stage: stage, item: item, t: t)                  // E: Scenes/Knot.swift
        case .lights: LightsView(stage: stage, item: item, t: t)              // E: Scenes/Lights.swift
        case .mark: MarkCanvas(stage: stage, item: item, t: t)                // E: Scenes/MarkCanvas.swift
        case .giftWords: GiftWords(stage: stage, item: item, t: t)            // E: Scenes/GiftWords.swift (privacySensitive)
        case .spacer(let h): Color.clear.frame(height: h)
        // The main screen (home.js, 51d7779): shells until the leader draws them (ios-catch-up).
        case .homeCard: HomeCardView(stage: stage, item: item, t: t)          // Scenes/Home.swift
        case .cardName: CardNameView(item: item, t: t)
        case .homeLamp: HomeLampView(stage: stage, item: item, t: t)
        case .ask: AskEntryView(stage: stage, item: item, t: t)
        }
    }
}
