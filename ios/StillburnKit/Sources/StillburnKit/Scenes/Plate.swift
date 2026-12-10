// PlateView (E; architecture.md 3.12): the guardian's plate, the haze and the eyes (HazeGrid, EyesModel; map-look
// 3.17). S0 stub (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until E writes
// it.

import SwiftUI
import StillburnFlow

struct PlateView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
