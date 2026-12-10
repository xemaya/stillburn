// Keys/Keys.swift (S0; architecture.md 3.1): DayKey parsing, order and coding; Plan's normalising init and its
// JSON; lenient response enums. A's tests (CalendarTests, KindsTests, LotTests, ...) sit beside this file.

import Foundation
import Testing
import StillburnRules

@Test func dayKeysParseOnlyRealDays() {
    #expect(DayKey("1994-03-02")?.description == "1994-03-02")
    #expect(DayKey("2024-02-29") != nil)
    #expect(DayKey("2023-02-29") == nil)
    #expect(DayKey("1994-3-2") == nil)
    #expect(DayKey("1994-03-02T00:00") == nil)
    #expect(DayKey(y: 2026, m: 13, d: 1) == nil)
}

/// rules.js parseDayKey: /^(\d{4})-(\d{2})-(\d{2})$/ and a Date.UTC round trip (S0 review A6).
@Test func dayKeysParseAsTheWebDoes() throws {
    // ASCII digits only, nothing before or after.
    #expect(DayKey("+994-03-02") == nil)
    #expect(DayKey(" 1994-03-02") == nil)
    #expect(DayKey("1994-03-02\n") == nil)
    #expect(DayKey("1994-03-0\u{0662}") == nil)
    #expect(DayKey("1994-+3-02") == nil)
    // Date.UTC reads years 0...99 as 1900...1999, so they never round-trip.
    #expect(DayKey("0099-01-01") == nil)
    #expect(DayKey(y: 99, m: 1, d: 1) == nil)
    #expect(DayKey("0100-01-01")?.description == "0100-01-01")
    // Proleptic Gregorian: the ten days Foundation's calendar skips in 1582 are days, and 1500 is not a leap year.
    let before = try #require(DayKey("1582-10-04"))
    let after = try #require(DayKey("1582-10-15"))
    #expect(DayKey("1582-10-10") != nil)
    #expect(DayKey.daysBetween(before, after) == 11)
    #expect(DayKey("1500-02-29") == nil)
    #expect(DayKey("2000-02-29") != nil)
    #expect(DayKey("1900-02-29") == nil)
    // Days since 1970-01-01, as Date.UTC / 86400000.
    #expect(try #require(DayKey("1970-01-01")).epochDay == 0)
    #expect(try #require(DayKey("1969-12-31")).epochDay == -1)
    #expect(try #require(DayKey("2026-12-10")).epochDay == 20_797)
    #expect(try #require(DayKey("0100-03-01")).epochDay == -682_944)
}

@Test func dayKeysOrderByTheCalendar() throws {
    let a = try #require(DayKey("2026-01-31"))
    let b = try #require(DayKey("2026-02-01"))
    let c = try #require(DayKey("2027-01-01"))
    #expect(a < b && b < c)
    #expect([c, a, b].sorted() == [a, b, c])
    #expect(DayKey.daysBetween(a, b) == 1)
    #expect(DayKey.daysBetween(c, a) == -335)
    // Whole days in UTC, so a daylight-saving change in between counts as nothing.
    #expect(DayKey.daysBetween(try #require(DayKey("2026-03-07")), try #require(DayKey("2026-03-09"))) == 2)
}

@Test func dayKeysCodeAsStrings() throws {
    let k = try #require(DayKey("1994-03-02"))
    let data = try JSONEncoder().encode([k])
    #expect(String(decoding: data, as: UTF8.self) == #"["1994-03-02"]"#)
    #expect(try JSONDecoder().decode([DayKey].self, from: data) == [k])
    #expect(throws: DecodingError.self) { try JSONDecoder().decode([DayKey].self, from: Data(#"["1994-02-30"]"#.utf8)) }
}

@Test func plansNormaliseAsTheWebDoes() {
    #expect(Plan(route: .when, act: nil, occasion: false, occasionInDays: nil) == .plain)
    #expect(Plan(route: .knot, act: .speak, occasion: false, occasionInDays: nil).act == nil)
    #expect(Plan(route: .when, act: .speak, occasion: true, occasionInDays: 31).occasionInDays == nil)
    #expect(Plan(route: .when, act: .speak, occasion: true, occasionInDays: 30).occasionInDays == 30)
    #expect(Plan(route: .between, act: nil, occasion: false, occasionInDays: 3).occasionInDays == nil)
}

@Test func plansCodeWithTheJSKeys() throws {
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys]
    let p = Plan(route: .when, act: .leave, occasion: true, occasionInDays: 6)
    #expect(String(decoding: try enc.encode(p), as: UTF8.self) == #"{"act":"leave","occasion":true,"occasionInDays":6,"route":"when"}"#)
    #expect(String(decoding: try enc.encode(Plan.plain), as: UTF8.self)
            == #"{"act":null,"occasion":false,"occasionInDays":null,"route":"knot"}"#)
    #expect(try JSONDecoder().decode(Plan.self, from: Data(#"{"route":"when","act":null}"#.utf8)) == .plain)
    #expect(try JSONDecoder().decode(Plan.self, from: enc.encode(p)) == p)
}

@Test func keysUseTheJSNames() {
    #expect(Kind.breaking.rawValue == "breaking")
    #expect(ProductID.three.rawValue == "stillburn.lamp.three" && ProductID.three.lamps == 3)
    #expect(ShadowKey.valid(for: .love) == [.wontchoose, .left, .between, .within])
    #expect(Set(Door.allCases.flatMap { ShadowKey.valid(for: $0) }) == Set(ShadowKey.allCases))
}

@Test func lenientEnumsTakeNewValues() throws {
    #expect(try JSONDecoder().decode([Emotion].self, from: Data(#"["grief","awe"]"#.utf8)) == [.grief, .unknown])
}
