// The phone sizes the look is laid out for (D; architecture.md 3.12). S0 wrote the declared values: snapshots and
// Desk build sizes with them.

import Foundation

nonisolated public struct Metrics: Equatable, Sendable {
    public var width, height, top, bottom: Double

    public init(width: Double, height: Double, top: Double, bottom: Double) {
        self.width = width
        self.height = height
        self.top = top
        self.bottom = bottom
    }

    /// The web's short-screen rules: height <= 700.
    public var compact: Bool { height <= 700 }

    /// CSS `k vw`.
    public func vw(_ k: Double) -> Double { width * k / 100 }

    /// CSS `clamp(lo, k vw, hi)`.
    public func clamp(_ lo: Double, vw k: Double, _ hi: Double) -> Double { Swift.min(hi, Swift.max(lo, vw(k))) }

    public static let pro = Metrics(width: 402, height: 874, top: 62, bottom: 34)
    public static let se = Metrics(width: 375, height: 667, top: 20, bottom: 0)
    public static let max = Metrics(width: 440, height: 956, top: 62, bottom: 34)
}
