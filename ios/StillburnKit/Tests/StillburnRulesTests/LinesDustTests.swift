// The main screen's pure parts against the web: lines.js LINES and lineFor (lines.json), dust.js dustLevel
// (dust.json).

import Testing
@testable import StillburnRules

@Test func linesAreTheWebs() throws {
    var web: [GuardianKey: [String]] = [:]
    for row in try fixture("lines")["lines"].array {
        let r = row.array
        let g = try #require(r[0].string.flatMap(GuardianKey.init))
        #expect(r[1].int == web[g, default: []].count, "\(g): lines out of order")
        web[g, default: []].append(try #require(r[2].string))
    }
    for k in GUARDIAN_KEYS { #expect(LINES[k] == web[k, default: []], "\(k)") }
}

/// Every guardian on every day of the fixture: a run of two years and more, the full moons, the year ends, the edges.
@Test func lineForEveryGuardianEveryDay() throws {
    let f = try fixture("lines")
    let order = f["guardians"].array.compactMap { $0.string.flatMap(GuardianKey.init) }
    #expect(order == GUARDIAN_KEYS)
    var misses = Misses("lineFor")
    for row in f["rows"].array {
        let r = row.array
        guard let day = r[0].day else { misses.check(false, "\(r[0]) is not a day"); continue }
        for (i, g) in order.enumerated() {
            let index = r[i + 1].int ?? -1
            misses.check(LINES[g].indices.contains(index) && Compose.lineFor(g, day) == LINES[g][index], "\(g) \(r[0])")
        }
    }
    misses.expectNone(atLeast: 8 * 2700)
}

/// The same line all day, and none again until the guardian's every line has come.
@Test func lineForStepsThroughEveryLine() throws {
    let start = try #require(DayKey("2026-12-11"))
    for g in GUARDIAN_KEYS {
        let n = LINES[g].count
        let seen = Set((0..<n).map { Compose.lineFor(g, Rules.addDays(start, $0)) })
        #expect(seen.count == n, "\(g)")
    }
}

@Test func dustLevelIsTheWebs() throws {
    var misses = Misses("dustLevel")
    for row in try fixture("dust")["rows"].array {
        let r = row.array
        misses.check(Compose.dustLevel(r[0].int ?? 0) == r[1].int, "\(r[0])")
    }
    misses.expectNone(atLeast: 430)
}
