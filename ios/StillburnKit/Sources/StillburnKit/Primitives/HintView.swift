// HintView (D; architecture.md 3.12, map-look 3.6): a hint at the foot of the screen (B + 26 up, across the box;
// StageBody places it). It shows at its time (`showAt`) over 1 s, then breathes to .35 and back every 3.4 s. Under
// Reduce Motion the breathing stops (map-look 4.4), and under Increase Contrast too, drawn at pearl .66 (Q31). A tap's
// hint ("Tap to go on") is a button to VoiceOver whose action goes on (design-native 6.6); other hints name a gesture
// whose own view carries the action (E, hold-a11y), and stay text.

import SwiftUI
import StillburnFlow

struct HintView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access
    @Environment(\.place) private var place

    var body: some View {
        if case .hint(let text) = item.content {
            // `.hint.inline` (a hint in the slot, the main screen's dust hint) shows from its `.on`, or its delay.
            let from = place.slot == .slot ? (item.flags[.on] ?? item.showAt) : (item.showAt ?? item.at)
            let face = RoleText(text: text, role: .hint, color: Palette.faint(access))
                .opacity(from.map { Self.opacity(showAt: $0, t: t, still: access.reduceMotion || access.increaseContrast) } ?? 0)
            if Self.goesOn(stage, text: text, sheet: place.sheet != nil) {
                face
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { ScreenView.goOn(stage, sheet: place.sheet != nil, t: stage.clock.now) }
            } else {
                face.accessibilityAddTraits(.isStaticText)
            }
        }
    }

    /// The hint is a tap's: this layer's open tap prompt shows these words (ui.js tap(): `hint(parent, text)`).
    static func goesOn(_ stage: Stage, text: String, sheet: Bool) -> Bool {
        guard let p = ScreenView.tapPrompt(stage, sheet: sheet), case .tap(let hint, _) = p.ask else { return false }
        return hint == text
    }

    /// `.hint.on`: `breathe` from the moment it is on (a running animation outranks the 1 s opacity transition, so the
    /// hint arrives at full strength); with the animation off, the transition: 0 -> 1 over 1 s.
    static func opacity(showAt: StageMS, t: StageMS, still: Bool) -> Double {
        guard t >= showAt else { return 0 }
        if still { return Transition.rise(from: showAt, t: t, ms: Tempo.hintOn) }
        return Transition.loop(start: showAt, t: t, period: Tempo.breathe, rest: 1, peak: 0.35)
    }
}
