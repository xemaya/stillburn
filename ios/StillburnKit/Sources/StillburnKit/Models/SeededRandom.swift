// A small seeded generator (E): the particles, the dust, the haze's clouds and the lights draw from it, so a frame is
// the same every time it is drawn (architecture.md 9.6: particles are deterministic with a seed). SplitMix64.

import Foundation

nonisolated public struct SeededRandom: RandomNumberGenerator, Equatable, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0 ..< 1, as Math.random() gives.
    public mutating func unit() -> Double { Double(next() >> 11) * 0x1.0p-53 }

    /// lo ..< hi.
    public mutating func between(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }

    /// A seed for one thing among many, from a base seed and a number (a post's serial, an item's id).
    public static func mix(_ seed: UInt64, _ n: Int) -> UInt64 {
        var r = SeededRandom(seed: seed ^ (UInt64(bitPattern: Int64(n)) &* 0xD6E8_FEB8_6659_FD93))
        return r.next()
    }
}
