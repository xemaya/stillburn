// FieldsView (D; architecture.md 3.12): her words: the telling field and its starter (privacySensitive, E3). S0 stub
// (S0 review D1, E1): ItemView calls it with (stage:item:t:); it draws the Placeholder until D writes it.

import SwiftUI
import StillburnFlow

struct FieldsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
            .privacySensitive()
    }
}
