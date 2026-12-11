// Rules the web does not have (A; architecture.md 3.3, 7). The web only offers birth years up to this year - 18; the app
// checks the whole date (map-requirements: the gate), so a minor is stopped to the day and nothing about them is kept.

import Foundation

extension Rules {
    // native: age-day
    /// 18 or over to the day: today is on or after the 18th birthday. A 29 February birth counts from 1 March in a
    /// common year (open-questions Q41, design-native Q18).
    public static func isAdult(birth: DayKey, today: DayKey) -> Bool {
        let y = birth.y + 18
        let birthday = DayKey(y: y, m: birth.m, d: birth.d) ?? DayKey(y: y, m: 3, d: 1)!
        return !(today < birthday)
    }

    // native: age-day
    /// The years the birth-year wheel offers: today.y - 18 down to 1930, as the web (opening.js).
    public static func birthYears(today: DayKey) -> [Int] {
        let top = today.y - 18
        guard top >= 1930 else { return [] }
        return Array(stride(from: top, through: 1930, by: -1))
    }
}
