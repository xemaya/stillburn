// The send-off (E; clearing.js sendoff, map-look 3.15): she drags the paper up; past 70 pt it flies away (2.4 s,
// cubic-bezier(.4, 0, .6, 1): up 60 % of the screen, to half its size, turned 4 deg, gone on `ease`); let go early and
// it snaps back at once. The act ends 2.2 s after it goes.
//
// What the views read: while the swipe is open, the drag as the item's progress (offset = -progress x 70; live, the
// finger itself); the flight from `away` (2.4 s) or a `fly` motion (its own duration), starting where the finger let go.

import Foundation
import StillburnFlow

enum SendoffAct {
    static let past = 70.0
    static let flightMs = 2400.0
    static let after = 2200.0

    struct Pose: Equatable {
        var dy = 0.0
        var scale = 1.0
        var degrees = 0.0
        var opacity = 1.0
    }

    /// When the paper flew off, and for how long.
    static func flight(_ item: Item, t: StageMS) -> (at: StageMS, ms: StageMS)? {
        if let run = MotionLook.last(item, t: t, where: { if case .fly = $0 { return true } else { return false } }) {
            return (run.at, run.ms)
        }
        if let at = item.flags[.away], at <= t { return (at, flightMs) }
        return nil
    }

    static func pose(stage: Stage, item: Item, t: StageMS, live: Double?, screenHeight: Double) -> Pose {
        var p = Pose()
        var held = live
        if held == nil, let pr = item.progress, pr.at <= t, let open = stage.prompt(for: item), case .swipe(_, let line) = open.ask {
            held = -min(1, max(0, pr.value)) * Double(line)
        }
        if let f = flight(item, t: t) {
            let k = Since.k(t, from: f.at, ms: f.ms)
            let e = Ease.bezier(0.4, 0, 0.6, 1, k)
            let d0 = min(held ?? -past, 0)
            p.dy = d0 + (-0.6 * screenHeight - d0) * e
            p.scale = 1 - 0.5 * e
            p.degrees = -4 * e
            p.opacity = 1 - Ease.css(k)
        } else if let held {
            p.dy = held
        }
        return p
    }
}
