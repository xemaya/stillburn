// Tracing the mark (E; architecture.md 3.12): mark.js giveMark's tracing listener, rule for rule. Pure, Foundation
// only, unit-tested against ios/tools/vectors/trace.json.
//
// Her finger has to stay near the stroke and move down it a little at a time: a point counts while it is within 46
// of the stroke and within 70 of the light along it, and the light only goes forward. At .97 it is done and the
// whole stroke lights. The press counts as a point too. Points are in the mark's own units (300 x 470).

import Foundation
import StillburnRules

nonisolated public struct TraceModel: Equatable, Sendable {
    public static let near = 46.0
    public static let window = 70.0
    public static let finish = 0.97
    /// The mark's stroke (mark.js SPINE: x 150, from 26 to 448).
    public static let spine = [Point2(x: 150, y: 26), Point2(x: 150, y: 448)]

    public let path: [Point2]
    /// The stroke's length.
    public let length: Double
    /// How far down the stroke the light has come, 0...1.
    public private(set) var lit: Double = 0
    public private(set) var down = false
    public private(set) var done = false
    private let starts: [Double]

    public init(path: [Point2] = TraceModel.spine) {
        self.path = path.count >= 2 ? path : TraceModel.spine
        var s: [Double] = [0]
        for (a, b) in zip(self.path, self.path.dropFirst()) { s.append(s[s.count - 1] + hypot(b.x - a.x, b.y - a.y)) }
        starts = s
        length = s[s.count - 1]
    }

    /// pointerdown: the finger is down, and where it landed counts.
    @discardableResult public mutating func press(at p: Point2) -> Double {
        guard !done else { return lit }
        down = true
        return move(to: p)
    }

    /// pointerup or pointercancel.
    public mutating func release() { down = false }

    /// pointermove: the light comes forward to the finger if the finger is near enough. Returns the light.
    @discardableResult public mutating func move(to p: Point2) -> Double {
        guard down, !done else { return lit }
        let at = lit * length
        let (along, across) = locate(p, at: at)
        guard across <= Self.near, along >= at - Self.window, along <= at + Self.window else { return lit }
        lit = max(lit, min(1, along / length))
        if lit >= Self.finish {
            lit = 1
            done = true
        }
        return lit
    }

    /// The point of light, `lit` of the way down the stroke.
    public var point: Point2 {
        let s = lit * length
        let k = segment(at: s)
        let a = path[k], b = path[k + 1]
        let l = starts[k + 1] - starts[k]
        let f = l > 0 ? (s - starts[k]) / l : 0
        return Point2(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
    }

    /// The finger's position along the stroke and its distance across it, measured on the part of the stroke where
    /// the light is.
    private func locate(_ p: Point2, at s: Double) -> (along: Double, across: Double) {
        let k = segment(at: s)
        let a = path[k], b = path[k + 1]
        let l = starts[k + 1] - starts[k]
        guard l > 0 else { return (starts[k], hypot(p.x - a.x, p.y - a.y)) }
        let ux = (b.x - a.x) / l, uy = (b.y - a.y) / l
        let dx = p.x - a.x, dy = p.y - a.y
        return (starts[k] + dx * ux + dy * uy, abs(dx * uy - dy * ux))
    }

    /// The part of the stroke the light is on; at a corner, the part after it.
    private func segment(at s: Double) -> Int {
        var k = 0
        while k < path.count - 2 && s >= starts[k + 1] { k += 1 }
        return k
    }
}
