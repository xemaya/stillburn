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

// D: the sizes map-look 1.3 and 1.6 derive from the viewport. Every length on screen that follows the phone's size
// comes from here; fixed lengths stay where they are drawn.
extension Metrics {
    /// CSS `k vh`.
    public func vh(_ k: Double) -> Double { height * k / 100 }

    /// The screen box: at most 460 wide, centred (`.screen { max-width: 460px }`).
    public var screenWidth: Double { Swift.min(width, 460) }
    /// Its left edge.
    public var screenX: Double { (width - screenWidth) / 2 }
    /// The column inside it, 26 in from each side: 350 at W 402, 323 on the SE.
    public var column: Double { screenWidth - 52 }

    /// `.ring-wrap`: min(86vw, 380) square; small min(62vw, 250).
    public var ring: Double { Swift.min(vw(86), 380) }
    public var ringSmall: Double { Swift.min(vw(62), 250) }
    /// `.plate`: min(70vw, 330) wide, min(62vw, 270) on a short screen; small min(42vw, 190); 896:1200.
    public var plate: Double { compact ? Swift.min(vw(62), 270) : Swift.min(vw(70), 330) }
    public var plateSmall: Double { Swift.min(vw(42), 190) }
    public static let plateAspect: Double = 896.0 / 1200.0
    /// `canvas.mark`: min(60vw, 250) wide, 300:470.
    public var markWidth: Double { Swift.min(vw(60), 250) }
    public static let markAspect: Double = 300.0 / 470.0
}
