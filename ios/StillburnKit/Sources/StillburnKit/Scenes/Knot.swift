// KnotView (E; architecture.md 3.12, map-look 3.15): a 240 pt knot of light that comes loose as she holds its heart
// (UntieAct: the hold's progress through ease-in-out). Answers `hold`.

import SwiftUI
import StillburnFlow

struct KnotView: View, GestureScene {
    static let gestures = ["hold"]

    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        let loose = UntieAct.loosened(item, t: t)
        return Canvas { ctx, size in UntieAct.draw(&ctx, size: size, t: loose) }
            .frame(width: UntieAct.side, height: UntieAct.side)
            .opacity(UntieAct.opacity(stage: stage, item: item, t: t))
            .contentShape(Rectangle())
            .holdGesture(stage: stage, item: item)
            .gestureAccess(stage: stage, item: item, t: t)
    }
}
