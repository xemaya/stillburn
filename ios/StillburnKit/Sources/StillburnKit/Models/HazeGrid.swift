// The plate's haze (E; architecture.md 3.12): fx.js haze(), measured as the web measures it. Pure, Foundation only,
// unit-tested (ios/tools/vectors/haze.json holds the web's numbers).
//
// The web draws a veil at .93 with 140 soft clouds over it, and each stamp of the brush takes alpha away
// (destination-out, a radial gradient from .95 at the centre to 0 at the brush's edge). It measures by drawing the
// canvas into 24x32 pixels with the default low-quality (bilinear) filter, which reads the canvas at each cell's
// centre, and counts the cells whose alpha is below 90/255. So this grid keeps the alpha at the 768 cell centres.
// The clouds are random on the web; here they come from a seed, so the same plate is the same every time.

import Foundation
import StillburnRules

nonisolated public struct HazeGrid: Equatable, Sendable {
    public static let need = 0.55
    public static let columns = 24
    public static let rows = 32
    /// A cell is clear when its alpha, 0...255, is below this (fx.js `d[i] < 90`).
    public static let clearBelow = 90.0
    /// The veil's alpha (fx.js `rgba(205, 207, 205, 0.93)`).
    public static let veil = 0.93
    /// The brush's alpha at its centre.
    public static let centre = 0.95
    /// A stamp every .35 brush along the finger's path.
    public static let step = 0.35
    /// The share is measured on every sixth move, and when the finger lifts.
    public static let measureEvery = 6
    public static let cloudCount = 140

    /// One of the soft clouds on the veil: light (240,240,236 at .35) or dark (150,154,156 at .28), fading to nothing
    /// at its radius.
    nonisolated public struct Cloud: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var r: Double
        public var light: Bool
        public var alpha: Double { light ? 0.35 : 0.28 }
    }

    public let width: Double
    public let height: Double
    /// The brush's radius: max(26, a tenth of the width).
    public let brush: Double
    public let clouds: [Cloud]
    /// The alpha at each cell's centre, 0...1, row by row.
    public private(set) var alpha: [Double]
    /// Every stamp of the brush, in order, for drawing.
    public private(set) var stamps: [Point2] = []
    /// Cleared enough: the web fades the haze out over a second and goes on 900 ms later.
    public private(set) var finished = false
    private var last: Point2?
    private var moves = 0

    public init(width: Double, height: Double) { self.init(width: width, height: height, seed: 7) }

    /// A haze over a plate of `width` x `height` points; `seed` places the clouds (nil: a bare veil).
    public init(width: Double, height: Double, seed: UInt64?) {
        self.width = width
        self.height = height
        brush = max(26, width * 0.1)
        var clouds: [Cloud] = []
        if let seed {
            var rng = SeededRandom(seed: seed)
            for _ in 0..<Self.cloudCount {
                let x = rng.unit() * width
                let y = rng.unit() * height
                let r = 10 + rng.unit() * 60
                clouds.append(Cloud(x: x, y: y, r: r, light: rng.unit() < 0.5))
            }
        }
        self.clouds = clouds
        var a = [Double](repeating: Self.veil, count: Self.columns * Self.rows)
        for c in clouds {
            for j in 0..<Self.rows {
                for i in 0..<Self.columns {
                    let p = Self.centre(i, j, width, height)
                    let d = hypot(p.x - c.x, p.y - c.y)
                    guard d < c.r else { continue }
                    let s = c.alpha * (1 - d / c.r)
                    a[j * Self.columns + i] = s + a[j * Self.columns + i] * (1 - s)   // source-over
                }
            }
        }
        alpha = a
    }

    /// The centre of cell (i, j), in points.
    public static func centre(_ i: Int, _ j: Int, _ width: Double, _ height: Double) -> Point2 {
        Point2(x: (Double(i) + 0.5) * width / Double(columns), y: (Double(j) + 0.5) * height / Double(rows))
    }

    /// The share of cells that are clear.
    public var cleared: Double {
        let clear = alpha.reduce(0) { $0 + (($1 * 255).rounded() < Self.clearBelow ? 1 : 0) }
        return Double(clear) / Double(Self.columns * Self.rows)
    }

    public var pressed: Bool { last != nil }

    /// pointerdown: one stamp where the finger lands.
    public mutating func press(at p: Point2) {
        guard !finished else { return }
        last = p
        erase(p)
    }

    /// pointermove: stamps every .35 brush from where the finger was; measured on every sixth move. True once
    /// finished.
    @discardableResult public mutating func move(to p: Point2) -> Bool {
        guard !finished, let l = last else { return finished }
        let dist = hypot(p.x - l.x, p.y - l.y)
        let n = max(1, Int((dist / (brush * Self.step)).rounded(.up)))
        for i in 1...n {
            let k = Double(i) / Double(n)
            erase(Point2(x: l.x + (p.x - l.x) * k, y: l.y + (p.y - l.y) * k))
        }
        last = p
        moves += 1
        if moves % Self.measureEvery == 0 && cleared >= Self.need { finished = true }
        return finished
    }

    /// pointerup or pointercancel: measured once more. True once finished.
    @discardableResult public mutating func lift() -> Bool {
        last = nil
        if !finished && cleared >= Self.need { finished = true }
        return finished
    }

    /// A press where no finger is down, a move where one is.
    public mutating func wipe(at p: Point2) {
        if last == nil { press(at: p) } else { move(to: p) }
    }

    private mutating func erase(_ p: Point2) {
        stamps.append(p)
        let i0 = max(0, Int(((p.x - brush) / width * Double(Self.columns)).rounded(.down)))
        let i1 = min(Self.columns - 1, Int(((p.x + brush) / width * Double(Self.columns)).rounded(.up)))
        let j0 = max(0, Int(((p.y - brush) / height * Double(Self.rows)).rounded(.down)))
        let j1 = min(Self.rows - 1, Int(((p.y + brush) / height * Double(Self.rows)).rounded(.up)))
        guard i0 <= i1, j0 <= j1 else { return }
        for j in j0...j1 {
            for i in i0...i1 {
                let c = Self.centre(i, j, width, height)
                let d = hypot(c.x - p.x, c.y - p.y)
                guard d < brush else { continue }
                alpha[j * Self.columns + i] *= 1 - Self.centre * (1 - d / brush)   // destination-out
            }
        }
    }
}
