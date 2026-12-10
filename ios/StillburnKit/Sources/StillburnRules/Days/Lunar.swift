// The Chinese calendar, from the bundled month table (A; architecture.md 3.3). S0 stub: declarations only.

import Foundation

public struct LunarDate: Equatable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let leap: Bool
    public init(year: Int, month: Int, day: Int, leap: Bool) { self.year = year; self.month = month; self.day = day; self.leap = leap }
}

public enum Lunar {
    /// The only door to the Chinese calendar. Reads LunarTable (1900-01-31 ... 2100-12-31).
    public static func of(_ d: DayKey) -> LunarDate { fatalError("stream A") }
    public static let first = DayKey(y: 1900, m: 1, d: 31)!
    public static let last = DayKey(y: 2100, m: 12, d: 31)!
}
