// PaperView (E; architecture.md 3.12): the paper that burns (map-look 3.15, 3.16). S0 stub (S0 review D1, E1):
// ItemView calls it with (stage:item:t:); it draws the Placeholder until E writes it.

import SwiftUI
import StillburnFlow

struct PaperView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
