// The reading and the mark (readings.json, marks.json): the skeleton, compose() and markOf() over 240 readings; the
// small rules around the reading over every input; markFor over every plan and sealing day; markOf over composed
// readings, a when route also with no night; markOfLamp with each part missing.

import Foundation
import Testing
@testable import StillburnRules

/// The chart's birth date never reaches Compose; any day stands in for it.
private let anyBirth = DayKey(y: 1994, m: 3, d: 2)!

private func chart(_ j: JSON) -> Chart? {
    j.isNull ? nil : Chart(birth: anyBirth, natal: j["natal"].int!, guardian: GuardianKey(rawValue: j["guardian"].string!)!)
}

/// A mark as the web writes it, its lot reduced to the two fields drawMark reads (MarkGlyph keeps only those).
private func markJSON(_ m: MarkGlyph?) -> JSON {
    guard let m else { return .null }
    return .object(["bija": .string(m.bija), "natal": .number(Double(m.natal)), "label": .string(m.label),
                    "day": m.day.map { .string($0.description) } ?? .null, "stamp": .string(m.stamp),
                    "lot": .object(["lines": .array(m.lines.map { .number(Double($0)) }), "moving": .number(Double(m.moving))])])
}

private func webMark(_ j: JSON) -> JSON {
    guard case .object(var o) = j else { return j }
    o["lot"] = .object(["lines": j["lot"]["lines"], "moving": j["lot"]["moving"]])
    return .object(o)
}

/// A reading with the given lot and when, for markOf, which reads nothing else of it.
private func readingWith(lot: ReadingLot, when: ReadingWhen?) -> ComposedReading {
    ComposedReading(sealedDay: anyBirth, dateLabel: "", line: "", lot: lot, block: .drinker, blockName: "", verdict: [], special: nil,
                    still: false, loosen: Loosen(night: 7, kind: .bloom), loosenText: "", when: when, between: nil, remedy: .burn,
                    foretold: nil, guardianLine: "", bija: "", byChart: "", door: .work, shadow: .above, source: "local")
}

@Test func composeReadings() throws {
    let f = try fixture("readings")
    var misses = Misses("skeleton, compose, markOf and markFor over the readings")
    var routes = Set<String>()
    for row in f["rows"].array {
        let i = row["in"]
        let sealed = try #require(i["sealed"].day)
        let line = try #require(i["line"].string)
        let sk = try Rules.skeleton(SkeletonInput(door: Door(rawValue: i["door"].string!)!, shadowKey: ShadowKey(rawValue: i["shadow"].string!)!,
                                                  line: line, natal: i["natal"].int!, sealed: sealed))
        misses.same(json(sk), row["skeleton"], "skeleton \(i)")
        let r = try #require(try decode(ReadingSlots.self, i["r"]))
        let plan = try decode(Plan.self, i["plan"])
        let c = try #require(chart(i))
        let reading = Compose.reading(ComposeInput(sk: sk, r: r, chart: c, object: i["object"].string.flatMap(WarmObject.init(rawValue:)),
                                                   sealed: sealed, line: line, plan: plan, between: try decode(Between.self, i["between"])))
        misses.same(json(reading), row["reading"], "compose \(i)")
        misses.same(markJSON(Compose.markOf(plan: plan, reading: reading, chart: c, sealed: sealed)), webMark(row["mark"]), "markOf \(i)")
        misses.same(plan.flatMap { Compose.markFor(plan: $0, sealed: sealed) }, row["markFor"], "markFor \(i)")
        if let p = plan { routes.insert(p.route.rawValue + (p.occasion ? "+occasion" : "")) }
    }
    misses.expectNone(atLeast: 960)
    #expect(routes == ["knot", "when", "between", "knot+occasion"])
}

@Test func rulesAroundTheReading() throws {
    let f = try fixture("readings")
    var misses = Misses("shadowOf, blockFor, chooseRemedy")
    var outside = 0
    for r in f["shadowOf"].array {
        guard let door = Door(rawValue: r[0].string!), let key = ShadowKey(rawValue: r[1].string!) else {
            // A door or key outside the enums never reaches Swift; the web finds no shadow for it either.
            misses.check(r[2].isNull, "shadowOf \(r): the web found a shadow")
            outside += 1
            continue
        }
        misses.same(Rules.shadowOf(door, key)?.label, r[2], "shadowOf \(r)")
    }
    #expect(outside == 17)
    for r in f["blockFor"].array {
        let s = try #require(Rules.shadowOf(Door(rawValue: r[0].string!)!, ShadowKey(rawValue: r[1].string!)!))
        misses.same(Rules.blockFor(s, Grade(rawValue: r[2].string!)!).rawValue, r[3], "blockFor \(r)")
    }
    for r in f["chooseRemedy"].array {
        let s = try #require(Rules.shadowOf(Door(rawValue: r[0].string!)!, ShadowKey(rawValue: r[1].string!)!))
        let c = Rules.chooseRemedy(candidates: s.remedies, object: r[2].string.flatMap(WarmObject.init(rawValue:)),
                                   pick: r[3].string.flatMap(Remedy.init(rawValue:)), still: r[4].bool!)
        misses.same(.array([.string(c.remedy.rawValue), .bool(c.foretold)]), .array([r[5], r[6]]), "chooseRemedy \(r)")
    }
    misses.expectNone(atLeast: 65 + 80 + 1_120)
}

@Test func markForEveryPlan() throws {
    let f = try fixture("marks")
    var misses = Misses("markFor")
    var days = Set<Int?>()
    for r in f["markFor"].array {
        let plan = try #require(try decode(Plan.self, r[1]))
        if plan.occasion { days.insert(plan.occasionInDays) }
        misses.same(Compose.markFor(plan: plan, sealed: r[0].day!), r[2], "markFor \(r)")
    }
    misses.expectNone(atLeast: 220)
    #expect(days == Set([0, 1, 2, 3, 4, 5, 6, 7, 30, nil]))
}

@Test func markOfComposedReadings() throws {
    let f = try fixture("marks")
    var misses = Misses("markOf")
    var withNight = 0, withoutNight = 0
    for r in f["markOf"].array {
        let lot = try #require(try decode(ReadingLot.self, r["lot"]))
        let when = try decode(ReadingWhen.self, r["when"])
        let plan = try decode(Plan.self, r["plan"])
        let c = Chart(birth: anyBirth, natal: r["natal"].int!, guardian: GuardianKey(rawValue: r["guardian"].string!)!)
        if plan?.route == .when && plan?.occasion == false { if when?.night == nil { withoutNight += 1 } else { withNight += 1 } }
        misses.same(markJSON(Compose.markOf(plan: plan, reading: readingWith(lot: lot, when: when), chart: c, sealed: r["sealed"].day!)),
                    webMark(r["mark"]), "markOf \(r["sealed"]) \(r["plan"]) \(r["when"])")
    }
    misses.expectNone(atLeast: 271)
    #expect(withNight > 0 && withoutNight > 0)
}

@Test func markOfLampKept() throws {
    let f = try fixture("marks")
    var misses = Misses("markOfLamp")
    for r in f["markOfLamp"].array {
        let m = Compose.markOfLamp(mark: try decode(ReadingMark.self, r["mark"]), lot: try decode(ReadingLot.self, r["lot"]), chart: chart(r["chart"]))
        misses.same(markJSON(m), webMark(r["out"]), "markOfLamp \(r["mark"]) \(r["chart"])")
    }
    misses.expectNone(atLeast: 9)
}

/// The cases the brief names, said outright.
@Test func markEdges() throws {
    let sealed = DayKey(y: 2026, m: 12, d: 10)!
    #expect(Rules.weekdayOf(sealed) == 4)
    #expect(Compose.markFor(plan: .plain, sealed: sealed) == nil)
    #expect(Compose.markFor(plan: Plan(route: .between, act: nil, occasion: false, occasionInDays: nil), sealed: sealed) == nil)
    #expect(Compose.markFor(plan: Plan(route: .knot, act: nil, occasion: true, occasionInDays: 0), sealed: sealed) == "For today")
    #expect(Compose.markFor(plan: Plan(route: .knot, act: nil, occasion: true, occasionInDays: 2), sealed: sealed) == "For Saturday")
    #expect(Compose.markFor(plan: Plan(route: .knot, act: nil, occasion: true, occasionInDays: 7), sealed: sealed) == "For the day you walk in")
    #expect(Compose.markFor(plan: Plan(route: .when, act: .leave, occasion: false, occasionInDays: nil), sealed: sealed) == "For the night you go")

    let lot = try #require(try decode(ReadingLot.self, try fixture("marks")["markOfLamp"][0]["lot"]))
    let c = Chart(birth: anyBirth, natal: 4, guardian: .manjushri)
    #expect(Compose.markOf(plan: nil, reading: readingWith(lot: lot, when: nil), chart: c, sealed: sealed) == nil)
    #expect(Compose.markOf(plan: .plain, reading: readingWith(lot: lot, when: nil), chart: c, sealed: sealed) == nil)
    let walkIn = Compose.markOf(plan: Plan(route: .knot, act: nil, occasion: true, occasionInDays: 30), reading: readingWith(lot: lot, when: nil),
                                chart: c, sealed: sealed)
    #expect(walkIn?.label == "For the day you walk in" && walkIn?.day == DayKey(y: 2027, m: 1, d: 9) && walkIn?.stamp == "Saturday \u{B7} Jan 9")
    #expect(Compose.markOfLamp(mark: nil, lot: lot, chart: c) == nil)
    #expect(Compose.markOfLamp(mark: ReadingMark(label: "", day: sealed), lot: lot, chart: c) == nil)
    #expect(Compose.markOfLamp(mark: ReadingMark(label: "For Friday", day: nil), lot: nil, chart: c) == nil)
    #expect(Compose.markOfLamp(mark: ReadingMark(label: "For Friday", day: nil), lot: lot, chart: nil) == nil)
    let undated = Compose.markOfLamp(mark: ReadingMark(label: "For the day you walk in", day: nil), lot: lot, chart: c)
    #expect(undated?.stamp == "For the day you walk in" && undated?.day == nil && undated?.bija == GUARDIANS[.manjushri].bija)
}
