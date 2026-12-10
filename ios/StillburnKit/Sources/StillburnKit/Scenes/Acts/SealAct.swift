// The seal act (E; clearing.js seal, map-look 3.15): her line on the paper, the seal under it. She holds the seal
// .9 s (its ring fills); it flies onto the paper (.5 s, cubic-bezier(.4, 0, .2, 1), to .8 of its size); 480 ms later
// it stamps, with a cinnabar flare (r 70, 900 ms) at the paper's centre; 1.2 s after that the paper fades to .35.
//
// What the views read: the seal is the item right after the paper (the web's holder), so it starts 18 pt (the
// column's spacing) plus half its 134 pt box below the paper's bottom edge; the flight starts with a `fly` motion on
// the seal, or else as its hold completes (progress 1, prompt closed), as the web flies it at once. PaperView draws the
// flying seal; SealView hides. The flow sets `stamped` on the seal, posts the flare on the paper and fades the paper
// with `fadeTo(0.35)`.

import Foundation
import StillburnFlow

enum SealAct {
    static let hold = 900.0
    static let flightMs = 500.0
    static let landed = 0.8
    /// ScreenView's spacing between items.
    static let spacing = 18.0

    static func paper(before seal: Item, stage: Stage) -> Item? {
        guard let p = SceneScreen.neighbour(stage, seal, -1), case .paper = p.content else { return nil }
        return p
    }

    static func seal(after paper: Item, stage: Stage) -> Item? {
        guard let s = SceneScreen.neighbour(stage, paper, 1), case .seal(let spec) = s.content, !spec.small else { return nil }
        return s
    }

    /// When the seal left for the paper, if it has.
    static func flightStart(seal: Item, stage: Stage, t: StageMS) -> StageMS? {
        guard paper(before: seal, stage: stage) != nil else { return nil }
        if let run = MotionLook.last(seal, t: t, where: { if case .fly = $0 { return true } else { return false } }) {
            return run.at
        }
        guard let p = seal.progress, p.value >= 1, p.at <= t, stage.prompt(for: seal) == nil else { return nil }
        return p.at
    }

    /// The seal's distance below the paper's centre and its scale, `t` into the flight from `from`.
    static func flight(t: StageMS, from: StageMS, paperHeight: Double) -> (below: Double, scale: Double) {
        let start = paperHeight / 2 + spacing + SealLook.box / 2
        let e = Ease.bezier(0.4, 0, 0.2, 1, Since.k(t, from: from, ms: flightMs))
        return (start * (1 - e), 1 + (landed - 1) * e)
    }
}
