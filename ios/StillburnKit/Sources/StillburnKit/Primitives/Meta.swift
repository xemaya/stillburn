// MetaView (D; architecture.md 3.12): the plain lines: meta, note, title, anchor, the matter line, the big date,
// caption, rule, the guardian's name and its Devanagari (map-look 3.3, 3.5). S0 stub (S0 review D1, E1): ItemView
// calls it with (stage:item:t:); it draws the Placeholder until D writes it.

import SwiftUI
import StillburnFlow

struct MetaView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
