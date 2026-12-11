// The stage's frame (D; architecture.md 3.12, map-look 1.3, 1.7, 2, 4.2): the layers, the screens and their fades,
// the sheet. S0 moved it out of the dispatcher (S0 review D1) and wired E's layers in map-look 1.7's order (S0 review
// E1): Ground, Dust, the screens, Particles (drawn additively, given every item's frame), Grain at .06, then the sheet;
// behind them all, the mark's share sheet for a keep prompt (KeepShare).
//
// A screen is laid out as app.css lays out `.screen`: a box at most 460 wide, its padding by family (map-look 1.3),
// and a column of blocks with the family's gap between them plus each block's own CSS margin. A block is an item, or
// one of the two containers the web builds (`.slot`, `.below`) holding the items of that region. The corner word and
// the hint are absolute, as on the web. Live, a screen that scrolls on the web scrolls here; in a snapshot (ImageRenderer
// draws a ScrollView blank) it is laid out flat from its top.

import SwiftUI
import StillburnRules
import StillburnFlow

/// One frame of the stage at stage time `t`, bottom to top as map-look 1.7 stacks it.
struct StageFrame: View {
    let stage: Stage
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.drafts) private var injected
    @State private var own = Drafts()
    @State private var lastSheet: SheetStage?

    var body: some View {
        let drafts = injected ?? own
        ZStack(alignment: .topLeading) {
            Ground(stage: stage, t: t)                 // E: FX/Ground.swift
                .allowsHitTesting(false)
            Dust(stage: stage, t: t)                   // E: FX/Dust.swift, while dust is on
                .allowsHitTesting(false)
            ForEach(stage.screens) { s in
                ScreenView(stage: stage, screen: s, t: t)
                    .opacity(ScreenFade.opacity(enteredAt: s.enteredAt, leftAt: s.leftAt, t: t))
                    .allowsHitTesting(s.leftAt == nil && stage.sheet == nil)
                    .accessibilityHidden(s.leftAt != nil || stage.sheet != nil)
            }
        }
        .frame(width: m.width, height: m.height, alignment: .topLeading)
        .sceneFlights(stage: stage, t: t)          // E: FX/Flights.swift, the seal act's flight from the items' frames
        .overlayPreferenceValue(ItemBoundsKey.self) { bounds in
            GeometryReader { proxy in
                ZStack {
                    let frames = bounds.mapValues { proxy[$0] }
                    Particles(stage: stage, t: t, frames: frames)   // E: FX/Particles.swift
                        .blendMode(.plusLighter)
                    Petals(stage: stage, t: t, frames: frames)      // FX/Petals.swift, fx.js flowers
                    Grain(stage: stage, t: t)          // E: FX/Grain.swift
                        .opacity(0.06)
                }
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topLeading) { sheetLayer }
        .background { KeepShare(stage: stage) }
        .environment(\.drafts, drafts)
        .onChange(of: stage.sheet?.screen.id) { _, _ in
            // The sheet that went is kept while it fades from its stamp; one cleared with no stamp is let go.
            if let s = stage.sheet { lastSheet = s } else if lastSheet?.screen.leftAt == nil { lastSheet = nil }
        }
    }

    /// The sheet (map-look 2.9): over everything, fading in over .4 s; it fades out from its `leftAt`, which
    /// Stage.leaveSheet sets on the tap while the sheet still takes taps (the web's `in` class going), and closeSheet
    /// 400 ms later. A sheet cleared with no `leftAt` is not drawn at all (SheetFade).
    @ViewBuilder private var sheetLayer: some View {
        if let s = stage.sheet ?? lastSheet, let k = SheetFade.opacity(s, open: stage.sheet === s, t: t) {
            ScreenView(stage: stage, screen: s.screen, t: t, sheet: s.kind)
                .background(Palette.sheetGround)
                .opacity(k)
                .allowsHitTesting(stage.sheet === s)
                .accessibilityAddTraits(.isModal)
        }
    }
}

/// The sheet's opacity at `t` (map-look 2.9), or nil where it is not drawn. In over .4 s from `enteredAt`; out over .4 s
/// from `leftAt`, which Stage.leaveSheet stamps on the tap (the sheet still open, still taking taps) and closeSheet
/// keeps. A sheet that is no longer open is drawn only while it fades from that stamp: one taken away with none
/// (Stage.clear, on a restart or after Erase everything) is gone at once (the review of 2026-12-10, item 2: it stayed
/// on screen, opaque and deaf, over the new launch).
enum SheetFade {
    static func opacity(_ s: SheetStage, open: Bool, t: Double) -> Double? {
        if let left = s.screen.leftAt {
            guard t < left + Tempo.sheet else { return nil }
            return 1 - Transition.rise(from: left, t: t, ms: Tempo.sheet)
        }
        guard open else { return nil }
        return Transition.rise(from: s.screen.enteredAt, t: t, ms: Tempo.sheet)
    }

    /// How much the open sheet covers at `t`, 0...1: the chrome drawn above the stage fades by it (items 6, 11).
    static func cover(_ open: SheetStage?, t: Double) -> Double {
        open.flatMap { opacity($0, open: true, t: t) } ?? 0
    }
}

// MARK: - Families

/// How a screen lays out its column (map-look 1.3, app.css `.screen` and its variants).
struct Family: Equatable {
    /// Padding above and below the column, safe areas included.
    var top: Double
    var bottom: Double
    var gap: Double
    /// `justify-content: center` (else from the top).
    var centred: Bool
    /// `text-align: left; align-items: stretch` (help, notice, sheets); else centred across.
    var left: Bool
    /// Scrolls on the web (`.scroll`, `.sheet`).
    var scrolls: Bool

    /// The plate screen at its seal (opening.js: the slot's min-height 0, the column centred).
    static func sealed(_ s: Screen) -> Bool {
        s.kind == .plate && s.items.contains { if case .seal = $0.content { return true }; return false }
    }

    static func of(_ s: Screen, sheet: Sheet?, _ m: Metrics) -> Family {
        let below = m.bottom + 64
        if let sheet {
            if sheet == .mark { return Family(top: m.top + m.vh(7), bottom: m.bottom + 48, gap: 22, centred: true, left: false, scrolls: true) }
            let notice = sheet == .notice
            return Family(top: m.top + m.vh(7), bottom: m.bottom + 48, gap: notice ? 18 : 14, centred: false, left: true, scrolls: true)
        }
        switch s.kind {
        case .centred, .err: return Family(top: m.top + 28, bottom: below, gap: 26, centred: true, left: false, scrolls: false)
        case .top: return Family(top: m.top + m.vh(9), bottom: below, gap: 26, centred: false, left: false, scrolls: false)
        case .help: return Family(top: m.top + m.vh(9), bottom: below, gap: 18, centred: false, left: true, scrolls: false)
        case .night: return Family(top: m.top + m.vh(5), bottom: below, gap: 16, centred: false, left: false, scrolls: false)
        // opening.js: once the card has gone and the seal is there, `el.style.justifyContent = 'center'`.
        case .plate: return Family(top: m.top + m.vh(4), bottom: below, gap: 18, centred: sealed(s), left: false, scrolls: false)
        // `.home`: the screen's own padding above, 34 below, 12 apart, centred; the way in pushes itself to the foot.
        case .home: return Family(top: m.top + 28, bottom: m.bottom + 34, gap: 12, centred: true, left: false, scrolls: false)
        case .scroll:
            let gap: Double = s.tags.contains(.reading) ? 16 : s.tags.contains(.notice) ? 18 : 26
            return Family(top: m.top + m.vh(7), bottom: below, gap: gap, centred: false, left: s.tags.contains(.notice), scrolls: true)
        }
    }
}

/// Where an item is drawn, for the views whose look depends on it (the lamp room's voice, the sheet's title, the
/// notice's row). ScreenView sets it on every item.
struct Place: Equatable {
    var kind: ScreenKind = .centred
    var tags: [ScreenTag] = []
    var slot: Slot = .main
    var sheet: Sheet?
    var family = Family(top: 0, bottom: 0, gap: 26, centred: true, left: false, scrolls: false)

    var reading: Bool { tags.contains(.reading) }
    var notice: Bool { tags.contains(.notice) || sheet == .notice }
    /// The lamp room's slot: its voice is clamp(20, 5.3vw, 24) (`.slot.talk .voice`).
    var talk: Bool { kind == .night && slot == .slot }
}

struct PlaceKey: EnvironmentKey { static let defaultValue = Place() }

extension EnvironmentValues {
    var place: Place {
        get { self[PlaceKey.self] }
        set { self[PlaceKey.self] = newValue }
    }
}

// MARK: - Blocks

/// One entry of a screen's column: an item, or the slot or the below container with its items.
struct Bay: Identifiable {
    enum Holds { case item(Item), slot([Item]), below([Item]) }
    let id: String
    let kind: Holds
    /// Space above it: the family's gap (none for the first) plus its CSS margin-top and the previous block's
    /// margin-bottom.
    var above: Double

    /// The blocks of a screen at `t`, in the web's DOM order.
    static func of(_ s: Screen, _ f: Family, sheet: Sheet?) -> [Bay] {
        let flow = s.items.filter { $0.region.slot != .corner && !Self.absolute($0) && !Self.onRing($0, in: s) }
        let mains = flow.filter { $0.region.slot == .main }
        let slot = flow.filter { $0.region.slot == .slot }
        let below = flow.filter { $0.region.slot == .below }
        let hasSlot = s.kind == .night || s.kind == .plate || s.kind == .home || !slot.isEmpty
        let hasBelow = s.kind == .night || !below.isEmpty

        var raw: [Holds] = []
        let slotBlock: [Holds] = hasSlot ? [.slot(slot)] : []
        let mainBlocks: [Holds] = mains.map { .item($0) }
        if s.kind == .night {
            raw = mainBlocks + slotBlock
        } else if s.kind == .home {
            // `.home-words` comes after the card's name (home.js: el.append(card, name, words)).
            let k = mains.firstIndex { if case .cardName = $0.content { return true }; return false }.map { $0 + 1 } ?? mains.count
            raw = Array(mainBlocks[..<k]) + slotBlock + Array(mainBlocks[k...])
        } else {
            raw = slotBlock + mainBlocks
        }
        if hasBelow { raw.append(.below(below)) }

        var out: [Bay] = []
        var prev: Holds?
        for (i, k) in raw.enumerated() {
            let above = (i == 0 ? 0 : f.gap) + margins(k, after: prev, screen: s, sheet: sheet)
            let id: String
            switch k {
            case .item(let it): id = "i\(it.id)"
            case .slot: id = "slot"
            case .below: id = "below"
            }
            out.append(Bay(id: id, kind: k, above: above))
            prev = k
        }
        return out
    }

    /// Drawn over the ring, not in the column: the big lot on the sky screen. The web puts it in the ring's own box
    /// (`.ring-wrap > .ring-center > .hex`, reading.js turnSky), centred on it (ref 25-sky-lot).
    static func onRing(_ i: Item, in s: Screen) -> Bool {
        guard case .hexagram(let h) = i.content, h.large else { return false }
        return s.items.contains { if case .ring = $0.content { return true } else { return false } }
    }

    /// Positioned by the screen box, not the column: the hint (`.hint { position: absolute }`). A hint put in the
    /// slot is `.hint.inline`: in the flow, under the words (the main screen's dust hint).
    static func absolute(_ i: Item) -> Bool {
        if case .hint = i.content { return i.region.slot != .slot }
        return false
    }

    /// CSS margins: `.doors` 8, `.doors-note` 22, `.objects` 6, `.slot.talk` 6, a sheet's `h2` 18, the reading's last
    /// meta 6, and a sheet `h1`'s 4 below. The notice's row keeps its 6 inside the notice's rest (NoticeView).
    static func margins(_ k: Holds, after prev: Holds?, screen s: Screen, sheet: Sheet?) -> Double {
        var m = 0.0
        if case .item(let p) = prev, sheet != nil, case .title = p.content { m += 4 }
        switch k {
        case .slot: if s.kind == .night { m += 6 }
        case .below: break
        case .item(let it):
            switch it.content {
            case .doors: m += 8
            case .objects: m += 6
            case .note(_, let plain):
                if plain, case .item(let p) = prev, case .doors = p.content { m += 22 }
            case .heading: m += 18
            case .meta where s.kind == .home && prev == nil: m += 26   // the date, one line down, clear of the corner
            case .cardName: m += 2
            case .readingPart(.byChart): m += 6
            default: break
            }
        }
        return m
    }
}

// MARK: - The screen

struct ScreenView: View {
    let stage: Stage
    let screen: Screen
    let t: StageMS
    var sheet: Sheet? = nil

    @Environment(\.metrics) private var m
    @Environment(\.renderMode) private var mode
    @Environment(\.pageHeight) private var page
    /// The form she types into on this screen, in the screen's own space (live only), for the keyboard lift.
    @State private var form: FormBounds?

    var body: some View {
        let f = Family.of(screen, sheet: sheet, m)
        let blocks = Bay.of(screen, f, sheet: sheet)
        let lift = Self.lift(form: mode == .live ? form : nil, keyboard: Keyboard.height, height: m.height, top: m.top)
        ZStack(alignment: .topLeading) {
            // The ground, around and between the blocks: a tap there lowers the keyboard, and goes on (ui.js tap()).
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .global) { p in
                    Keyboard.dismiss()
                    DustTaps.knock(stage, global: p)   // home.js: a tap anywhere but a control knocks the card's dust
                    tap()
                }
            content(f, blocks)
                .coordinateSpace(name: FormBoundsKey.space)
                .offset(y: -lift)
                .animation(mode == .live ? .easeOut(duration: 0.25) : nil, value: lift)
                .onPreferenceChange(FormBoundsKey.self) { b in form = b }
            overlays(f)
        }
        .frame(width: m.screenWidth, height: m.height, alignment: .topLeading)
        .offset(x: m.screenX)
        .frame(width: m.width, height: mode == .snapshot ? max(m.height, page ?? 0) : m.height, alignment: .topLeading)
        .clipped()
        // VoiceOver: the screen's default action goes on (design-native 6.6), as the hint's own does (HintView).
        .accessibilityElement(children: .contain)
        .magicTap { Self.goOn(stage, sheet: sheet != nil, t: stage.clock.now) }
    }

    /// How far the column rises while the keyboard is up: the form's foot (the field and what follows it, the telling
    /// screen's note and Give) 16 above the keyboard, but never so far that the field's top passes the screen's top
    /// inset. The web's page scrolls the focused field into view, and she scrolls on to Give; here the screen keeps its
    /// layout and lifts (the review of 2026-12-10, item 3: lifting the field alone left Give under the keyboard).
    static func lift(form: FormBounds?, keyboard: Double, height: Double, top: Double) -> Double {
        guard let f = form, keyboard > 0 else { return 0 }
        let need = f.bottom + 16 - (height - keyboard)
        return max(0, f.top.isFinite ? min(need, f.top - top) : need)
    }

    /// The items the keyboard must leave in sight: the first field she types into and every block after it on the
    /// screen (asking.js `el.append(ta, note, give)`); none on a screen without one.
    static func form(_ items: [Item]) -> Set<Int> {
        guard let first = items.firstIndex(where: { typed($0.content) }) else { return [] }
        return Set(items[first...].filter { $0.region.slot != .corner && !Bay.absolute($0) }.map(\.id))
    }

    // The column, inside the family's padding: centred or from the top. Live, a screen that scrolls on the web, or
    // whose column runs past the screen, scrolls; in a snapshot it is drawn flat from its top.
    @ViewBuilder private func content(_ f: Family, _ blocks: [Bay]) -> some View {
        let col = column(f, blocks)
            .frame(width: m.column, alignment: f.left ? .leading : .center)
            .padding(.top, f.top)
            .padding(.bottom, f.bottom)
            .frame(width: m.screenWidth)
        if mode == .live && f.scrolls {
            ScrollView(.vertical, showsIndicators: false) {
                col.frame(minHeight: m.height, alignment: f.centred ? .center : .top)
                    .contentShape(Rectangle())
                    .onTapGesture { tap() }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: m.screenWidth, height: m.height)
        } else {
            // A tap on the words goes on too (ui.js tap(): any pointerup on the screen but a control's): the gesture is
            // the column's, an ancestor of the words, while a tap prompt is open; controls keep their own taps first. Off
            // otherwise, so it never stands between her finger and a field. Empty ground is the catcher's, behind.
            col.frame(width: m.screenWidth, height: m.height, alignment: f.centred ? .center : .top)
                .gesture(TapGesture().onEnded { tap() }, including: Self.tapPrompt(stage, sheet: sheet != nil) == nil ? .subviews : .all)
        }
    }

    static func pushedDown(_ b: Bay) -> Bool {
        if case .item(let it) = b.kind, case .ask = it.content { return true }
        return false
    }

    private func column(_ f: Family, _ blocks: [Bay]) -> some View {
        VStack(alignment: f.left ? .leading : .center, spacing: 0) {
            ForEach(blocks) { b in
                // `.ask { margin-top: auto }`: on the main screen the way in takes the free space above it.
                if Self.pushedDown(b) { Spacer(minLength: 0) }
                block(b, f)
                    .padding(.top, b.above)
            }
        }
        .animation(mode == .live ? .easeOut(duration: 0.3) : nil, value: blocks.map(\.id))   // Q38: removals reflow
    }

    @ViewBuilder private func block(_ b: Bay, _ f: Family) -> some View {
        switch b.kind {
        case .item(let it):
            if case .ring = it.content {
                itemView(it, f)
                    .overlay {
                        ForEach(screen.items.filter { Bay.onRing($0, in: screen) }) { lot in itemView(lot, f) }
                    }
            } else {
                itemView(it, f)
            }
        case .slot(let items) where screen.kind == .home:
            // `.home-words`: min 4.8em (76.8), its content from the top, 10 apart; an inline hint 1.4em below.
            VStack(spacing: 10) {
                ForEach(items) { it in
                    if case .hint = it.content { itemView(it, f).padding(.top, 14.7) } else { itemView(it, f) }
                }
            }
            .frame(width: m.column, alignment: .top)
            .frame(minHeight: 76.8, alignment: .top)
        case .slot(let items):
            // `.slot`: min 7.4em (118.4), `.slot.talk` 6.6em (105.6); its content sits at its bottom, 8 apart.
            VStack(spacing: 8) {
                ForEach(items) { it in itemView(it, f) }
            }
            .frame(width: m.column)
            .frame(minHeight: Family.sealed(screen) ? 0 : screen.kind == .night ? 105.6 : 118.4, alignment: .bottom)
        case .below(let items):
            // `.below`: min 176, its content from the top, centred across, no gap (lamp.js puts one thing there at a
            // time: the answers, Yes / No, or the gift box, whose own parts are 12 apart).
            VStack(spacing: 0) {
                ForEach(items) { it in itemView(it, f) }
            }
            .frame(width: m.column, alignment: .top)
            .frame(minHeight: 176, alignment: .top)
        }
    }

    private func itemView(_ it: Item, _ f: Family) -> some View {
        let p = Place(kind: screen.kind, tags: screen.tags, slot: it.region.slot, sheet: sheet, family: f)
        let look = ItemLook.of(it, place: p, t: t)
        return ItemView(stage: stage, item: it, t: t)
            .environment(\.place, p)
            .background {
                if mode == .live, Self.form(screen.items).contains(it.id) {
                    GeometryReader { g in
                        let r = g.frame(in: .named(FormBoundsKey.space))
                        Color.clear.preference(key: FormBoundsKey.self,
                                               value: FormBounds(top: Self.typed(it.content) ? Double(r.minY) : .infinity, bottom: Double(r.maxY)))
                    }
                }
            }
            .frame(maxWidth: stretches(it, p) || centredOnNotice(it, p) ? .infinity : nil,
                   alignment: f.left && !centredOnNotice(it, p) ? .leading : .center)
            .opacity(look.opacity)
            .offset(y: look.rise)
            .allowsHitTesting(look.opacity > 0.01 && it.fade == nil)
            .accessibilityHidden(look.opacity < 0.01)
    }

    /// The notice's meta and voice stay centred on a page otherwise at the left (`.notice > .meta, .voice`).
    private func centredOnNotice(_ it: Item, _ p: Place) -> Bool {
        guard p.notice else { return false }
        switch it.content {
        case .meta, .voice: return true
        default: return false
        }
    }

    /// `align-items: stretch` on the left-aligned families, except the meta and voice of the notice (centred), buttons
    /// marked `.left` and the help page's link to every country's lines (their own width).
    private func stretches(_ it: Item, _ p: Place) -> Bool {
        guard p.family.left else { return false }
        switch it.content {
        case .meta, .voice: return !p.notice
        case .buttons(let g): return !g.buttons.allSatisfy(\.left)
        case .helpMore: return false     // `.help a.more { align-self: flex-start }`
        default: return true
        }
    }

    /// An item she types into: the column lifts over the keyboard to keep it, and what follows it, in sight.
    static func typed(_ c: Content) -> Bool {
        switch c {
        case .field, .giftBox: return true
        default: return false
        }
    }

    // The corner word (top T + 6, 8 in from the screen box's right edge, map-look 1.6) and the hint (B + 26 above the
    // bottom, across the box).
    @ViewBuilder private func overlays(_ f: Family) -> some View {
        ForEach(screen.items.filter { $0.region.slot == .corner }) { it in
            ItemView(stage: stage, item: it, t: t)
                .environment(\.place, Place(kind: screen.kind, tags: screen.tags, slot: .corner, sheet: sheet, family: f))
                .frame(width: m.screenWidth - 8, alignment: .topTrailing)
                .padding(.top, m.top + 6)
                .opacity(it.fade.map { 1 - Ease.css((t - $0.at) / max($0.ms, 1)) } ?? 1)
        }
        ForEach(screen.items.filter(Bay.absolute)) { it in
            ItemView(stage: stage, item: it, t: t)
                .environment(\.place, Place(kind: screen.kind, tags: screen.tags, slot: it.region.slot, sheet: sheet, family: f))
                .frame(width: m.screenWidth, height: m.height - m.bottom - 26, alignment: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// ui.js tap(): a tap anywhere but on a control, once the prompt has armed.
    private func tap() {
        Self.goOn(stage, sheet: sheet != nil, t: t)
    }

    /// The open tap prompt of this layer (the sheet's, or the screens'), if any.
    static func tapPrompt(_ stage: Stage, sheet: Bool) -> Prompt? {
        stage.prompts.last { p in
            if case .tap = p.ask { return p.sheet == sheet }
            return false
        }
    }

    /// Answers this layer's tap prompt, once it has armed (a tap on the screen, the hint's VoiceOver action, magic tap).
    static func goOn(_ stage: Stage, sheet: Bool, t: StageMS) {
        guard let p = tapPrompt(stage, sheet: sheet), t >= p.armAt else { return }
        stage.answer(p.id, .tap)
    }
}

/// A live form's extent, for the keyboard lift: the top of its field, the foot of its last block.
struct FormBounds: Equatable {
    var top: Double
    var bottom: Double
}

/// The form's blocks report here: the field its top and foot, the blocks after it their foot (top: infinity).
struct FormBoundsKey: PreferenceKey {
    static let space = "stillburn.screen"
    static var defaultValue: FormBounds? { nil }
    static func reduce(value: inout FormBounds?, nextValue: () -> FormBounds?) {
        guard let n = nextValue() else { return }
        value = value.map { FormBounds(top: min($0.top, n.top), bottom: max($0.bottom, n.bottom)) } ?? n
    }
}

// MARK: - How an item comes and goes

/// An item's opacity and rise at `t`: the web's `.fade` -> `.on` (1.1 s), the reading's parts (1 s, 6 pt up), and
/// `vanish` (its own ms, CSS `ease`). Voices, hints and E's scenes draw their own arrival.
struct ItemLook: Equatable {
    var opacity: Double
    var rise: Double

    static func of(_ it: Item, place: Place, t: StageMS) -> ItemLook {
        var look = ItemLook(opacity: 1, rise: 0)
        if place.reading {
            let k = Transition.rise(from: it.flags[.on], t: t, ms: Tempo.part)
            look = ItemLook(opacity: k, rise: Tempo.partRise * (1 - k))
        } else if it.fades || Self.fades(it.content) {
            look.opacity = Transition.rise(from: it.flags[.on], t: t, ms: Tempo.fadeOn)
        }
        if let f = it.fade { look.opacity *= 1 - Ease.css((t - f.at) / max(f.ms, 1)) }
        return look
    }

    /// The contents the web always creates with `.fade` and shows with `.on`. Buttons, notes and metas are `.fade` on
    /// some screens and not on others: the script says so with `Item.fades` (`Stage.add(_:_:before:fades:)`).
    static func fades(_ c: Content) -> Bool {
        switch c {
        case .doors, .cards, .objects, .dates, .notice, .noticeRest, .packs, .guardianName, .caption, .giftBox, .ask: return true
        case .giftWords(_, let vow): return vow     // the vow night's `div.giftwords.fade`
        default: return false
        }
    }
}

// MARK: - Page height

/// A snapshot's page, taller than the phone (the web's full-page captures): a screen is clipped to it instead of to
/// the phone, so a scroll screen laid flat from its top shows whole. Nil everywhere else, and ignored live.
public struct PageHeightKey: EnvironmentKey { public static let defaultValue: Double? = nil }

extension EnvironmentValues {
    public var pageHeight: Double? {
        get { self[PageHeightKey.self] }
        set { self[PageHeightKey.self] = newValue }
    }
}

// MARK: - Parts of an item

/// Where a part of an item is drawn, by "<item id>.<part>": the notice rest's ticks, links, row and foot, which the web
/// lays out as elements of their own. The snapshot checks judge each against its own web box.
nonisolated public struct PartBoundsKey: PreferenceKey {
    public static var defaultValue: [String: Anchor<CGRect>] { [:] }
    public static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Publishes this view's frame as part `name` of item `item` (PartBoundsKey).
    func part(_ item: Int, _ name: String) -> some View {
        anchorPreference(key: PartBoundsKey.self, value: .bounds) { ["\(item).\(name)": $0] }
    }
}

// MARK: - Drafts

/// What she has typed, ticked, set or lifted and not yet given, by item id. A view's own state, never stored and
/// never sent; a new stage starts empty. Snapshots fill it to show a field mid-word or an object lifted.
@Observable public final class Drafts {
    public var text: [Int: String] = [:]
    public var ticks: [Int: Set<Int>] = [:]
    public var dates: [Int: DateParts] = [:]
    public var lifted: [Int: Int] = [:]
    public var firstLift: [Int: (index: Int, at: StageMS)] = [:]

    public init() {}
}

/// The three date fields; nil until set.
public struct DateParts: Equatable, Sendable {
    public var month: Int?
    public var day: Int?
    public var year: Int?
    public init(month: Int? = nil, day: Int? = nil, year: Int? = nil) { self.month = month; self.day = day; self.year = year }

    /// The day, if it is a real one (no 31 February).
    public var key: DayKey? {
        guard let y = year, let m = month, let d = day else { return nil }
        return DayKey(y: y, m: m, d: d)
    }
}

public struct DraftsKey: EnvironmentKey { public static let defaultValue: Drafts? = nil }

extension EnvironmentValues {
    /// The drafts the stage's views share. Unset, StageFrame keeps its own.
    public var drafts: Drafts? {
        get { self[DraftsKey.self] }
        set { self[DraftsKey.self] = newValue }
    }
}
