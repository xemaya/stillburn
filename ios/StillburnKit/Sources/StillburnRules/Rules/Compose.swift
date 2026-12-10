// Pure parts of reading.js, asking.js and mark.js (A; architecture.md 3.3; fixture: readings.json).
// The reading's value types live here (critic R3), with the JS key names, so Compose can build them and the phone
// file can store them. A field is optional exactly where the web writes null. S0 stub: the types with public
// memberwise inits, and Compose's declarations.

import Foundation

/// Moved from 3.11; `birth` never leaves the phone.
public struct Chart: Codable, Equatable, Sendable {
    public var birth: DayKey
    public var natal: Int
    public var guardian: GuardianKey
    public init(birth: DayKey, natal: Int, guardian: GuardianKey) { self.birth = birth; self.natal = natal; self.guardian = guardian }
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
    public static func reading(_ i: ComposeInput) -> ComposedReading { fatalError("stream A") }
    public static func actNight(natal: Int, sealed: DayKey, act: Act, loosen: Loosen) -> ReadingWhen { fatalError("stream A") }
    /// asking.js: nil for a plain knot.
    public static func markFor(plan: Plan, sealed: DayKey) -> String? { fatalError("stream A") }
    public static func markOf(plan: Plan?, reading: ComposedReading, chart: Chart, sealed: DayKey) -> MarkGlyph? { fatalError("stream A") }
    /// Nil when any part is missing.
    public static func markOfLamp(mark: ReadingMark?, lot: ReadingLot?, chart: Chart?) -> MarkGlyph? { fatalError("stream A") }
}
