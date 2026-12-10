// ObjectsView (D; architecture.md 3.12): the four objects of the warm close, drawn from OBJECT_SVG (map-look 3.10).
// S0 stub (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until D writes it.

import SwiftUI
import StillburnFlow

struct ObjectsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
