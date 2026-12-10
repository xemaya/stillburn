// The chrome (D; architecture.md 3.12, deviation menu-everywhere): the corner menu entry on every screen after the
// first run. S0 stub (S0 review D1, D2): CornerView, the `.corner` item, draws the Placeholder and opens the menu
// through `\.stageActions` until D writes it.

import SwiftUI
import StillburnFlow

struct CornerView: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.stageActions) private var actions

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
            .contentShape(Rectangle())
            .onTapGesture { actions.openMenu() }
    }
}
