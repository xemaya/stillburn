// Dust (E; architecture.md 2.2): the 46 dust motes, while dust is on (FXRequest.dust; map-look 1.7, layer 2). S0 stub
// (S0 review E1): StageFrame draws it in its place; it draws nothing until E writes it.

import SwiftUI
import StillburnFlow

struct Dust: View {
    let stage: Stage
    let t: StageMS

    var body: some View {
        Color.clear
    }
}
