// What the phone keeps (architecture.md 3.11). It keeps the web's `stillburn.v1` JSON keys, so a web-shaped file
// (walk seeds, the oracle's localStorage) reads as it is. Changes only through the lead. Her told words, the gift
// words, the probe answers and their birth date are never part of it.

import Foundation
import StillburnRules

nonisolated public struct PhoneState: Codable, Equatable, Sendable {
    public var v: Int = 1
    public var warm: Warm?
    public var chart: Chart?
    public var invited: Bool?
    public var lamp: StoredLamp?
    public var past: [PastLamp]?
    // The main screen (home.js, main.js 51d7779; C).
    /// The civil day she was last on the main screen.
    public var seen: DayKey?
    /// The dust left on the card that day (dust.js level, 0...3): back the same day, it is still there.
    public var dust: Int?
    /// She has cleared thick dust once: no hint after that.
    public var dustLearned: Bool?
    /// The main screen has been shown once: the first note is said only before.
    public var homeSeen: Bool?
    /// The day the full moon's flowers fell, so they fall once that day.
    public var flowersDay: DayKey?
    /// Started over on purpose (?reset): the server's guardian is not taken back until the new run has its own.
    public var fresh: Bool?

    public init() {}

    enum CodingKeys: String, CodingKey { case v, warm, chart, invited, lamp, past, seen, dust, dustLearned, homeSeen, flowersDay, fresh }

    /// A file without `v` is version 1, as the web's.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = try c.decodeIfPresent(Int.self, forKey: .v) ?? 1
        warm = try c.decodeIfPresent(Warm.self, forKey: .warm)
        chart = try c.decodeIfPresent(Chart.self, forKey: .chart)
        invited = try c.decodeIfPresent(Bool.self, forKey: .invited)
        lamp = try c.decodeIfPresent(StoredLamp.self, forKey: .lamp)
        past = try c.decodeIfPresent([PastLamp].self, forKey: .past)
        seen = try c.decodeIfPresent(DayKey.self, forKey: .seen)
        dust = try c.decodeIfPresent(Int.self, forKey: .dust)
        dustLearned = try c.decodeIfPresent(Bool.self, forKey: .dustLearned)
        homeSeen = try c.decodeIfPresent(Bool.self, forKey: .homeSeen)
        flowersDay = try c.decodeIfPresent(DayKey.self, forKey: .flowersDay)
        fresh = try c.decodeIfPresent(Bool.self, forKey: .fresh)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(v, forKey: .v)
        try c.encodeIfPresent(warm, forKey: .warm)
        try c.encodeIfPresent(chart, forKey: .chart)
        try c.encodeIfPresent(invited, forKey: .invited)
        try c.encodeIfPresent(lamp, forKey: .lamp)
        try c.encodeIfPresent(past, forKey: .past)
        try c.encodeIfPresent(seen, forKey: .seen)
        try c.encodeIfPresent(dust, forKey: .dust)
        try c.encodeIfPresent(dustLearned, forKey: .dustLearned)
        try c.encodeIfPresent(homeSeen, forKey: .homeSeen)
        try c.encodeIfPresent(flowersDay, forKey: .flowersDay)
        try c.encodeIfPresent(fresh, forKey: .fresh)
    }
}

nonisolated public struct Warm: Codable, Equatable, Sendable {
    public var bucket: BreathBucket
    public var ms: Double
    public var object: WarmObject
    public var first: WarmObject?
    public var switched: Bool
    public init(bucket: BreathBucket, ms: Double, object: WarmObject, first: WarmObject?, switched: Bool) {
        self.bucket = bucket
        self.ms = ms
        self.object = object
        self.first = first
        self.switched = switched
    }
}

// Chart and the Reading* value types are declared in StillburnRules (3.3), so Compose can build them.

nonisolated public struct StoredLamp: Codable, Equatable, Sendable {
    // native: pending-lamp
    /// The outbox refers to it. The web's JSON has no `local`: init(from:) gives a lamp decoded without one a fresh
    /// UUID, so a web-shaped `stillburn.v1` (walk seeds, the oracle's localStorage) still reads (R3).
    public var local: UUID
    /// The server's id; null until lightLamp answers.
    public var id: String?
    public var night: Int
    public var lastDay: DayKey
    /// Epoch ms of the last evening.
    public var lastAt: Double
    /// "yes" | "no"; absent until the seventh question is answered.
    public var vow: String?
    public var reading: StoredReading

    public init(local: UUID = UUID(), id: String?, night: Int, lastDay: DayKey, lastAt: Double, vow: String?, reading: StoredReading) {
        self.local = local
        self.id = id
        self.night = night
        self.lastDay = lastDay
        self.lastAt = lastAt
        self.vow = vow
        self.reading = reading
    }

    enum CodingKeys: String, CodingKey { case local, id, night, lastDay, lastAt, vow, reading }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        local = try c.decodeIfPresent(UUID.self, forKey: .local) ?? UUID()
        id = try c.decodeIfPresent(String.self, forKey: .id)
        night = try c.decode(Int.self, forKey: .night)
        lastDay = try c.decode(DayKey.self, forKey: .lastDay)
        lastAt = try c.decode(Double.self, forKey: .lastAt)
        vow = try c.decodeIfPresent(String.self, forKey: .vow)
        reading = try c.decode(StoredReading.self, forKey: .reading)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(local, forKey: .local)
        try c.encode(id, forKey: .id)
        try c.encode(night, forKey: .night)
        try c.encode(lastDay, forKey: .lastDay)
        try c.encode(lastAt, forKey: .lastAt)
        try c.encodeIfPresent(vow, forKey: .vow)
        try c.encode(reading, forKey: .reading)
    }
}

/// map-flow-back 4.2, exactly, with JS key names: ComposedReading's fields, flat, plus plan, matter and mark (the web
/// stores `{...compose(...), plan, matter, mark}`). `mark` is null when the matter has no mark. Her told words (`text`)
/// are never part of it.
nonisolated public struct StoredReading: Codable, Equatable, Sendable {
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
    public var plan: Plan
    public var matter: String?
    public var mark: ReadingMark?

    public init(_ c: ComposedReading, plan: Plan, matter: String?, mark: ReadingMark?) {
        sealedDay = c.sealedDay; dateLabel = c.dateLabel; line = c.line; lot = c.lot; block = c.block
        blockName = c.blockName; verdict = c.verdict; special = c.special; still = c.still; loosen = c.loosen
        loosenText = c.loosenText; when = c.when; between = c.between; remedy = c.remedy; foretold = c.foretold
        guardianLine = c.guardianLine; bija = c.bija; byChart = c.byChart; door = c.door; shadow = c.shadow
        source = c.source
        self.plan = plan
        self.matter = matter
        self.mark = mark
    }

    public var composed: ComposedReading {
        ComposedReading(sealedDay: sealedDay, dateLabel: dateLabel, line: line, lot: lot, block: block, blockName: blockName,
                        verdict: verdict, special: special, still: still, loosen: loosen, loosenText: loosenText, when: when,
                        between: between, remedy: remedy, foretold: foretold, guardianLine: guardianLine, bija: bija,
                        byChart: byChart, door: door, shadow: shadow, source: source)
    }

    enum CodingKeys: String, CodingKey {
        case sealedDay, dateLabel, line, lot, block, blockName, verdict, special, still, loosen, loosenText, when, between
        case remedy, foretold, guardianLine, bija, byChart, door, shadow, source, plan, matter, mark
    }

    /// The web writes null where a field is empty; a missing key reads as null too.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sealedDay = try c.decode(DayKey.self, forKey: .sealedDay)
        dateLabel = try c.decode(String.self, forKey: .dateLabel)
        line = try c.decode(String.self, forKey: .line)
        lot = try c.decode(ReadingLot.self, forKey: .lot)
        block = try c.decode(Block.self, forKey: .block)
        blockName = try c.decode(String.self, forKey: .blockName)
        verdict = try c.decode([String].self, forKey: .verdict)
        special = try c.decodeIfPresent(String.self, forKey: .special)
        still = try c.decode(Bool.self, forKey: .still)
        loosen = try c.decode(Loosen.self, forKey: .loosen)
        loosenText = try c.decode(String.self, forKey: .loosenText)
        when = try c.decodeIfPresent(ReadingWhen.self, forKey: .when)
        between = try c.decodeIfPresent(ReadingBetween.self, forKey: .between)
        remedy = try c.decode(Remedy.self, forKey: .remedy)
        foretold = try c.decodeIfPresent(String.self, forKey: .foretold)
        guardianLine = try c.decode(String.self, forKey: .guardianLine)
        bija = try c.decode(String.self, forKey: .bija)
        byChart = try c.decode(String.self, forKey: .byChart)
        door = try c.decode(Door.self, forKey: .door)
        shadow = try c.decode(ShadowKey.self, forKey: .shadow)
        source = try c.decode(String.self, forKey: .source)
        plan = try c.decodeIfPresent(Plan.self, forKey: .plan) ?? .plain
        matter = try c.decodeIfPresent(String.self, forKey: .matter)
        mark = try c.decodeIfPresent(ReadingMark.self, forKey: .mark)
    }

    /// Nulls are written as null, as the web's JSON.stringify does.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(sealedDay, forKey: .sealedDay)
        try c.encode(dateLabel, forKey: .dateLabel)
        try c.encode(line, forKey: .line)
        try c.encode(lot, forKey: .lot)
        try c.encode(block, forKey: .block)
        try c.encode(blockName, forKey: .blockName)
        try c.encode(verdict, forKey: .verdict)
        try c.encode(special, forKey: .special)
        try c.encode(still, forKey: .still)
        try c.encode(loosen, forKey: .loosen)
        try c.encode(loosenText, forKey: .loosenText)
        try c.encode(when, forKey: .when)
        try c.encode(between, forKey: .between)
        try c.encode(remedy, forKey: .remedy)
        try c.encode(foretold, forKey: .foretold)
        try c.encode(guardianLine, forKey: .guardianLine)
        try c.encode(bija, forKey: .bija)
        try c.encode(byChart, forKey: .byChart)
        try c.encode(door, forKey: .door)
        try c.encode(shadow, forKey: .shadow)
        try c.encode(source, forKey: .source)
        try c.encode(plan, forKey: .plan)
        try c.encode(matter, forKey: .matter)
        try c.encode(mark, forKey: .mark)
    }
}

nonisolated public struct PastLamp: Codable, Equatable, Sendable {
    public var day: DayKey
    public var outcome: PastOutcome
    public init(day: DayKey, outcome: PastOutcome) { self.day = day; self.outcome = outcome }
}

/// How a past lamp ended, as the phone keeps it (S0 review C3). The web writes only returned or tied (lamp.js
/// archive); the phone also archives a lamp the server lapsed (Reconcile closeLocal, walks R02 and R06), so her next
/// lamp is not taken for her first. Decoded leniently: an outcome a later version writes reads as `unknown`.
/// CloseOutcome stays the wire's, for CloseRequest only.
nonisolated public enum PastOutcome: String, Codable, Sendable {
    case returned, tied, lapsed, unknown

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PastOutcome(rawValue: raw) ?? .unknown
    }

    public init(_ c: CloseOutcome) {
        switch c {
        case .returned: self = .returned
        case .tied: self = .tied
        }
    }
}
