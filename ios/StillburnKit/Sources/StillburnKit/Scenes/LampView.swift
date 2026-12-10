// LampView (E; architecture.md 3.12): the lamp's seven night dots (lamp.js lampView; the orb and the meta line are
// items of their own; map-look 3.8). S0 stub (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the
// Placeholder until E writes it.

import SwiftUI
import StillburnFlow

struct LampView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
