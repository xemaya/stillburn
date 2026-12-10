// The sky ring's drag (E; architecture.md 3.12). Pure, Foundation only, unit-tested. S0 stub: declarations only.
// The spin after release is not here (S0 review E6): RingSpin.plan(fromDeg:target:velocity:reduced:) in StillburnFlow
// (Stage/FX.swift) turns the release angle and this velocity into where the ring stops and how long it takes, so the
// flow (B) and SkyRing (E) use the same numbers. The ring's reply carries both: Reply.velocity(degPerMs:releaseDeg:).

import Foundation

public struct RingDrag {
    public init() { fatalError("stream E") }
    public mutating func sample(angleDeg: Double, at ms: Double) { fatalError("stream E") }
    /// deg/ms over the last 120 ms; < .05 counts as .6.
    public var velocity: Double { fatalError("stream E") }
}
