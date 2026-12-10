// HintView (D; architecture.md 3.12, map-look 3.6): a hint at the foot of the screen (B + 26 up, across the box;
// StageBody places it). It shows at its time (`showAt`) over 1 s, then breathes to .35 and back every 3.4 s. Under
// Reduce Motion the breathing stops (map-look 4.4), and under Increase Contrast too, drawn at pearl .66 (Q31).

import SwiftUI
import StillburnFlow

struct HintView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access

    var body: some View {
        if case .hint(let text) = item.content {
            RoleText(text: text, role: .hint, color: Palette.faint(access))
                .opacity(Self.opacity(showAt: item.showAt ?? item.at, t: t, still: access.reduceMotion || access.increaseContrast))
                .accessibilityAddTraits(.isStaticText)
        }
    }

    /// `.hint.on`: `breathe` from the moment it is on (a running animation outranks the 1 s opacity transition, so the
    /// hint arrives at full strength); with the animation off, the transition: 0 -> 1 over 1 s.
    static func opacity(showAt: StageMS, t: StageMS, still: Bool) -> Double {
        guard t >= showAt else { return 0 }
        if still { return Transition.rise(from: showAt, t: t, ms: Tempo.hintOn) }
        return Transition.loop(start: showAt, t: t, period: Tempo.breathe, rest: 1, peak: 0.35)
    }
}
