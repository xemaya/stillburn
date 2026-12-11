// What StillburnParity compares (A; architecture.md 4.3): for each function, how a case is made, what the Swift port
// gives and what the web gives, both written as the web writes them (a day as {y, m, d}, a lot as its object). The
// four functions that read the local clock (civilOf, guessDoor, arrivalLine, arrivalMeta) run in each of the eleven
// zones; the rest run once.

import Foundation
import StillburnRules

/// One case: what went in, and what each side gave.
struct Case {
    let input: Value
    let swift: Value
    let js: Value
}

/// What a job works with: the web in its context, the zone its process runs in, and the inputs.
final class Bench {
    let oracle: JSOracle
    let zone: TimeZone
    let texts: Texts
    let instants: Instants
    let places = Places()

    init(oracle: JSOracle, zone: TimeZone, fixtures: URL) throws {
        self.oracle = oracle
        self.zone = zone
        texts = try Texts(fixtures: fixtures)
        instants = Instants(zone: zone)
    }
}

struct Probe {
    let name: String
    /// Reads the local clock: runs in each zone, in a process started in that zone.
    let zoned: Bool
    /// Rough cost of a case, to start the slow jobs first.
    let weight: Int
    let make: (inout Rand, Bench) throws -> Case

    init(_ name: String, zoned: Bool = false, weight: Int = 1, _ make: @escaping (inout Rand, Bench) throws -> Case) {
        self.name = name; self.zoned = zoned; self.weight = weight; self.make = make
    }

    /// A function of one text.
    static func text(_ name: String, weight: Int = 1, _ swift: @escaping (String) -> Value) -> Probe {
        Probe(name, weight: weight) { r, b in
            let t = b.texts.text(&r)
            return Case(input: .array([.string(t)]), swift: swift(t), js: try b.oracle.call(name, [.string(t)]))
        }
    }
}

// MARK: - The web's shapes

func web(_ d: DayKey) -> Value { .object(["y": .n(d.y), "m": .n(d.m), "d": .n(d.d)]) }

func web(_ l: Lot) -> Value {
    .object(["number": .n(l.number), "upper": .n(l.upper), "lower": .n(l.lower), "moving": .n(l.moving),
             "lines": .array(l.lines.map(Value.n)), "grade": .string(l.grade.rawValue)])
}

func web(_ l: Loosen) -> Value { .object(["night": .n(l.night), "kind": .string(l.kind.rawValue)]) }

func web(_ n: LampNight) -> Value {
    .object(["night": .n(n.night), "date": web(n.date), "kind": .string(n.kind.rawValue), "still": .bool(n.still)])
}

func web(_ p: ActPick) -> Value {
    .object(["night": .n(p.night), "date": web(p.date), "kind": .string(p.kind.rawValue), "still": .bool(p.still),
             "best": .bool(p.best), "keepOff": .array(p.keepOff.map(web))])
}

func web(_ t: Tonight) -> Value {
    .object(["night": .n(t.night), "kind": .string(t.kind.rawValue), "still": .bool(t.still), "special": .opt(t.special?.rawValue),
             "gives": .bool(t.gives), "phase": .string(t.phase.rawValue), "act": .bool(t.act), "actEve": .bool(t.actEve),
             "markToday": .bool(t.markToday), "markEve": .bool(t.markEve)])
}

// MARK: - The functions

let PROBES: [Probe] = [
    // The crisis check, the declines and the text they read.
    .text("flagsCrisis", weight: 20) { .bool(Safety.flagsCrisis($0)) },
    .text("normalised", weight: 3) { .string(Safety.normalised($0)) },
    .text("declineOf", weight: 30) { .opt(Bounds.declineOf($0)?.rawValue) },

    // The lot.
    .text("matterNumber") { .n(Rules.matterNumber($0)) },
    Probe("castLot") { r, b in
        let i = LotInput(yearBranch: r.int(1...12), lunarMonth: r.int(1...12), lunarDay: r.int(1...30), natal: r.int(1...27),
                         matter: r.int(1...12))
        let o: Value = .object(["yearBranch": .n(i.yearBranch), "lunarMonth": .n(i.lunarMonth), "lunarDay": .n(i.lunarDay),
                                "natal": .n(i.natal), "matter": .n(i.matter)])
        return Case(input: o, swift: web(Rules.castLot(i)), js: try b.oracle.call("castLot", [o]))
    },
    Probe("lotFor", weight: 2) { r, b in
        let sealed = r.day(), natal = r.natal(), line = b.texts.text(&r)
        let o: Value = .object(["sealed": web(sealed), "natal": .n(natal), "line": .string(line)])
        return Case(input: o, swift: web(Rules.lotFor(sealed: sealed, natal: natal, line: line)), js: try b.oracle.call("lotFor", [o]))
    },

    // The clock, in each zone.
    Probe("civilOf", zoned: true) { r, b in
        let ms = b.instants.next(&r)
        let boundary = r.chance(0.7) ? 4 : r.chance(0.5) ? 0 : r.int(0...23)
        let night = Civil.night(of: date(ms: ms), in: b.zone, boundaryHour: boundary)
        return Case(input: .array([.n(ms), .n(boundary)]), swift: web(night), js: try b.oracle.call("civilOf", [.n(ms), .n(boundary)]))
    },
    Probe("guessDoor", zoned: true) { r, b in
        let ms = b.instants.next(&r)
        return Case(input: .array([.n(ms)]), swift: .string(Rules.guessDoor(date(ms: ms), in: b.zone).rawValue),
                    js: try b.oracle.call("guessDoor", [.n(ms)]))
    },
    Probe("arrivalLine", zoned: true) { r, b in
        let ms = b.instants.next(&r)
        let holiday: Holiday? = r.chance(0.7) ? nil : r.pick([.valentine, .gathering, .solstice])
        let fullMoon = r.chance(0.2), weekday = r.int(0...6)
        let hour = Civil.clock(of: date(ms: ms), in: b.zone).hour
        let args: [Value] = [.n(ms), .opt(holiday?.rawValue), .bool(fullMoon), .n(weekday)]
        return Case(input: .array(args), swift: .string(arrivalLine(hour: hour, weekday: weekday, holiday: holiday, fullMoon: fullMoon)),
                    js: try b.oracle.call("arrivalLine", args))
    },
    Probe("arrivalMeta", zoned: true) { r, b in
        let ms = b.instants.next(&r)
        let weekday = r.int(0...6)
        let phase = r.chance(0.8) ? Rules.moonPhase(date(ms: ms)) : b.texts.text(&r)
        let c = Civil.clock(of: date(ms: ms), in: b.zone)
        let args: [Value] = [.n(ms), .n(weekday), .string(phase)]
        return Case(input: .array(args), swift: .string(arrivalMeta(hour: c.hour, minute: c.minute, weekday: weekday, phase: phase)),
                    js: try b.oracle.call("arrivalMeta", args))
    },

    // The nights.
    Probe("loosenNight") { r, b in
        let natal = r.natal(), sealed = r.day()
        let cls = r.chance(0.9) ? r.pick(["hand", "self", "season", "tie"]) : r.pick(["", "other", "Season", "hand ", "drawn"])
        let o: Value = .object(["natal": .n(natal), "sealed": web(sealed), "cls": .string(cls)])
        return Case(input: o, swift: web(Rules.loosenNight(natal: natal, sealed: sealed, cls: cls)), js: try b.oracle.call("loosenNight", [o]))
    },
    Probe("whenToAct") { r, b in
        let natal = r.natal(), sealed = r.day(), act = r.act()
        let o: Value = .object(["natal": .n(natal), "sealed": web(sealed), "act": .string(act.rawValue)])
        return Case(input: o, swift: Rules.whenToAct(natal: natal, sealed: sealed, act: act).map(web) ?? .null,
                    js: try b.oracle.call("whenToAct", [o]))
    },
    Probe("tonightOf") { r, b in
        let natal = r.natal(), sealed = r.day()
        let today = Rules.addDays(sealed, r.chance(0.85) ? r.int(0...8) : r.int(-2...12))
        let loosen = r.chance(0.85) ? r.int(2...7) : r.int(0...9)
        let actDay: DayKey? = r.chance(0.4) ? nil : Rules.addDays(sealed, r.int(0...9))
        let markDay: DayKey? = r.chance(0.4) ? nil : r.chance(0.9) ? Rules.addDays(sealed, r.int(-1...10)) : r.day()
        let i = TonightInput(natal: natal, sealed: sealed, today: today, loosen: loosen, actDay: actDay, markDay: markDay)
        let o: Value = .object(["natal": .n(natal), "sealed": web(sealed), "today": web(today), "loosen": .n(loosen),
                                "actDay": .opt(actDay?.description), "markDay": .opt(markDay?.description)])
        return Case(input: o, swift: web(Rules.tonightOf(i)), js: try b.oracle.call("tonightOf", [o]))
    },
    Probe("tonightLine") { r, b in
        let t = Tonight(night: r.int(1...9), kind: r.kind(), still: r.chance(0.3),
                        special: r.chance(0.6) ? nil : r.pick([.diamond, .sweetdew, .still]), gives: r.chance(0.3),
                        phase: r.pick([.before, .gives, .after]), act: r.chance(0.4), actEve: r.chance(0.3),
                        markToday: r.chance(0.3), markEve: r.chance(0.3))
        let act: Act? = r.chance(0.3) ? nil : r.act()
        let args: [Value] = [web(t), .opt(act?.rawValue)]
        return Case(input: .array(args), swift: .string(tonightLine(t, act: act)), js: try b.oracle.call("tonightLine", args))
    },

    // The moon, at any instant.
    Probe("moon") { r, b in
        let ms = b.instants.next(&r), d = date(ms: ms)
        return Case(input: .array([.n(ms)]), swift: .array([.number(Rules.moonAge(d)), .string(Rules.moonPhase(d)), .bool(Rules.isFullMoon(d))]),
                    js: try b.oracle.call("moon", [.n(ms)]))
    },

    // Where the help lines come from.
    Probe("countryOf") { r, b in
        let zone = b.places.zone(&r), langs = b.places.languages(&r)
        let args: [Value] = [.string(zone), .array(langs.map(Value.string))]
        return Case(input: .array(args), swift: .string(Where.countryOf(zone: zone, languages: langs).rawValue),
                    js: try b.oracle.call("countryOf", args))
    },

    // String.prototype as the port does it.
    .text("trim") { .string(JS.trim($0)) },
    .text("splitSpaces") { .array(JS.splitSpaces($0).map(Value.string)) },
    .text("lower") { .string(JS.lower($0)) },
    .text("upper") { .string(JS.upper($0)) },
    .text("length") { .n(JS.length($0)) },
]
