// Rules the web does not have (A; architecture.md 3.3). S0 stub: declarations only.

import Foundation

extension Rules {
    // native: age-day
    /// 18 or over to the day. 29 Feb counts from 1 Mar in common years (Q-age).
    public static func isAdult(birth: DayKey, today: DayKey) -> Bool { fatalError("stream A") }
    // native: age-day
    /// today.y - 18 down to 1930, as the web.
    public static func birthYears(today: DayKey) -> [Int] { fatalError("stream A") }
}
