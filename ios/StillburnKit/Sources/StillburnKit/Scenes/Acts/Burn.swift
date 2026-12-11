// The burn (E; clearing.js burn, map-look 3.17): her words on the paper burn from the bottom up while she holds
// (2800 ms, accumulating; half on a later night), embers rising from the burning edge every 45 ms; burned through, the
// paper is gone 900 ms later.
//
// What the views read: the paper's progress (the hold's, put on the item by the stage) clips the paper from the
// bottom (app.css clip-path inset(0 0 burn% 0)); the flow posts `.embers(item:count:)` at the edge as it burns, and
// removes the paper. The particle layer finds the edge from the progress.

import Foundation
import StillburnFlow

enum BurnAct {
    /// clearing.js: 2800 ms (x k).
    static let ms = 2800.0

    /// How much of the paper has burned at `t`: the hold's progress while the burn is open (it only rises while she
    /// holds), all of it once the hold is done. A swipe's progress on the same paper is not a burn.
    static func burned(_ item: Item, stage: Stage, t: StageMS) -> Double {
        guard let p = item.progress, p.at <= t else { return 0 }
        if let open = stage.prompt(for: item) {
            if case .hold = open.ask { return min(1, max(0, p.value)) }
            return 0
        }
        return p.value >= 1 ? 1 : 0
    }

    /// The burn level when an ember was posted at `at`: the progress as it stands live (embers are taken as they come);
    /// replayed, the progress at the time, worked back from the latest value at the hold's rate.
    static func level(item: Item, stage: Stage, at: StageMS, now: StageMS, live: Bool) -> Double {
        guard let p = item.progress else { return 0 }
        if live || p.at <= at { return min(1, max(0, p.value)) }
        var holdMs = ms
        if let open = stage.prompt(for: item), case .hold(_, let m, _) = open.ask { holdMs = m }
        return min(1, max(0, p.value - (p.at - at) * stage.clock.pace.factor / holdMs))
    }
}
