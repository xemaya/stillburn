// SayView (D; architecture.md 3.12): say(): p.voice and its sentences, balanced (map-look 3.4; BalancedText beside
// it). S0 stub (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until D writes
// it.

import SwiftUI
import StillburnFlow

struct SayView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
