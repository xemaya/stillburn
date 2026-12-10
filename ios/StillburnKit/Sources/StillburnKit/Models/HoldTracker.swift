// A hold, plain or accumulating (E; architecture.md 3.12). Pure, Foundation only, unit-tested.
// S0 stub: declarations only.

import Foundation

public struct HoldTracker {
    public init(ms: Double, accumulate: Bool) { fatalError("stream E") }
    public mutating func press(at t: Double) { fatalError("stream E") }
    public mutating func release(at t: Double) { fatalError("stream E") }
    public func progress(at t: Double) -> Double { fatalError("stream E") }
    public var complete: Bool { fatalError("stream E") }
}
