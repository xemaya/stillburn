// The three nines, the lot and the lamp's nights (kinds.json, lots.json, nights.json, tonight.json).

import Foundation
import Testing
@testable import StillburnRules

@Test func kindsAndBetween() throws {
    let f = try fixture("kinds")
    var misses = Misses("kindOf, betweenOf, currentOf")
    for a in 0..<27 {
        for b in 0..<27 {
            misses.same(Rules.kindOf(Rules.steps(a, b)).rawValue, f["kind"][a][b], "kind[\(a)][\(b)]")
            let p = Rules.betweenOf(a, b)
            misses.same("\(p.x.rawValue)/\(p.y.rawValue)/\(Rules.currentOf(p).rawValue)", f["between"][a][b], "between[\(a)][\(b)]")
        }
    }
    misses.expectNone(atLeast: 1_458)
    for (k, v) in f["kindNames"].object { #expect(KIND_NAMES[Kind(rawValue: k)!] == v.string) }
}

@Test func castLotDomain() throws {
    let f = try fixture("lots")
    var misses = Misses("castLot")
    for r in f["cast"].array {
        let lot = Rules.castLot(LotInput(yearBranch: r[0].int!, lunarMonth: r[1].int!, lunarDay: r[2].int!, natal: r[3].int!, matter: r[4].int!))
        let got = "\(lot.number) \(lot.upper) \(lot.lower) \(lot.moving) \(lot.lines.map(String.init).joined()) \(lot.grade.rawValue)"
        let want = "\(r[5].int!) \(r[6].int!) \(r[7].int!) \(r[8].int!) \(r[9].string!) \(r[10].string!)"
        misses.check(got == want, "\(r): \(got)")
    }
    misses.expectNone(atLeast: 936)
    let w = f["worked"]["in"]
    let worked = Rules.castLot(LotInput(yearBranch: w["yearBranch"].int!, lunarMonth: w["lunarMonth"].int!, lunarDay: w["lunarDay"].int!,
                                        natal: w["natal"].int!, matter: w["matter"].int!))
    #expect(json(worked).difference(f["worked"]["out"]) == nil)
    // gradeOf by trigram numbers reads their elements.
    #expect(Rules.gradeOf(body: 1, use: 2) == .even && Rules.gradeOf(body: 3, use: 4) == .helping)
}

@Test func matterNumber() throws {
    let f = try fixture("lots")
    var misses = Misses("matterNumber")
    for r in f["matterNumber"].array { misses.check(Rules.matterNumber(r[0].string!) == r[1].int!, "\(r)") }
    misses.expectNone(atLeast: 35)
    #expect(f["droppedHan"].int == 1)
}

@Test func lotFor() throws {
    let f = try fixture("lots")
    let lines = f["lines"].array.map { $0.string! }
    var misses = Misses("lotFor")
    for r in f["lotFor"].array {
        let lot = Rules.lotFor(sealed: r[0].day!, natal: r[1].int!, line: lines[r[2].int!])
        misses.check(lot.number == r[3].int! && lot.moving == r[4].int! && lot.grade.rawValue == r[5].string!, "\(r): \(lot)")
    }
    misses.expectNone(atLeast: 2_000)
}

private struct NightRow {
    let sealed: DayKey, natal: Int, kinds: [Kind], still: String, special: String, loosen: String, acts: [JSON]
    init(_ r: JSON, kinds names: [Kind]) {
        sealed = r[0].day!; natal = r[1].int!; kinds = r[2].array.map { names[$0.int!] }
        still = r[3].string!; special = r[4].string!; loosen = r[5].string!; acts = r[6].array
    }
}

private func nightRows() throws -> ([NightRow], [Act], [String]) {
    let f = try fixture("nights")
    let kinds = f["kinds"].array.map { Kind($0) }
    return (f["rows"].array.map { NightRow($0, kinds: kinds) }, f["acts"].array.map { Act(rawValue: $0.string!)! },
            f["classes"].array.map { $0.string! })
}

@Test func lampNights() throws {
    let (rows, _, _) = try nightRows()
    let code: [Special?: String] = [nil: "-", .sweetdew: "s", .diamond: "d", .still: "r"]
    var misses = Misses("lampNights")
    for r in rows {
        let nights = [LampNight(night: 1, date: r.sealed, kind: Rules.kindOfNight(natal: r.natal, r.sealed), still: Rules.isStillNight(natal: r.natal, r.sealed))]
            + Rules.lampNights(natal: r.natal, sealed: r.sealed)
        let still = nights.map { $0.still ? "1" : "0" }.joined()
        let special = nights.map { code[Rules.specialNight($0.date)]! }.joined()
        misses.check(nights.map(\.kind) == r.kinds && still == r.still && special == r.special
                     && nights.map(\.date) == (0..<7).map { Rules.addDays(r.sealed, $0) }, "\(r.sealed) natal \(r.natal)")
    }
    misses.expectNone(atLeast: 5_267)
}

@Test func loosen() throws {
    let (rows, _, classes) = try nightRows()
    var misses = Misses("loosenNight")
    for r in rows {
        let got = classes.map { String(Rules.loosenNight(natal: r.natal, sealed: r.sealed, cls: $0).night) }.joined()
        misses.check(got == r.loosen, "\(r.sealed) natal \(r.natal): \(got)")
    }
    misses.expectNone(atLeast: 5_267)
}

@Test func whenToAct() throws {
    let (rows, acts, _) = try nightRows()
    var misses = Misses("whenToAct")
    for r in rows {
        for (k, act) in acts.enumerated() {
            let p = Rules.whenToAct(natal: r.natal, sealed: r.sealed, act: act)
            let got: JSON = p.map { .array([.number(Double($0.night)), .number($0.best ? 1 : 0), .array($0.keepOff.map { .number(Double($0.night)) })]) } ?? .null
            misses.same(got, r.acts[k], "\(r.sealed) natal \(r.natal) \(act)")
            if let p, p.date != Rules.addDays(r.sealed, p.night - 1) { misses.check(false, "\(r.sealed): date of night \(p.night)") }
        }
    }
    misses.expectNone(atLeast: 26_335)
}

@Test func tonightOf() throws {
    let f = try fixture("tonight")
    var misses = Misses("tonightOf and tonightLine")
    for r in f["rows"].array {
        let t = Rules.tonightOf(TonightInput(natal: r[0].int!, sealed: r[1].day!, today: r[2].day!, loosen: r[3].int!,
                                             actDay: r[5].day, markDay: r[6].day))
        misses.same(json(t), r[7], "tonightOf \(r[0]) \(r[1]) \(r[2])")
        misses.same(tonightLine(t, act: r[4].string.flatMap(Act.init(rawValue:))), r[8], "tonightLine \(r[0]) \(r[1]) \(r[2])")
    }
    misses.expectNone(atLeast: 3_240)
}

@Test func tonightLineFlagSpace() throws {
    let f = try fixture("tonight")
    let pool = f["pool"].array.map { $0.string! }
    let lines = f["lines"].array.map { $0.int! }
    let o = f["order"]
    let planActs: [Act?] = o["planAct"].array.map { $0.string.flatMap(Act.init(rawValue:)) }
    let specials: [Special?] = o["special"].array.map { $0.string.flatMap(Special.init(rawValue:)) }
    var misses = Misses("tonightLine over its flag space")
    var i = 0
    for kind in o["kind"].array.map({ Kind($0) }) {
        for still in [false, true] { for gives in [false, true] { for act in [false, true] {
            for special in specials { for actEve in [false, true] { for markEve in [false, true] { for markToday in [false, true] {
                for planAct in planActs {
                    let t = Tonight(night: 1, kind: kind, still: still, special: special, gives: gives, phase: .before, act: act,
                                    actEve: actEve, markToday: markToday, markEve: markEve)
                    let got = tonightLine(t, act: planAct)
                    misses.check(got.unicodeScalars.elementsEqual(pool[lines[i]].unicodeScalars), "#\(i) \(kind) \(still) \(gives) \(act): \(got)")
                    i += 1
                }
            } } } }
        } } }
    }
    #expect(i == lines.count)
    misses.expectNone(atLeast: 12_672)
}
