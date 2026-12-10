// The sky ring's drag (E; architecture.md 3.12): fx.js ring().drag(), sample for sample. Pure, Foundation only,
// unit-tested against ios/tools/vectors/ring.json.
// The spin after release is not here (S0 review E6): RingSpin.plan(fromDeg:target:velocity:reduced:) in StillburnFlow
// (Stage/FX.swift) turns the release angle and this velocity into where the ring stops and how long it takes, so the
// flow (B) and SkyRing (E) use the same numbers. The ring's reply carries both: Reply.velocity(degPerMs:releaseDeg:).
//
// Angles are the finger's, round the ring's centre, as Math.atan2(dy, dx) gives them in degrees (y grows downwards);
// times are raw milliseconds (performance.now()), never stage time.

import Foundation

nonisolated public struct RingDrag: Equatable, Sendable {
    nonisolated struct Sample: Equatable, Sendable {
        var t: Double
        var r: Double
    }

    /// The ring's rotation in degrees (fx.js `rot`): where it was put, plus the finger's turning since.
    public private(set) var rotation: Double
    private var last: Double?
    private var samples: [Sample] = []

    public init() { self.init(rotation: 0) }

    /// A ring that stands at `rotation` (fx.js rotateTo(natal): RingSpin.angle(for: natal)).
    public init(rotation: Double) { self.rotation = rotation }

    /// A finger is on the ring.
    public var pressed: Bool { last != nil }

    /// pointerdown: the finger's angle and the time; the ring does not move yet.
    public mutating func press(angleDeg: Double, at ms: Double) {
        last = angleDeg
        samples = [Sample(t: ms, r: rotation)]
    }

    /// pointermove: the ring turns by the finger's turn, the short way round; the last eight samples are kept.
    /// A sample with no finger down presses.
    public mutating func sample(angleDeg: Double, at ms: Double) {
        guard let l = last else { return press(angleDeg: angleDeg, at: ms) }
        var d = angleDeg - l
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        last = angleDeg
        rotation += d
        samples.append(Sample(t: ms, r: rotation))
        if samples.count > 8 { samples.removeFirst() }
    }

    /// The speed fx.js reports for a release at `ms`: deg/ms between the oldest and newest samples of the last
    /// 120 ms (at least 16 ms apart); under .05 either way, or fewer than two samples, counts as .6.
    public func velocity(at ms: Double) -> Double {
        let recent = samples.filter { ms - $0.t < 120 }
        var v = 0.0
        if recent.count >= 2, let a = recent.first, let b = recent.last {
            v = (b.r - a.r) / max(16, b.t - a.t)
        }
        return abs(v) < 0.05 ? 0.6 : v
    }

    /// deg/ms over the last 120 ms before the newest sample; < .05 counts as .6.
    public var velocity: Double { velocity(at: samples.last?.t ?? 0) }

    /// pointerup: the speed as the web resolves it. The rotation stays where the finger left it.
    public mutating func release(at ms: Double) -> Double {
        let v = velocity(at: ms)
        last = nil
        return v
    }
}
