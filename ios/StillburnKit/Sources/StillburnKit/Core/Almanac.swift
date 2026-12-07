import Foundation

/// A calendar date with no time and no time zone: a birthday, or "today".
public struct CivilDate: Codable, Equatable, Hashable, Sendable {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The Gregorian date of `date` in `calendar`'s time zone. Only the time
    /// zone is taken from the calendar: a device set to the Buddhist, Japanese
    /// or Islamic calendar would otherwise hand back its own year numbers, and
    /// every calculation here is Gregorian.
    public init(_ date: Date, calendar: Calendar = .current) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let c = gregorian.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 2000, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Julian Day Number of this (Gregorian) date.
    public var julianDay: Int {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    /// Noon on this date in the given time zone.
    public func date(in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }
}

/// The twelve earthly branches, by their zodiac animal. Used for one thing
/// only: the year someone was born in decides which of the eight Guardians is
/// theirs. The animals are never shown or named to the reader.
public enum Branch: Int, CaseIterable, Codable, Sendable {
    case rat, ox, tiger, rabbit, dragon, snake, horse, goat, monkey, rooster, dog, pig

    public var name: String {
        ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig"][rawValue]
    }
}

/// Deterministic, on-device calendar math. No ephemeris, no network.
public enum Almanac {
    private static let china = TimeZone(identifier: "Asia/Shanghai") ?? .gmt

    /// The zodiac year a birth date falls in. The year turns at Lunar New Year,
    /// which the system's Chinese calendar knows for every year, so no lookup
    /// table is needed.
    public static func natalBranch(for birth: CivilDate) -> Branch {
        var chinese = Calendar(identifier: .chinese)
        chinese.timeZone = china
        // `.year` is the position in the sixty-year cycle, 1 = a Rat year.
        let cyclic = chinese.component(.year, from: birth.date(in: china))
        return Branch(rawValue: ((cyclic - 1) % 12 + 12) % 12) ?? .rat
    }
}
