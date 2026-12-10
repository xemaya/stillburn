// The lamp act (E; clearing.js lamp, map-look 3.15): an unlit orb at 1.4; one touch lights it (flicker) with a flare
// (r 60) at its centre; the act ends 1.4 s later.
//
// What the views read: the orb's content `.orb(.out)` (or the `out` flag), then `flicker` (or `lit`) from the touch.
// OrbView draws it at this scale on any screen without the night dots. The touch is the flow's: a tap prompt on the
// screen, or a hold of any length on the orb.

import Foundation

enum LampAct {
    /// clearing.js: `--s: 1.4`.
    static let scale = 1.4
    /// clearing.js: `wait(1400)` after the flare.
    static let after = 1400.0
}
