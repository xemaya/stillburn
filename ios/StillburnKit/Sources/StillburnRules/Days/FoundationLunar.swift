// Foundation's Chinese calendar, as a cross-check only: the tableMatchesFoundation test and StillburnParity (A;
// architecture.md 3.3). Never read by the app: Lunar.of is the only door.

import Foundation

public enum FoundationLunar {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .chinese)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()

    /// The lunar date at 12:00 in China (04:00 UTC), as rules.js reads it; the year as the Gregorian year the lunar
    /// year began (Foundation counts sixty-year cycles from 2637 BCE).
    public static func of(_ d: DayKey) -> LunarDate {
        let instant = Date(timeIntervalSince1970: Double(d.epochDay) * 86_400 + 4 * 3600)
        let c = calendar.dateComponents([.era, .year, .month, .day], from: instant)
        return LunarDate(year: 60 * ((c.era ?? 1) - 1) + (c.year ?? 1) - 2637, month: c.month ?? 1, day: c.day ?? 1,
                         leap: c.isLeapMonth ?? false)
    }
}
