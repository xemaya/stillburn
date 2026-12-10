// A hold, plain or accumulating (E; architecture.md 3.12): ui.js hold(), frame for frame. Pure, Foundation only,
// unit-tested against ios/tools/vectors/hold.json.
//
// Times are raw milliseconds: a hold's length is never paced (ui.js takes `ms` as is; only `wait` is scaled). The web
// adds to what is held on each animation frame, so `tick(at:)` is the frame and `release(at:)` drops the time since
// the last one, as the web does. `progress(at:)` is the smooth value for drawing between frames.

import Foundation

nonisolated public struct HoldTracker: Equatable, Sendable {
    public let ms: Double
    public let accumulate: Bool
    /// What has been held, as of the last frame.
    public private(set) var held: Double = 0
    public private(set) var down = false
    public private(set) var complete = false
    /// Each press's length, raw ms, the last one up to the frame that completed it (Reply.held).
    public private(set) var presses: [Double] = []
    private var last: Double = 0
    private var pressedAt: Double = 0

    public init(ms: Double, accumulate: Bool) {
        self.ms = ms
        self.accumulate = accumulate
    }

    /// pointerdown. Ignored once complete.
    public mutating func press(at t: Double) {
        guard !complete else { return }
        down = true
        last = t
        pressedAt = t
    }

    /// The pace's holdsAreTaps (?fast): the press finishes the hold.
    public mutating func finishOnPress(at t: Double) {
        guard !complete else { return }
        complete = true
        down = false
        held = ms
        presses.append(0)
        _ = t
    }

    /// One animation frame at `t`: adds the time since the last frame; complete once `ms` is held. Returns the
    /// progress as the web reports it to onProgress.
    @discardableResult public mutating func tick(at t: Double) -> Double {
        if complete { return 1 }
        guard down else { return min(1, held / ms) }
        held += t - last
        last = t
        let p = min(1, held / ms)
        if p >= 1 {
            complete = true
            down = false
            presses.append(t - pressedAt)
        }
        return p
    }

    /// pointerup or pointercancel before the end: a plain hold starts again from nothing, an accumulating one keeps
    /// what was held.
    public mutating func release(at t: Double) {
        guard down, !complete else { return }
        down = false
        presses.append(t - pressedAt)
        if !accumulate { held = 0 }
    }

    /// How far along at `t`, 0...1, counting the time since the last frame while a finger is down.
    public func progress(at t: Double) -> Double {
        if complete { return 1 }
        return min(1, (held + (down ? max(0, t - last) : 0)) / ms)
    }
}
