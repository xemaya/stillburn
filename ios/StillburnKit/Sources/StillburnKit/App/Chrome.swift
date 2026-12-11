// The chrome (D; architecture.md 3.12, deviations menu-everywhere and disclosure), drawn by StillburnRoot over the
// stage and outside it, so transcripts stay the web's:
// - the corner word that opens Privacy & help (`.corner`: mono 9.5, .2em, uppercase, pearl-dim, padding 12 x 14, at
//   least 44 tall; T + 6 down and 8 in from the box's right edge). The web places it on its resting screens as a stage
//   item (CornerView); after the first run the chrome draws the same word on every other screen (E12, doc 14 4.3), so
//   Erase everything and "someone to talk to tonight" are one tap away all evening (ChromeMenu);
// - the line that says no person is on the other side, drawn from `stage.disclosureAt` until `stage.disclosureEnd`
//   (her first answer after the raise), then faded out. Its wording is NativeWords' (`NATIVE.disclosure`), not yet
//   approved (Q13): NativeWords marks it, and `test.sh --ship` holds a store build until the product owner signs it off.
// Both lie under a sheet: they fade as one comes up, and are gone while it is open (the review of 2026-12-10, items 6
// and 11: the corner was drawn only where the web draws it, and the line lay over the Privacy & help sheet).

import SwiftUI
import StillburnRules
import StillburnFlow

/// The corner word's face: what the web's `.corner` item and the chrome's menu entry both draw.
struct CornerFace: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RoleText(text: text, role: .corner, color: Palette.pearlDim)
                .fixedSize()
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: text))
    }
}

struct CornerView: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.stageActions) private var actions

    var body: some View {
        if case .corner(let text) = item.content {
            CornerFace(text: text) { actions.openMenu() }
        }
    }
}

// native: menu-everywhere
/// The menu entry on every screen after the first run (E12), in the web's own word (keeping.js `KEEPING.entry`).
enum ChromeMenu {
    static let word: String = KEEPING.entry

    /// After the first run: main.js's first run ends with the first lamp, so the phone holds one, lit or closed. Erase
    /// everything empties the phone, and the next run is a first run again.
    static func ranOnce(_ phone: PhoneState) -> Bool {
        phone.lamp != nil || !(phone.past ?? []).isEmpty
    }

    /// The entry's opacity at `t`: the top screen's own fade, on a screen without the web's corner word (never two);
    /// nothing before the first run is done, and nothing under a sheet (openKeeping opens nothing over one).
    static func opacity(_ stage: Stage, ranOnce: Bool, t: StageMS) -> Double {
        guard ranOnce, let top = stage.screens.last, !top.items.contains(where: { $0.region.slot == .corner }) else { return 0 }
        return ScreenFade.opacity(enteredAt: top.enteredAt, leftAt: top.leftAt, t: t) * (1 - SheetFade.cover(stage.sheet, t: t))
    }
}

/// The chrome's menu entry, where StageBody puts the web's corner word; a tap opens Privacy & help (host.openMenu).
struct ChromeCorner: View {
    let stage: Stage
    let t: StageMS
    let ranOnce: Bool
    @Environment(\.metrics) private var m
    @Environment(\.stageActions) private var actions

    var body: some View {
        let k = ChromeMenu.opacity(stage, ranOnce: ranOnce, t: t)
        if k > 0 {
            CornerFace(text: ChromeMenu.word) { actions.openMenu() }
                .opacity(k)
                .allowsHitTesting(k > 0.01 && stage.sheet == nil && stage.screens.last?.leftAt == nil)
                .accessibilityHidden(k < 0.01)
                .frame(width: m.screenWidth - 8, alignment: .topTrailing)
                .padding(.top, m.top + 6)
                .frame(width: m.screenWidth, height: m.height, alignment: .topLeading)
                .offset(x: m.screenX)
                .frame(width: m.width, height: m.height, alignment: .topLeading)
        }
    }
}

/// The no-person line (deviation disclosure, map-requirements 2.3).
enum Disclosure {
    /// The line's words: NativeWords' entry (Q13). Kept as a name so an empty entry still draws nothing.
    static let words: String = NATIVE.disclosure

    /// Shown from `disclosureAt` until her first answer to a prompt opened after it (`disclosureEnd`, which the stage
    /// stamps), then faded out over `Tempo.dim`; never while a sheet is all the way up over it.
    static func shown(_ stage: Stage, t: StageMS) -> Bool {
        guard !words.isEmpty, let at = stage.disclosureAt, t >= at else { return false }
        if let end = stage.disclosureEnd, t >= end + Tempo.dim { return false }
        return SheetFade.cover(stage.sheet, t: t) < 1
    }

    /// At the foot of the main screen, not the top: there the top is the day's line, and the foot is the way in to
    /// asking, which the line is about. It stays where it was while it fades out on the screen she went on to.
    static func atFoot(_ stage: Stage) -> Bool {
        let s = stage.screens
        guard let top = s.last else { return false }
        if top.kind == .home { return true }
        if let end = stage.disclosureEnd, s.count >= 2, s[s.count - 2].kind == .home, top.enteredAt >= end { return true }
        return false
    }

    /// In over 1.1 s from the raise, out over `Tempo.dim` from the end, and out as a sheet comes up over it.
    static func opacity(_ stage: Stage, t: StageMS) -> Double {
        let rise = Transition.rise(from: stage.disclosureAt, t: t, ms: Tempo.fadeOn)
        let line = stage.disclosureEnd.map { min(rise, 1 - Transition.rise(from: $0, t: t, ms: Tempo.dim)) } ?? rise
        return line * (1 - SheetFade.cover(stage.sheet, t: t))
    }
}

/// The line at the top of the screen, under the corner word (on the main screen, at its foot): mono 9.5, pearl-dim,
/// centred, fading in over 1.1 s.
struct DisclosureLine: View {
    let stage: Stage
    let t: StageMS
    @Environment(\.metrics) private var m

    var body: some View {
        if Disclosure.shown(stage, t: t) {
            let foot = Disclosure.atFoot(stage)
            RoleText(text: Disclosure.words, role: .corner, color: Palette.pearlDim)
                .frame(width: m.column)
                .padding(.top, foot ? 0 : m.top + 6 + 44)
                .padding(.bottom, foot ? m.bottom + 10 : 0)
                .frame(width: m.width, height: foot ? m.height : nil, alignment: foot ? .bottom : .top)
                .opacity(Disclosure.opacity(stage, t: t))
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isStaticText)
        }
    }
}
