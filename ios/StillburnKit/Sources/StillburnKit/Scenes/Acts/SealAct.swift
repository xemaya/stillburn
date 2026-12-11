// The seal act (E; clearing.js seal, map-look 3.15): her line on the paper, the seal under it. She holds the seal
// .9 s (its ring fills); it flies onto the paper (.5 s, cubic-bezier(.4, 0, .2, 1), to .8 of its size); 480 ms after
// it leaves it stamps, with a cinnabar flare (r 70, 900 ms) at the paper's centre; 1.2 s after that the paper fades
// to .35.
//
// What the views read: the seal is the item right after the paper (the web's bare holder, `SealSpec.held`); the
// flight starts with a `fly` motion on the seal, or else as its hold completes (progress 1, prompt closed), as the web
// flies it at once. It runs from the seal's own frame to the paper's centre, both read from ItemBoundsKey by the
// flights layer (FX/Flights); on a stage without that layer PaperView draws it, starting `fallbackGap` plus half the
// seal's box below the paper's bottom edge. SealView hides. Its progress ring stays full until it stamps. The flow
// stamps it with `Stage.update` (`stamped`, which writes nothing), posts the `stampSeal` flare on the paper with it
// (the stamp's time: SealLook.stamp) and fades the paper with `fadeTo(0.35)`.

import Foundation
import StillburnFlow

enum SealAct {
    static let hold = 900.0
    static let flightMs = 500.0
    static let landed = 0.8
    /// PaperView's flight, on a stage without the flights layer: the S0 column's spacing between items.
    static let fallbackGap = 18.0

    static func paper(before seal: Item, stage: Stage) -> Item? {
        guard let p = SceneScreen.neighbour(stage, seal, -1), case .paper = p.content else { return nil }
        return p
    }

    static func seal(after paper: Item, stage: Stage) -> Item? {
        guard let s = SceneScreen.neighbour(stage, paper, 1), case .seal(let spec) = s.content, !spec.small, !spec.vow else {
            return nil
        }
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

    /// How far along the flight is: cubic-bezier(.4, 0, .2, 1) over .5 s.
    static func along(t: StageMS, from: StageMS) -> Double {
        Ease.bezier(0.4, 0, 0.2, 1, Since.k(t, from: from, ms: flightMs))
    }

    /// The seal's centre and scale, `t` into the flight from `from`, from its centre where it stands (`start`) to the
    /// paper's (`to`).
    static func flight(t: StageMS, from: StageMS, start: CGPoint, to: CGPoint) -> (centre: CGPoint, scale: Double) {
        let e = along(t: t, from: from)
        return (CGPoint(x: start.x + (to.x - start.x) * e, y: start.y + (to.y - start.y) * e), 1 + (landed - 1) * e)
    }

    /// PaperView's flight: the seal's distance below the paper's centre and its scale.
    static func flight(t: StageMS, from: StageMS, paperHeight: Double) -> (below: Double, scale: Double) {
        let start = paperHeight / 2 + fallbackGap + SealLook.box / 2
        let e = along(t: t, from: from)
        return (start * (1 - e), 1 + (landed - 1) * e)
    }
}
