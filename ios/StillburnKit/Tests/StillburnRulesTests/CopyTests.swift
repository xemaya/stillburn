// The words (copy.json): every static line of copy.js and the word tables of rules.js through the generated API, and
// every copy.js function over its inputs, against JavaScriptCore's output.

import Foundation
import Testing
@testable import StillburnRules

@Test func staticWords() throws {
    let f = try fixture("copy")["static"].object
    #expect(staticWordPaths.count == 1_007)
    #expect(Set(staticWordPaths) == Set(f.keys), "paths only in Swift: \(Set(staticWordPaths).subtracting(f.keys).sorted().prefix(5)); only in the fixture: \(Set(f.keys).subtracting(staticWordPaths).sorted().prefix(5))")
    var misses = Misses("static words")
    for p in staticWordPaths {
        let got: JSON
        switch staticWord(p) {
        case .s(let s)?: got = .string(s)
        case .n(let n)?: got = .number(n)
        case .null?: got = .null
        case nil: got = .string("(no word at \(p))")
        }
        misses.same(got, f[p] ?? .string("(not in the fixture)"), p)
    }
    misses.expectNone(atLeast: 1_007)
}

@Test func wordFunctions() throws {
    let f = try fixture("copy")
    var misses = Misses("copy.js functions")
    var names = Set<String>()
    for r in f["functions"].array {
        let name = r[0].string!, a = r[1]
        names.insert(name)
        func s(_ k: String) -> String { a[k].string! }
        func n(_ k: String) -> Int { a[k].int! }
        func act() -> Act { Act(rawValue: s("act"))! }
        let got: JSON
        switch name {
        case "arrivalLine":
            got = .string(arrivalLine(hour: n("hour"), weekday: n("weekday"), holiday: a["holiday"].string.flatMap(Holiday.init(rawValue:)),
                                      fullMoon: a["fullMoon"].bool!))
        case "breathOf": got = .string(breathOf(a["ms"].number!).key.rawValue)
        case "hesitationLine":
            got = hesitationLine(ms: a["ms"].number!, first: a["first"].string.flatMap(WarmObject.init(rawValue:)),
                                 taken: WarmObject(rawValue: s("taken"))!).map(JSON.string) ?? .null
        case "AI_NOTICE.what": got = .string(AI_NOTICE.what(s("p")))
        case "AI_NOTICE.kept": got = .string(AI_NOTICE.kept(s("p")))
        case "AI_NOTICE.ai": got = .string(AI_NOTICE.ai(s("p")))
        case "KEEPING.aiOn": got = .string(KEEPING.aiOn(s("p")))
        case "PLAN.when": got = .string(PLAN.when(act()))
        case "NIGHTS.meta": got = .string(NIGHTS.meta(act()))
        case "TONIGHT.act": got = .string(TONIGHT.act(act()))
        case "TONIGHT.actGives": got = .string(TONIGHT.actGives(act()))
        case "TONIGHT.actEve": got = .string(TONIGHT.actEve(act()))
        case "PLAN.mark": got = .string(PLAN.mark(s("day")))
        case "MARK.give": got = .string(MARK.give(s("label")))
        case "MARK.again": got = .string(MARK.again(s("label")))
        case "mansionName": got = .string(Rules.mansionName(n("m")))
        case "TURN.born": got = .string(TURN.born(n("m")))
        case "TURN.tonight": got = .string(TURN.tonight(n("m")))
        case "BETWEEN.theirs": got = .string(BETWEEN.theirs(n("m")))
        case "TURN.forYou": got = .string(TURN.forYou(Kind(a["kind"])))
        case "TONIGHT.kind": got = .string(TONIGHT.kind(Kind(a["kind"])))
        case "article": got = .string(article(s("word")))
        case "loosenLine": got = .string(loosenLine(Loosen(night: n("night"), kind: Kind(a["kind"]))))
        case "ordinal": got = .string(ordinal(n("n")))
        case "dayLabel": got = .string(dayLabel(a["day"].day!))
        case "NIGHTS.why":
            got = .string(NIGHTS.why(ActPick(night: 1, date: DayKey(y: 2026, m: 12, d: 10)!, kind: Kind(a["kind"]), still: false,
                                             best: a["best"].bool!, keepOff: [])))
        case "NIGHTS.on":
            let p = a["pick"]
            got = .string(NIGHTS.on(act(), ActPick(night: 5, date: p["date"].day!, kind: Kind(p["kind"]), still: p["still"].bool!, best: false,
                                                   keepOff: []), a["gives"].bool!))
        case "NIGHTS.keepOff":
            got = .string(NIGHTS.keepOff(a["list"].array.enumerated().map {
                LampNight(night: $0.offset + 2, date: $0.element["date"].day!, kind: Kind($0.element["kind"]), still: $0.element["still"].bool!)
            }))
        case "BETWEEN.falls": got = .string(BETWEEN.falls(Between(x: Kind(a["x"]), y: Kind(a["y"]))))
        case "READING.byChart": got = .string(READING.byChart(n("natal"), n("tonight"), Kind(a["kind"])))
        case "READING.foretold": got = .string(READING.foretold(WarmObject(rawValue: s("object"))!))
        case "LAMP.meta": got = .string(LAMP.meta(n("n")))
        case "compose.whyNow+special":
            got = .array([.string(WHY_NOW[Kind(a["kind"])]), a["special"].string.flatMap(Special.init(rawValue:)).map { .string(SPECIAL[$0]) } ?? .null])
        default: got = .string("(no port of \(name))")
        }
        misses.same(got, r[2], "\(name)(\(a))")
    }
    misses.expectNone(atLeast: 3_817)
    #expect(names.count == 33)
}

/// The names other streams read from Words by name (D's chrome, help sheet and Info.plist key). The web's own entries
/// are checked word for word by `staticWords`; this pins the names, and that the native drafts stay drafts in one place.
@Test func namesOtherStreamsRead() {
    let web = [CRISIS.title, CRISIS.body, CRISIS.emergencyName, CRISIS.danger, CRISIS.dangerElsewhere, CRISIS.everywhere,
               KEEPING.helpBody, BETWEEN.meta]
    #expect(web.allSatisfy { !$0.isEmpty })
    for p in ["CRISIS.title", "CRISIS.body", "CRISIS.emergencyName", "CRISIS.danger", "CRISIS.dangerElsewhere", "CRISIS.everywhere",
              "KEEPING.helpBody", "BETWEEN.meta"] {
        #expect(staticWordPaths.contains(p), "\(p) is a copy.js entry")
    }
    #expect(!NATIVE.disclosure.isEmpty && !NATIVE.photosAddUsage.isEmpty)
}
