// Ground (E; architecture.md 2.2): the ground: map-look 1.1's radial gradient on night, under everything (map-look
// 1.7, layer 1). S0 stub (S0 review E1): StageFrame draws it in its place; it draws the flat night until E writes it.

import SwiftUI
import StillburnFlow

struct Ground: View {
    let stage: Stage
    let t: StageMS

    var body: some View {
        Palette.night.ignoresSafeArea()
    }
}
