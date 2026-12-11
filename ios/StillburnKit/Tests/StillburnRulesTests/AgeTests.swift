// 18 and over, to the day (native: age-day; map-requirements, the gate): the day before, on and after the 18th
// birthday, and a birthday on 29 February, which counts from 1 March in a year without one (Q41).

import Foundation
import Testing
@testable import StillburnRules

private func day(_ s: String) -> DayKey { DayKey(s)! }

@Test func adultToTheDay() {
    let birth = day("2008-12-10")
    #expect(!Rules.isAdult(birth: birth, today: day("2026-12-09")))
    #expect(Rules.isAdult(birth: birth, today: day("2026-12-10")))
    #expect(Rules.isAdult(birth: birth, today: day("2026-12-11")))
    #expect(!Rules.isAdult(birth: day("2008-12-31"), today: day("2026-12-30")))
    #expect(Rules.isAdult(birth: day("2008-01-01"), today: day("2026-01-01")))
    #expect(!Rules.isAdult(birth: day("2026-12-10"), today: day("2026-12-10")))
}

@Test func adultBornOnLeapDay() {
    // 18 years from 29 February 2008 is 2026, which has no 29 February: the birthday is 1 March.
    let birth = day("2008-02-29")
    #expect(!Rules.isAdult(birth: birth, today: day("2026-02-28")))
    #expect(Rules.isAdult(birth: birth, today: day("2026-03-01")))
    // A year 18 on from a leap year is never one (18 is not a multiple of 4), so it is always 1 March.
    #expect(!Rules.isAdult(birth: day("2012-02-29"), today: day("2030-02-28")))
    #expect(Rules.isAdult(birth: day("2012-02-29"), today: day("2030-03-01")))
}

@Test func birthYearsFromEighteenDown() {
    let years = Rules.birthYears(today: day("2026-12-10"))
    #expect(years.first == 2008 && years.last == 1930 && years.count == 79)
    #expect(Rules.birthYears(today: day("1947-01-01")).isEmpty)
    #expect(Rules.birthYears(today: day("1948-06-01")) == [1930])
}
