// Grain (E; architecture.md 2.2): the grain tile over the whole screen; StageFrame applies the .06 (map-look 1.7,
// layer 5). S0 stub (S0 review E1): StageFrame draws it in its place; it draws nothing until E writes it.

import SwiftUI
import StillburnFlow

struct Grain: View {
    let stage: Stage
    let t: StageMS

    var body: some View {
        Color.clear
    }
}
