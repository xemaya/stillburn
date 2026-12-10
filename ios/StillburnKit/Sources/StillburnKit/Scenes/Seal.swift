// SealView (E; architecture.md 3.12): the seal and its hold ring, from SEAL (map-look 3.9). The stamping act is
// Scenes/Acts/SealAct.swift: two Seal.swift files cannot share a target (S0 review E4). S0 stub (S0 review D1, E1):
// ItemView calls it with (stage:item:t:); it draws the Placeholder until E writes it.

import SwiftUI
import StillburnFlow

struct SealView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        Placeholder(stage: stage, item: item, t: t)
    }
}
