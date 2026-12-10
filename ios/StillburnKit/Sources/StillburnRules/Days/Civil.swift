// The civil night and local clock fields (A; architecture.md 3.3). The zone is always passed in; the process zone and
// the current calendar are never read.

import Foundation

public enum Civil {
    public static let boundaryHour = 4

    // js: rules.js#civilOf 4664ee4d
    /// rules.js civilOf: the local Gregorian date of (instant - boundaryHour h), in absolute time. Across a clock change
    /// the night ends at 05:00 or 03:00 local, as on the web.
    public static func night(of instant: Date, in zone: TimeZone, boundaryHour: Int = 4) -> DayKey {
        let t = instant.addingTimeInterval(-Double(boundaryHour) * 3600)
        return day(epochDay: Int((local(t, zone) / 86_400).rounded(.down)))
    }

    /// Local wall-clock fields for copy (hour 0-23, minute, weekday 0 = Sunday): Date's getHours, getMinutes, getDay.
    public static func clock(of instant: Date, in zone: TimeZone) -> (hour: Int, minute: Int, weekday: Int) {
        let s = local(instant, zone)
        let hours = Int((s / 3600).rounded(.down))
        let minutes = Int((s / 60).rounded(.down))
        let days = Int((s / 86_400).rounded(.down))
        return (hour: floorMod(hours, 24), minute: floorMod(minutes, 60), weekday: floorMod(days + 4, 7))
    }

    /// Seconds since 1970 on the local clock of `zone` at that instant.
    static func local(_ t: Date, _ zone: TimeZone) -> Double {
        t.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: t))
    }

    static func floorMod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }

    /// The proleptic Gregorian date of a day count from 1970-01-01 (the inverse of DayKey.epochDay). Years outside
    /// 100...9999 are not days the web can name and trap.
    static func day(epochDay: Int) -> DayKey {
        let z = epochDay + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        guard let k = DayKey(y: y, m: m, d: d) else { preconditionFailure("no day key for epoch day \(epochDay)") }
        return k
    }
}
