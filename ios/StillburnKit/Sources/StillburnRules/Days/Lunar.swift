// The Chinese calendar, from the bundled month table (A; architecture.md 3.3). Node's ICU and Apple's disagree on 447
// days of 1900-2100, so the app never asks a calendar: Lunar.of reads LunarTable.generated.swift, which make-fixtures
// writes from JavaScriptCore's reading (the one Safari and Foundation give on this OS). FoundationLunar is a
// cross-check only (tableMatchesFoundation).

import Foundation

public struct LunarDate: Equatable, Sendable {
    /// The Gregorian year the lunar year began in (Intl's relatedYear).
    public let year: Int
    /// 1...12; a leap month is the month it repeats, as rules.js reads it.
    public let month: Int
    public let day: Int
    public let leap: Bool
    public init(year: Int, month: Int, day: Int, leap: Bool) { self.year = year; self.month = month; self.day = day; self.leap = leap }
}

public enum Lunar {
    // js: rules.js#lunarOf a3af4887
    /// The only door to the Chinese calendar: rules.js lunarOf, read at noon in China. Within first...last it reads the
    /// table; outside it (no day the app reaches) it falls back to FoundationLunar.
    public static func of(_ d: DayKey) -> LunarDate {
        let i = d.epochDay - first.epochDay
        guard i >= 0, i < LUNAR_DAYS else { return FoundationLunar.of(d) }
        let t = table
        var lo = 0, hi = t.firsts.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if Int(t.firsts[mid]) <= i { lo = mid } else { hi = mid - 1 }
        }
        return LunarDate(year: Int(t.years[lo]), month: Int(t.months[lo]), day: i - Int(t.firsts[lo]) + 1, leap: t.leaps[lo])
    }

    /// The table's first day. (S0 wrote 1900-01-31, the first lunar new year; the table starts a month earlier.)
    public static let first = LUNAR_FIRST
    public static let last = DayKey(y: 2100, m: 12, d: 31)!

    struct Table: Sendable {
        var firsts: [Int32] = [], years: [Int16] = [], months: [UInt8] = [], leaps: [Bool] = []
    }

    /// LUNAR_MONTH_ROWS parsed once: `YYYYMMLDD` per line.
    static let table: Table = {
        var t = Table()
        var digits: [Int] = []
        var day = 0
        func row() {
            guard !digits.isEmpty else { return }
            precondition(digits.count == 9, "LunarTable: a row is not YYYYMMLDD")
            let n = { (r: Range<Int>) in r.reduce(0) { $0 * 10 + digits[$1] } }
            t.firsts.append(Int32(day)); t.years.append(Int16(n(0..<4))); t.months.append(UInt8(n(4..<6)))
            t.leaps.append(digits[6] == 1)
            day += n(7..<9)
            digits.removeAll(keepingCapacity: true)
        }
        for b in LUNAR_MONTH_ROWS.utf8 {
            if b >= 48 && b <= 57 { digits.append(Int(b) - 48) } else { row() }
        }
        row()
        precondition(day == LUNAR_DAYS, "LunarTable: the rows cover \(day) days, not \(LUNAR_DAYS)")
        return t
    }()
}
