// Particles (E; architecture.md 2.2, 3.9): the effect layer, drawn additively (.plusLighter) above the screens and
// below the grain (map-look 1.7, layer 4). It takes new requests from `stage.fx.take(since:)` and finds each one's
// item in `frames`: every item's frame in this layer's space, by item id (ItemBoundsKey). S0 stub (S0 review E1):
// draws nothing until E writes it.

import SwiftUI
import StillburnFlow

struct Particles: View {
    let stage: Stage
    let t: StageMS
    let frames: [Int: CGRect]

    var body: some View {
        Color.clear
    }
}
