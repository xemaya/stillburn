// The chrome (D; architecture.md 3.12, deviations menu-everywhere and disclosure): the corner word that opens Privacy
// & help (`.corner`: mono 9.5, .2em, uppercase, pearl-dim, padding 12 x 14, at least 44 tall; StageBody puts it T + 6
// down and 8 in from the box's right edge), and the line that says no person is on the other side, drawn from
// `stage.disclosureAt` until `stage.disclosureEnd` (her first answer after the raise), then faded out. Its wording is NativeWords' (`NATIVE.disclosure`), not yet approved
// (Q13): NativeWords marks it, and `test.sh --ship` holds a store build until the product owner signs it off.

import SwiftUI
import StillburnRules
import StillburnFlow

struct CornerView: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.stageActions) private var actions

    var body: some View {
        if case .corner(let text) = item.content {
            Button { actions.openMenu() } label: {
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
}

/// The no-person line (deviation disclosure, map-requirements 2.3).
enum Disclosure {
    /// The line's words: NativeWords' entry (Q13). Kept as a name so an empty entry still draws nothing.
    static let words: String = NATIVE.disclosure

    /// Shown from `disclosureAt` until her first answer to a prompt opened after it (`disclosureEnd`, which the stage
    /// stamps), then faded out over `Tempo.dim`.
    static func shown(_ stage: Stage, t: StageMS) -> Bool {
        guard !words.isEmpty, let at = stage.disclosureAt, t >= at else { return false }
        guard let end = stage.disclosureEnd else { return true }
        return t < end + Tempo.dim
    }

    /// In over 1.1 s from the raise, out over `Tempo.dim` from the end.
    static func opacity(_ stage: Stage, t: StageMS) -> Double {
        let rise = Transition.rise(from: stage.disclosureAt, t: t, ms: Tempo.fadeOn)
        guard let end = stage.disclosureEnd else { return rise }
        return min(rise, 1 - Transition.rise(from: end, t: t, ms: Tempo.dim))
    }
}

/// The line at the top of the screen, under the corner word: mono 9.5, pearl-dim, centred, fading in over 1.1 s.
struct DisclosureLine: View {
    let stage: Stage
    let t: StageMS
    @Environment(\.metrics) private var m

    var body: some View {
        if Disclosure.shown(stage, t: t) {
            RoleText(text: Disclosure.words, role: .corner, color: Palette.pearlDim)
                .frame(width: m.column)
                .padding(.top, m.top + 6 + 44)
                .frame(width: m.width, alignment: .top)
                .opacity(Disclosure.opacity(stage, t: t))
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isStaticText)
        }
    }
}
