// LinksView (D; architecture.md 3.12): plain links; each opens with `\.stageActions.open` (S0 review D2; map-look
// 3.20). Not named Links: StillburnFlow's protocol has that name (S0 review D5). S0 stub (S0 review D1, E1): ItemView
// calls it with (stage:item:t:); it draws the Placeholder until D writes it.

import SwiftUI
import StillburnFlow

struct LinksView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
