// The rules facade: the 49 rules.js exports (A; architecture.md 3.3). S0 stub: declarations only, so every
// stream compiles alone. Each body traps until A ports it against the fixtures.

import Foundation

public struct SkeletonInput: Codable, Equatable, Sendable {
    public var door: Door
    public var shadowKey: ShadowKey
    public var line: String
    public var natal: Int
    public var sealed: DayKey
    public init(door: Door, shadowKey: ShadowKey, line: String, natal: Int, sealed: DayKey) {
        self.door = door; self.shadowKey = shadowKey; self.line = line; self.natal = natal; self.sealed = sealed
    }
}

public struct Skeleton: Codable, Equatable, Sendable {
    public let door: Door
    public let shadow: ShadowKey
    public let cls: String
    public let lot: Lot
    public let block: Block
    public let candidates: [Remedy]
    public let tonight: Int
    public let kind: Kind
    public let special: Special?
    public let still: Bool
    public let loosen: Loosen
    public init(door: Door, shadow: ShadowKey, cls: String, lot: Lot, block: Block, candidates: [Remedy], tonight: Int,
                kind: Kind, special: Special?, still: Bool, loosen: Loosen) {
        self.door = door; self.shadow = shadow; self.cls = cls; self.lot = lot; self.block = block; self.candidates = candidates
        self.tonight = tonight; self.kind = kind; self.special = special; self.still = still; self.loosen = loosen
    }
}

public enum Rules {
    /// 27 keys, index = mansion number (cluster = 0).
    public static let mansions: [String] = { fatalError("stream A") }()
    /// Byte for byte ("Orion's Belt", straight apostrophe).
    public static let mansionStars: [String] = { fatalError("stream A") }()
    /// "The Well"
    public static func mansionName(_ i: Int) -> String { fatalError("stream A") }
    public static func addDays(_ c: DayKey, _ n: Int) -> DayKey { fatalError("stream A") }
    public static func dayKey(_ c: DayKey) -> String { fatalError("stream A") }
    /// Years 0000-0099 -> nil, as the web.
    public static func parseDayKey(_ s: String) -> DayKey? { fatalError("stream A") }
    public static func daysBetween(_ a: DayKey, _ b: DayKey) -> Int { fatalError("stream A") }
    /// 0 = Sunday.
    public static func weekdayOf(_ c: DayKey) -> Int { fatalError("stream A") }
    public static func mansionOf(_ c: DayKey) -> Int { fatalError("stream A") }
    /// Internal: never shown, never public.
    static func branchOf(_ c: DayKey) -> Int { fatalError("stream A") }
    public static func chartOf(birth: DayKey) -> (natal: Int, guardian: GuardianKey) { fatalError("stream A") }
    public static func steps(_ natal: Int, _ day: Int) -> Int { fatalError("stream A") }
    public static func kindOf(_ s: Int) -> Kind { fatalError("stream A") }
    public static func kindOfNight(natal: Int, _ c: DayKey) -> Kind { fatalError("stream A") }
    public static func specialNight(_ c: DayKey) -> Special? { fatalError("stream A") }
    public static func isStillNight(natal: Int, _ c: DayKey) -> Bool { fatalError("stream A") }
    public static func gradeOf(body: Int, use: Int) -> Grade { fatalError("stream A") }
    public static func matterNumber(_ line: String) -> Int { fatalError("stream A") }
    public static func castLot(_ i: LotInput) -> Lot { fatalError("stream A") }
    public static func lotFor(sealed: DayKey, natal: Int, line: String) -> Lot { fatalError("stream A") }
    public static func shadowOf(_ door: Door, _ key: ShadowKey) -> Shadow? { fatalError("stream A") }
    public static func blockFor(_ s: Shadow, _ g: Grade) -> Block { fatalError("stream A") }
    public static func chooseRemedy(candidates: [Remedy], object: WarmObject?, pick: Remedy?, still: Bool) -> (remedy: Remedy, foretold: Bool) {
        fatalError("stream A")
    }
    public static func loosenNight(natal: Int, sealed: DayKey, cls: String) -> Loosen { fatalError("stream A") }
    public static func lampNights(natal: Int, sealed: DayKey) -> [LampNight] { fatalError("stream A") }
    public static func whenToAct(natal: Int, sealed: DayKey, act: Act) -> ActPick? { fatalError("stream A") }
    public static func tonightOf(_ i: TonightInput) -> Tonight { fatalError("stream A") }
    public static func betweenOf(_ hers: Int, _ theirs: Int) -> Between { fatalError("stream A") }
    public static func currentOf(_ b: Between) -> Current { fatalError("stream A") }
    public static func skeleton(_ i: SkeletonInput) throws -> Skeleton { fatalError("stream A") }
    public static func moonAge(_ at: Date) -> Double { fatalError("stream A") }
    public static func moonPhase(_ at: Date) -> String { fatalError("stream A") }
    public static func isFullMoon(_ at: Date) -> Bool { fatalError("stream A") }
    public static func holidayOf(_ c: DayKey) -> Holiday? { fatalError("stream A") }
    public static func guessDoor(_ at: Date, in zone: TimeZone) -> Door { fatalError("stream A") }
    // isAdult and birthYears (native: age-day) are in NativeRules.swift.
}
