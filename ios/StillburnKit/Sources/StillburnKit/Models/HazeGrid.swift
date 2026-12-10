// The plate's haze (E; architecture.md 3.12): 24x32 cells, a cell is clear when its alpha is below 90/255.
// Pure, Foundation only, unit-tested. S0 stub: declarations only.

import Foundation
import StillburnRules

public struct HazeGrid {
    public init(width: Double, height: Double) { fatalError("stream E") }
    public mutating func wipe(at p: Point2) { fatalError("stream E") }
    public var cleared: Double { fatalError("stream E") }
    public static let need = 0.55
    public var brush: Double { fatalError("stream E") }
}
