// Opening the guardian's eyes (E; architecture.md 3.12): opening.js inviteGuardian, where a touch opens whichever
// unopened eye is nearest, if it is within 64 pt, so the two never compete for one finger. Pure, Foundation only,
// unit-tested (ios/tools/vectors/eyes.json holds the web's numbers).

import Foundation
import StillburnRules

nonisolated public struct EyesModel: Equatable, Sendable {
    /// opening.js: `if (bestD <= 64) open(best)`.
    public static let within = 64.0
    /// The close-up the eyes are touched in (opening.js `zoom`).
    public static let zoom = 2.8

    /// Each eye's centre, in the points the touches come in.
    public let points: [Point2]
    public private(set) var opened: [Int] = []

    public init(points: [Point2]) { self.points = points }

    /// A touch at `p`: the nearest unopened eye within 64 pt opens and its index is returned; nil if none is near.
    /// On a tie the first eye wins, as the web's strict `<` does.
    public mutating func tap(_ p: Point2) -> Int? {
        var best: Int?
        var bestD = Double.infinity
        for (i, q) in points.enumerated() where !opened.contains(i) {
            let d = hypot(q.x - p.x, q.y - p.y)
            if d < bestD {
                bestD = d
                best = i
            }
        }
        guard let b = best, bestD <= Self.within else { return nil }
        opened.append(b)
        return b
    }

    /// An eye opened by itself (assistive technology: each eye is a button). False if it was open already.
    @discardableResult public mutating func open(_ i: Int) -> Bool {
        guard points.indices.contains(i), !opened.contains(i) else { return false }
        opened.append(i)
        return true
    }

    public var done: Bool { opened.count == points.count }

    /// Where an eye sits once the plate is scaled about the face (opening.js): the face is the eyes' midpoint, and
    /// each eye moves away from it by the zoom. In the plate's percent.
    public static func zoomed(_ eyes: [Point2], zoom: Double = EyesModel.zoom) -> [Point2] {
        let face = face(of: eyes)
        return eyes.map { Point2(x: face.x + ($0.x - face.x) * zoom, y: face.y + ($0.y - face.y) * zoom) }
    }

    /// The eyes' midpoint (the first two), the close-up's transform-origin.
    public static func face(of eyes: [Point2]) -> Point2 {
        guard eyes.count >= 2 else { return eyes.first ?? Point2(x: 50, y: 50) }
        return Point2(x: (eyes[0].x + eyes[1].x) / 2, y: (eyes[0].y + eyes[1].y) / 2)
    }
}
