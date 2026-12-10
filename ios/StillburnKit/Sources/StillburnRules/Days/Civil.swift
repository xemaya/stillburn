// The civil night and local clock fields (A; architecture.md 3.3). S0 stub: declarations only.

import Foundation

public enum Civil {
    public static let boundaryHour = 4
    /// rules.js civilOf: the local Gregorian date of (instant - boundaryHour h), in absolute time.
    /// Across DST the night ends at 05:00 or 03:00, as on the web. Never Calendar.current.
    public static func night(of instant: Date, in zone: TimeZone, boundaryHour: Int = 4) -> DayKey { fatalError("stream A") }
    /// Local wall-clock fields for copy (hour 0-23, minute, weekday 0 = Sunday).
    public static func clock(of instant: Date, in zone: TimeZone) -> (hour: Int, minute: Int, weekday: Int) { fatalError("stream A") }
}
