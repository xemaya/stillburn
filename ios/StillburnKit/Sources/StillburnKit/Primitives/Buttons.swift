// ButtonsView (D; architecture.md 3.12): a row of buttons, quiet and left variants (map-look 3.1). S0 stub (S0 review
// D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until D writes it.

import SwiftUI
import StillburnFlow

struct ButtonsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
