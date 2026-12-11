// The calendar (calendar.json): every day 1900-2100 through Lunar.of, mansionOf, specialNight, holidayOf, weekdayOf
// and chartOf, the plain date helpers, and the month table against Foundation's Chinese calendar.

import Foundation
import Testing
@testable import StillburnRules

private let mansionLetters = Array("abcdefghijklmnopqrstuvwxyzA".unicodeScalars)

private func days() throws -> (JSON, DayKey, Int) {
    let c = try fixture("calendar")
    let from = try #require(c["from"].day)
    return (c, from, try #require(c["count"].int))
}

@Test func mansionEveryDay() throws {
    let (c, from, count) = try days()
    let mansion = Array(try #require(c["mansion"].string).unicodeScalars)
    let weekday = Array(try #require(c["weekday"].string).unicodeScalars)
    #expect(mansion.count == count && count == 73_414)
    #expect(Rules.addDays(from, count - 1) == c["to"].day && Rules.dayKey(from) == "1900-01-01")
    var misses = Misses("mansionOf and weekdayOf")
    for i in 0..<count {
        let d = Rules.addDays(from, i)
        let m = Rules.mansionOf(d)
        misses.check(mansionLetters[m] == mansion[i] && Rules.weekdayOf(d) == Int(weekday[i].value - 48),
                     "\(d): mansion \(m), weekday \(Rules.weekdayOf(d))")
    }
    misses.expectNone(atLeast: 73_414)
    #expect(Rules.mansions == c["mansions"].array.compactMap(\.string))
}

@Test func lunarMonths() throws {
    let (c, from, count) = try days()
    let months = c["months"].array
    #expect(months.count == 2_489)
    var misses = Misses("Lunar.of against the month table")
    for (k, row) in months.enumerated() {
        let first = row[0].int!, year = row[1].int!, month = row[2].int!, leap = row[3].int! == 1, length = row[4].int!
        for j in 0..<length {
            let d = Rules.addDays(from, first + j)
            let l = Lunar.of(d)
            misses.check(l == LunarDate(year: year, month: month, day: j + 1, leap: leap), "row \(k) \(d): \(l)")
        }
    }
    misses.expectNone(atLeast: count)
    #expect(Lunar.first == from && Lunar.last == Rules.addDays(from, count - 1))

    // The plain date helpers, including the strings parseDayKey turns away.
    var helpers = Misses("parseDayKey, addDays, daysBetween")
    for row in c["parseDayKey"].array {
        let got = row[0].string.flatMap(Rules.parseDayKey)
        let want = row[1].isNull ? nil : DayKey(y: row[1]["y"].int!, m: row[1]["m"].int!, d: row[1]["d"].int!)
        helpers.check(got == want, "parseDayKey(\(row[0])) = \(String(describing: got))")
    }
    for row in c["addDays"].array {
        helpers.same(Rules.dayKey(Rules.addDays(row[0].day!, row[1].int!)), row[2], "addDays(\(row[0]), \(row[1]))")
    }
    for row in c["daysBetween"].array {
        helpers.check(Rules.daysBetween(row[0].day!, row[1].day!) == row[2].int!, "daysBetween(\(row[0]), \(row[1]))")
    }
    helpers.expectNone(atLeast: 28)
}

@Test func specialAndHoliday() throws {
    let (c, from, count) = try days()
    let special = Array(try #require(c["special"].string).unicodeScalars)
    let holiday = Array(try #require(c["holiday"].string).unicodeScalars)
    let specialCode: [Special?: Unicode.Scalar] = [nil: "-", .sweetdew: "s", .diamond: "d", .still: "r"]
    let holidayCode: [Holiday?: Unicode.Scalar] = [nil: "-", .valentine: "v", .gathering: "g", .solstice: "s"]
    var misses = Misses("specialNight and holidayOf")
    for i in 0..<count {
        let d = Rules.addDays(from, i)
        let s = Rules.specialNight(d), h = Rules.holidayOf(d)
        misses.check(specialCode[s] == special[i] && holidayCode[h] == holiday[i], "\(d): \(String(describing: s)) \(String(describing: h))")
    }
    misses.expectNone(atLeast: 73_414)
}

/// chartOf against the web's on every day: the guardian as its place in GUARDIAN_KEYS (calendar.json's `guardian`,
/// one digit a day) and the natal mansion as its letter. Nothing on the Swift side reads the web's table, so a wrong
/// year arithmetic in branchOf shows up here.
@Test func guardianByYear() throws {
    let (c, from, count) = try days()
    let byYear = c["guardianByBranch"].array.compactMap { $0.string.flatMap(GuardianKey.init(rawValue:)) }
    #expect(byYear == GUARDIAN_BY_BRANCH)
    #expect(GUARDIAN_KEYS == [.sahasrabhuja, .akasagarbha, .manjushri, .samantabhadra, .mahasthamaprapta, .vairocana, .acala, .amitabha])
    let guardian = Array(try #require(c["guardian"].string).unicodeScalars)
    let mansion = Array(try #require(c["mansion"].string).unicodeScalars)
    #expect(guardian.count == count && mansion.count == count)
    var misses = Misses("chartOf")
    for i in 0..<min(count, guardian.count, mansion.count) {
        let d = Rules.addDays(from, i)
        let chart = Rules.chartOf(birth: d)
        let g = Int(guardian[i].value) - 48
        misses.check(GUARDIAN_KEYS.indices.contains(g) && chart.guardian == GUARDIAN_KEYS[g] && mansionLetters[chart.natal] == mansion[i],
                     "\(d): \(chart.guardian), natal \(chart.natal)")
    }
    misses.expectNone(atLeast: 73_414)
}

/// Every day of the table through Foundation's Chinese calendar, so an OS ICU change shows up. The two days the system
/// calendar formats as day 0 (rawDayZero) are where rules.js reads day 1 and Foundation its own answer.
@Test func tableMatchesFoundation() throws {
    let (c, from, count) = try days()
    let dayZero = Set(c["rawDayZero"].array.compactMap(\.day))
    #expect(dayZero.count == 2)
    var misses = Misses("Lunar.of against FoundationLunar")
    var zeroSeen: [String] = []
    for i in 0..<count {
        let d = Rules.addDays(from, i)
        let table = Lunar.of(d), found = FoundationLunar.of(d)
        if dayZero.contains(d) { zeroSeen.append("\(d): table \(table.month)/\(table.day), Foundation \(found.month)/\(found.day)"); continue }
        misses.check(table == found, "\(d): table \(table), Foundation \(found)")
    }
    misses.expectNone(atLeast: 73_412)
    #expect(zeroSeen.count == 2)
}
