// GiftWords (E; architecture.md 3.12): her gift words before they turn to light (privacySensitive, E3; map-look
// 3.19). S0 stub (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until E writes
// it.

import SwiftUI
import StillburnFlow

struct GiftWords: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
            .privacySensitive()
    }
}
