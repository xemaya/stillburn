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

/// The twelve earthly branches, by their zodiac animal.
public enum Branch: Int, CaseIterable, Codable, Sendable {
    case rat, ox, tiger, rabbit, dragon, snake, horse, goat, monkey, rooster, dog, pig

    public var name: String {
        ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig"][rawValue]
    }
}

/// How the day's branch stands to the natal branch. These six are the
/// traditional almanac relations, not inventions.
public enum Relation: String, CaseIterable, Sendable {
    case same, clash, accord, trine, harm, still
}

public struct DayReading: Equatable, Sendable {
    public let natal: Branch
    public let day: Branch
    /// Index 0...27 into the traditional order of the 28 lodges (Horn first).
    public let lodge: Int
    public let relation: Relation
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

    /// Earthly branch of a day in the sexagenary day cycle. Checked against two
    /// known days: 2000-01-01 is a Horse day, 2024-02-10 is a Dragon day.
    public static func dayBranch(for date: CivilDate) -> Branch {
        Branch(rawValue: ((date.julianDay - 11) % 12 + 12) % 12) ?? .rat
    }

    /// Lodge of the day: a 28-day cycle locked to the weekday (Horn always falls
    /// on a Thursday). UNVERIFIED: the weekday lock is right, but which of the
    /// four possible phases is correct has not been checked against an almanac.
    public static func dayLodge(for date: CivilDate) -> Int {
        ((date.julianDay + 11) % 28 + 28) % 28
    }

    public static func relation(natal: Branch, day: Branch) -> Relation {
        let n = natal.rawValue, d = day.rawValue
        let diff = ((d - n) % 12 + 12) % 12
        if diff == 0 { return .same }
        if diff == 6 { return .clash }
        if (n + d) % 12 == 1 { return .accord }
        if diff == 4 || diff == 8 { return .trine }
        if (n + d) % 12 == 7 { return .harm }
        return .still
    }

    public static func reading(birth: CivilDate, on date: CivilDate) -> DayReading {
        let natal = natalBranch(for: birth), day = dayBranch(for: date)
        return DayReading(natal: natal, day: day, lodge: dayLodge(for: date), relation: relation(natal: natal, day: day))
    }
}
