// Pure parts of reading.js, asking.js and mark.js (A; architecture.md 3.3; fixture: readings.json).
// The reading's value types live here (critic R3), with the JS key names, so Compose can build them and the phone
// file can store them. A field is optional exactly where the web writes null. Each Compose function carries its js
// marker; proved by readings.json, marks.json and StillburnParity.

import Foundation

/// Moved from 3.11; `birth` never leaves the phone. Nil when the chart came back from the account after the phone lost
/// what it kept: the server knows her guardian and star, never the birth date (main.js boot).
public struct Chart: Codable, Equatable, Sendable {
    public var birth: DayKey?
    public var natal: Int
    public var guardian: GuardianKey
    public init(birth: DayKey?, natal: Int, guardian: GuardianKey) { self.birth = birth; self.natal = natal; self.guardian = guardian }
}

public struct ReadingLot: Codable, Equatable, Sendable {
    public var number, upper, lower, moving: Int
    public var lines: [Int]
    public var grade: Grade
    public var name: String
    public var poem: [String]
    public var gradeName: String
    public var clause: String
    public init(number: Int, upper: Int, lower: Int, moving: Int, lines: [Int], grade: Grade, name: String, poem: [String],
                gradeName: String, clause: String) {
        self.number = number; self.upper = upper; self.lower = lower; self.moving = moving; self.lines = lines; self.grade = grade
        self.name = name; self.poem = poem; self.gradeName = gradeName; self.clause = clause
    }
}

/// reading.js actNight: night, day and kind are null when the stars give no night for the act (`NIGHTS.none`).
public struct ReadingWhen: Codable, Equatable, Sendable {
    public var act: Act
    public var night: Int?
    public var day: DayKey?
    public var kind: Kind?
    public var meta: String
    public var lines: [String]
    public init(act: Act, night: Int?, day: DayKey?, kind: Kind?, meta: String, lines: [String]) {
        self.act = act; self.night = night; self.day = day; self.kind = kind; self.meta = meta; self.lines = lines
    }
}

/// `{...betweenOf(hers, theirs), meta, lines}`. Their star itself is never kept.
public struct ReadingBetween: Codable, Equatable, Sendable {
    public var x: Kind
    public var y: Kind
    public var meta: String
    public var lines: [String]
    public init(x: Kind, y: Kind, meta: String, lines: [String]) { self.x = x; self.y = y; self.meta = meta; self.lines = lines }
}

/// What the lamp keeps of the mark (main.js: `mark && {label, day}`); `day` is null for a mark without a date.
public struct ReadingMark: Codable, Equatable, Sendable {
    public var label: String
    public var day: DayKey?
    public init(label: String, day: DayKey?) { self.label = label; self.day = day }
}

/// The `r` of reading.js turnAndRead: the server's reading, or the phone's own (`source` "offline" or "local").
/// (The server's answer itself is StillburnWire's `ReadingSlotsDTO`.)
public struct ReadingSlots: Codable, Equatable, Sendable {
    public var block: Block?
    public var focus: String?
    public var line: String?
    public var source: String
    public var remedy: Remedy
    public var foretold: Bool
    public init(block: Block?, focus: String?, line: String?, source: String, remedy: Remedy, foretold: Bool) {
        self.block = block; self.focus = focus; self.line = line; self.source = source; self.remedy = remedy; self.foretold = foretold
    }
}

public struct ComposeInput: Codable, Equatable, Sendable {
    public var sk: Skeleton
    public var r: ReadingSlots
    public var chart: Chart
    public var object: WarmObject?
    public var sealed: DayKey
    public var line: String
    public var plan: Plan?
    public var between: Between?
    public init(sk: Skeleton, r: ReadingSlots, chart: Chart, object: WarmObject?, sealed: DayKey, line: String, plan: Plan?,
                between: Between?) {
        self.sk = sk; self.r = r; self.chart = chart; self.object = object; self.sealed = sealed; self.line = line
        self.plan = plan; self.between = between
    }
}

/// compose()'s object, field for field. `special` is the SPECIAL sentence, not its key.
public struct ComposedReading: Codable, Equatable, Sendable {
    public var sealedDay: DayKey
    public var dateLabel: String
    public var line: String
    public var lot: ReadingLot
    public var block: Block
    public var blockName: String
    public var verdict: [String]
    public var special: String?
    public var still: Bool
    public var loosen: Loosen
    public var loosenText: String
    public var when: ReadingWhen?
    public var between: ReadingBetween?
    public var remedy: Remedy
    public var foretold: String?
    public var guardianLine: String
    public var bija: String
    public var byChart: String
    public var door: Door
    public var shadow: ShadowKey
    public var source: String
    public init(sealedDay: DayKey, dateLabel: String, line: String, lot: ReadingLot, block: Block, blockName: String,
                verdict: [String], special: String?, still: Bool, loosen: Loosen, loosenText: String, when: ReadingWhen?,
                between: ReadingBetween?, remedy: Remedy, foretold: String?, guardianLine: String, bija: String,
                byChart: String, door: Door, shadow: ShadowKey, source: String) {
        self.sealedDay = sealedDay; self.dateLabel = dateLabel; self.line = line; self.lot = lot; self.block = block
        self.blockName = blockName; self.verdict = verdict; self.special = special; self.still = still; self.loosen = loosen
        self.loosenText = loosenText; self.when = when; self.between = between; self.remedy = remedy; self.foretold = foretold
        self.guardianLine = guardianLine; self.bija = bija; self.byChart = byChart; self.door = door; self.shadow = shadow
        self.source = source
    }
}

/// mark.js markOf / markOfLamp: `{bija, lot, natal, label, day, stamp}` (lot reduced to what drawMark reads).
public struct MarkGlyph: Codable, Equatable, Sendable {
    public var bija: String
    public var lines: [Int]
    public var moving: Int
    public var natal: Int
    public var label: String
    public var day: DayKey?
    /// "FRIDAY · DEC 11" source, or the label.
    public var stamp: String
    public init(bija: String, lines: [Int], moving: Int, natal: Int, label: String, day: DayKey?, stamp: String) {
        self.bija = bija; self.lines = lines; self.moving = moving; self.natal = natal; self.label = label; self.day = day
        self.stamp = stamp
    }
}

public enum Compose {
    // js: reading.js#compose 5cd09ef2
    /// The reading, from the skeleton, the server's slots (or the phone's own) and her chart. A slot the server left
    /// empty falls back to the rules: the block to the skeleton's, the focus and the model's line to nothing.
    public static func reading(_ i: ComposeInput) -> ComposedReading {
        let sk = i.sk, r = i.r, chart = i.chart, sealed = i.sealed
        let block = r.block ?? sk.block
        let words = LOTS[sk.lot.number]
        let g = GUARDIANS[chart.guardian]
        let lot = ReadingLot(number: sk.lot.number, upper: sk.lot.upper, lower: sk.lot.lower, moving: sk.lot.moving, lines: sk.lot.lines,
                             grade: sk.lot.grade, name: words[0], poem: [words[1], words[2]], gradeName: GRADES[sk.lot.grade],
                             clause: GRADE_CLAUSES[sk.lot.grade])
        let focus = r.focus.flatMap { $0.isEmpty ? nil : $0 }
        let when = i.plan.flatMap { p in p.route == .when ? p.act.map { actNight(natal: chart.natal, sealed: sealed, act: $0, loosen: sk.loosen) } : nil }
        let between = i.between.map { b -> ReadingBetween in
            let c = Rules.currentOf(b)
            return ReadingBetween(x: b.x, y: b.y, meta: BETWEEN.meta, lines: [BETWEEN.falls(b), "\(BETWEEN.current[c]) \(BETWEEN.stand[c])"])
        }
        return ComposedReading(
            sealedDay: sealed,
            dateLabel: "\(INLINE.monthsShort[sealed.m - 1]) \(sealed.d)",
            line: i.line,
            lot: lot,
            block: block,
            blockName: BLOCK_NAMES[block] + (focus.map { " " + $0 } ?? ""),
            verdict: [BLOCK_LINES[block], WHY_NOW[sk.kind], r.line ?? ""].filter { !$0.isEmpty },
            special: sk.special.flatMap { $0 == .still ? nil : SPECIAL[$0] },
            still: sk.still,
            loosen: sk.loosen,
            loosenText: loosenLine(sk.loosen),
            when: when,
            between: between,
            remedy: r.remedy,
            foretold: r.foretold ? i.object.map(READING.foretold) : nil,
            guardianLine: replaceFirst(g.stand, "{block}", with: BLOCK_NAMES[block]),
            bija: g.bija,
            byChart: READING.byChart(chart.natal, sk.tonight, sk.kind),
            door: sk.door,
            shadow: sk.shadow,
            source: r.source)
    }

    // js: reading.js#actNight d83ce2b4
    /// The night the stars choose for her act and what it is, or NIGHTS.none when no night of the seven is for it.
    public static func actNight(natal: Int, sealed: DayKey, act: Act, loosen: Loosen) -> ReadingWhen {
        guard let pick = Rules.whenToAct(natal: natal, sealed: sealed, act: act) else {
            return ReadingWhen(act: act, night: nil, day: nil, kind: nil, meta: NIGHTS.meta(act), lines: [NIGHTS.none])
        }
        let gives = pick.night == loosen.night
        let why = [NIGHTS.why(pick), NIGHTS.keepOff(pick.keepOff)].filter { !$0.isEmpty }.joined(separator: " ")
        return ReadingWhen(act: act, night: pick.night, day: pick.date, kind: pick.kind, meta: NIGHTS.meta(act),
                           lines: [NIGHTS.on(act, pick, gives), why])
    }

    // js: asking.js#markFor f6eb3953
    /// The mark's label: for the day she walks in, or for the night the stars chose for her act; nil for a plain knot.
    public static func markFor(plan: Plan, sealed: DayKey) -> String? {
        if plan.occasion {
            switch plan.occasionInDays {
            case 0?: return INLINE.forToday
            case 1?: return INLINE.forTomorrow
            case let d? where d >= 2 && d <= 6: return INLINE.forDay(INLINE.weekdays[Rules.weekdayOf(Rules.addDays(sealed, d))])
            default: return INLINE.forTheDayYouWalkIn
            }
        }
        if plan.route == .when, let act = plan.act { return INLINE.forTheNightYou(ACT_VERBS[act]) }
        return nil
    }

    // js: mark.js#stampOf 628a8e65
    /// "Friday · Dec 11" under the mark, or its label when it has no date.
    static func stampOf(_ date: DayKey?, _ label: String) -> String {
        guard let d = date else { return label }
        return "\(INLINE.weekdays[Rules.weekdayOf(d)]) \u{B7} \(INLINE.monthsShort[d.m - 1]) \(d.d)"
    }

    // js: mark.js#markOf e652592f
    /// The mark for this matter, if it has one: dated by the occasion, or by the night the stars chose for her act.
    /// An occasion with no day, on a when route, takes the act's night, as the web does.
    public static func markOf(plan: Plan?, reading: ComposedReading, chart: Chart, sealed: DayKey) -> MarkGlyph? {
        guard let plan, let label = markFor(plan: plan, sealed: sealed) else { return nil }
        var date: DayKey?
        if plan.occasion, let d = plan.occasionInDays { date = Rules.addDays(sealed, d) }
        else if plan.route == .when, let day = reading.when?.day { date = day }
        return MarkGlyph(bija: GUARDIANS[chart.guardian].bija, lines: reading.lot.lines, moving: reading.lot.moving, natal: chart.natal,
                         label: label, day: date, stamp: stampOf(date, label))
    }

    // js: mark.js#markOfLamp e737e1e1
    /// The mark of the lamp she keeps, made again from what the lamp kept (its lot, the mark's label and day) and her
    /// chart. Nil when the lamp was given no mark (or an empty label), or the lot or the chart is missing.
    public static func markOfLamp(mark: ReadingMark?, lot: ReadingLot?, chart: Chart?) -> MarkGlyph? {
        guard let m = mark, !m.label.isEmpty, let lot, let chart else { return nil }
        return MarkGlyph(bija: GUARDIANS[chart.guardian].bija, lines: lot.lines, moving: lot.moving, natal: chart.natal, label: m.label,
                         day: m.day, stamp: stampOf(m.day, m.label))
    }

    /// String.prototype.replace with a string pattern: the first place only, unit for unit. (The replacements here hold
    /// no '$', so JS reads them as they are.)
    static func replaceFirst(_ s: String, _ needle: String, with r: String) -> String {
        let h = Array(s.utf8), n = Array(needle.utf8)
        guard let i = Safety.find(h, n, from: 0) else { return s }
        return String(decoding: h[..<i] + Array(r.utf8) + h[(i + n.count)...], as: UTF8.self)
    }
}
