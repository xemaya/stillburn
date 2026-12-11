// The lamp's words that are pure functions (C): nightly's opener (map-flow-back 8.3), wrap (8.5), and the nights of the
// "when / speak" lamp that N-golden walks (8.2).

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules

private let newYork = TimeZone(identifier: "America/New_York")!

/// A wall-clock time in New York, "yyyy-MM-dd HH:mm".
private func at(_ s: String) throws -> Date {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.calendar = Calendar(identifier: .gregorian)
    f.timeZone = newYork
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return try #require(f.date(from: s))
}

struct OpenerCase: Sendable, CustomTestStringConvertible {
    let last: String
    let now: String
    let evenings: [Int]
    let opener: String
    var testDescription: String { "\(last) -> \(now)" }
}

/// 8.3, gap 1: within half an hour of last night's hour is the same; earlier or later by the minutes since six in the
/// evening, so one in the morning is later than eleven at night, and 03:30 still counts for the night before.
@Test(arguments: [
    OpenerCase(last: "2026-12-10 22:00", now: "2026-12-11 22:25", evenings: [240, 265], opener: NIGHTLY.same),
    OpenerCase(last: "2026-12-10 22:00", now: "2026-12-11 22:31", evenings: [240, 271], opener: NIGHTLY.later),
    OpenerCase(last: "2026-12-10 23:00", now: "2026-12-12 01:00", evenings: [300, 420], opener: NIGHTLY.later),
    OpenerCase(last: "2026-12-11 01:00", now: "2026-12-11 23:00", evenings: [420, 300], opener: NIGHTLY.earlier),
    OpenerCase(last: "2026-12-10 17:00", now: "2026-12-11 19:00", evenings: [1380, 60], opener: NIGHTLY.earlier),
    OpenerCase(last: "2026-12-10 19:00", now: "2026-12-11 17:59", evenings: [60, 1439], opener: NIGHTLY.later),
    OpenerCase(last: "2026-12-11 03:30", now: "2026-12-11 04:30", evenings: [570, 630], opener: NIGHTLY.later),
])
func theOpenerFollowsTheHourOfLastNight(_ c: OpenerCase) throws {
    let last = try at(c.last)
    let now = try at(c.now)
    #expect([Flow.evening(last, in: newYork), Flow.evening(now, in: newYork)] == c.evenings)
    let gap = Rules.daysBetween(Civil.night(of: last, in: newYork), Civil.night(of: now, in: newYork))
    #expect(gap == 1)
    #expect(Flow.opener(gap: gap, now: now, lastAt: last, in: newYork) == c.opener)
}

/// A night skipped is said first, whatever the hour.
@Test func aMissedNightIsSaidWhateverTheHour() throws {
    let last = try at("2026-12-10 22:00")
    let now = try at("2026-12-12 22:00")
    let gap = Rules.daysBetween(Civil.night(of: last, in: newYork), Civil.night(of: now, in: newYork))
    #expect(gap == 2)
    #expect(Flow.opener(gap: gap, now: now, lastAt: last, in: newYork) == NIGHTLY.missed)
}

/// 8.5: lines of about n characters, broken at the spaces; a word longer than n stays whole; nothing gives no line.
@Test func wrapBreaksWordsIntoLinesAtTheSpaces() {
    #expect(Flow.wrap("The meeting ran long and I said nothing again", 24) == ["The meeting ran long and", "I said nothing again"])
    #expect(Flow.wrap("Since they left, you keep the door open and call it hope, and it's wearing you down.", 26)
        == ["Since they left, you keep", "the door open and call it", "hope, and it's wearing you", "down."])
    let long = String(repeating: "w", count: 38)
    #expect(Flow.wrap("a \(long) b", 24) == ["a", long, "b"])
    #expect(Flow.wrap("", 24) == [])
    // `split(/\s+/)`: runs of any JS whitespace are one break, and an edge space gives an empty first word.
    #expect(Flow.splitOnSpaces(" a\u{00A0}\tb ") == ["", "a", "b", ""])
    #expect(Flow.wrap(" a\u{00A0}\tb ", 24) == ["a b "])
}

/// 8.2: the nights of the "when / speak" lamp N-golden walks (natal 15, sealed 2026-12-10, loosen 5, the act and
/// the mark on 2026-12-12), as nightly says them after the answer.
@Test func theWhenSpeakLampsNightsAreMapFlowBack82() throws {
    let day = { (s: String) throws -> DayKey in try #require(DayKey(s)) }
    let table: [(String, Kind, String)] = [
        ("2026-12-11", .ripen, "Tonight is a Ripen night for you. What is ripe comes loose. Tomorrow is the night to say it."),
        ("2026-12-12", .breaking, "Tonight is the night to say it. Carry the mark with you."),
        ("2026-12-13", .friend, "Tonight is a Friend night for you. Help is nearer than it looks."),
        ("2026-12-14", .kin, "Tonight it gives. You'll feel it before you see it."),
        ("2026-12-15", .echo, "Tonight is an Echo night for you. The old book says whatever you do goes well."),
        ("2026-12-16", .bloom, "Tonight is a Bloom night for you. Your light is up."),
        ("2026-12-17", .ebb, "Tonight is an Ebb night for you. What presses on you weighs the most tonight. Keep close to home."),
        ("2026-12-18", .ease, "Tonight is an Ease night for you. The ground settles under you."),
    ]
    for (today, kind, line) in table {
        let t = Rules.tonightOf(TonightInput(natal: 15, sealed: try day("2026-12-10"), today: try day(today), loosen: 5,
                                             actDay: try day("2026-12-12"), markDay: try day("2026-12-12")))
        #expect(t.kind == kind, "\(today)")
        #expect(tonightLine(t, act: .speak) == line, "\(today)")
    }
}
