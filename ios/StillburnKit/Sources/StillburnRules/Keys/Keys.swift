// Keys shared by the rules and the wire (architecture.md 3.1). Lines 1-100 of
// docs/rebuild/swift/StillburnAPIContract.swift, moved here unchanged apart from DayKey's Comparable,
// then the keys S0 adds (JS key names as raw values, so results compare as JSON) and Plan, moved from
// the contract and made Codable. Foundation only, nonisolated.
//
// From the contract's header: the wire contract between the native app and the Stillburn server
// (server/src/app.js). Foundation only, so it builds for macOS and iOS alike. Checked against JSON captured
// from the real server code (contract-fixtures/). Field names are the server's own; nothing here is renamed.

import Foundation

// MARK: - Enumerations (wire values; the server checks them against web/js/rules.js)

public enum Door: String, Codable, Sendable, CaseIterable { case work, love, family, myself }

/// Shadow cards. Valid only in these pairs (rules.js SHADOWS); anything else is 400 "input".
public enum ShadowKey: String, Codable, Sendable, CaseIterable {
    case above, beside, within, season, wontchoose, left, between, tight, wonthear, habit, fear, tired

    public static func valid(for door: Door) -> [ShadowKey] {
        switch door {
        case .work: return [.above, .beside, .within, .season]
        case .love: return [.wontchoose, .left, .between, .within]
        case .family: return [.tight, .wonthear, .within, .season]
        case .myself: return [.habit, .fear, .tired, .season]
        }
    }
}

public enum Block: String, Codable, Sendable, CaseIterable {
    case hiddenHand, drinker, twoTigers, knotWithin, crossedYear, lingering, hollow, redMouth, loneStar,
         heavyHope, oldKnot, overstayed, startled, lowOil, lowTide
}

public enum Grade: String, Codable, Sendable, CaseIterable { case helping, even, hand, drawn, tight }
public enum Remedy: String, Codable, Sendable, CaseIterable { case burn, seal, untie, lamp, sendoff, callback }
/// The object she took in the warm-up.
public enum WarmObject: String, Codable, Sendable, CaseIterable { case lamp, key, thread, paper }
public enum GuardianKey: String, Codable, Sendable, CaseIterable {
    case sahasrabhuja, akasagarbha, manjushri, samantabhadra, mahasthamaprapta, vairocana, acala, amitabha
}
public enum Route: String, Codable, Sendable { case knot, when, between }
public enum Act: String, Codable, Sendable { case speak, leave, mend, finish, begin }
public enum CloseOutcome: String, Codable, Sendable { case returned, tied }
public enum ProductID: String, Codable, Sendable, CaseIterable {
    case one = "stillburn.lamp.one", three = "stillburn.lamp.three"
    public var lamps: Int { self == .one ? 1 : 3 }
}

/// Response-only enumerations decode leniently: a value a newer server adds becomes `.unknown`
/// instead of failing the whole response.
public protocol LenientEnum: RawRepresentable, Decodable where RawValue == String { static var unknown: Self { get } }
public extension LenientEnum {
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .unknown
    }
}
public enum LampStatus: String, Sendable, LenientEnum { case lit, returned, tied, lapsed, unknown }
public enum Emotion: String, Sendable, LenientEnum { case anger, fear, worry, grief, shame, tired, other, unknown }
/// Where a line came from. The phone adds its own "local" (no consent / no model) and "offline" (no answer).
public enum LineSource: String, Sendable, LenientEnum { case model, template, unknown }
/// What the stars are not asked (bounds.js DECLINES). Unknown kinds are still turned away.
public enum DeclineKind: String, Sendable, LenientEnum { case health, legal, pregnancy, bets, finding, harm, unknown }

// MARK: - Days

/// A civil day as the wire carries it: "YYYY-MM-DD", read and checked as rules.js parseDayKey does (S0 review A6):
/// the pattern /^(\d{4})-(\d{2})-(\d{2})$/ (ASCII digits only, nothing before or after), and a real day of the
/// proleptic Gregorian calendar, as Date.UTC counts them (1582-10-05...14 are days). Years 0000...0099 never parse:
/// Date.UTC reads them as 1900...1999, so they fail the web's round trip. No Foundation calendar is involved.
public struct DayKey: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let y: Int, m: Int, d: Int

    /// A day the web can name: years 100...9999 (the four-digit pattern, less the years Date.UTC moves), months 1...12,
    /// and a day that month has in the proleptic Gregorian calendar.
    public init?(y: Int, m: Int, d: Int) {
        guard (100...9999).contains(y), (1...12).contains(m), d >= 1, d <= DayKey.length(year: y, month: m) else { return nil }
        self.y = y; self.m = m; self.d = d
    }

    /// rules.js parseDayKey.
    public init?(_ s: String) {
        let u = Array(s.utf8)
        guard u.count == 10, u[4] == UInt8(ascii: "-"), u[7] == UInt8(ascii: "-") else { return nil }
        func number(_ r: Range<Int>) -> Int? {
            var n = 0
            for i in r {
                guard u[i] >= UInt8(ascii: "0"), u[i] <= UInt8(ascii: "9") else { return nil }
                n = n * 10 + Int(u[i] - UInt8(ascii: "0"))
            }
            return n
        }
        guard let y = number(0..<4), let m = number(5..<7), let d = number(8..<10) else { return nil }
        self.init(y: y, m: m, d: d)
    }

    public var description: String {
        func pad(_ n: Int, _ w: Int) -> String {
            let s = String(n)
            return String(repeating: "0", count: max(0, w - s.count)) + s
        }
        return pad(y, 4) + "-" + pad(m, 2) + "-" + pad(d, 2)
    }

    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let k = DayKey(s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a day key: \(s)"))
        }
        self = k
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer(); try c.encode(description)
    }

    /// Days since 1970-01-01 in the proleptic Gregorian calendar: Date.UTC(y, m - 1, d) / 86400000.
    public var epochDay: Int {
        let yy = m <= 2 ? y - 1 : y
        let era = (yy >= 0 ? yy : yy - 399) / 400
        let yoe = yy - era * 400
        let doy = (153 * ((m + 9) % 12) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    /// rules.js daysBetween(a, b): b minus a, in whole days.
    public static func daysBetween(_ a: DayKey, _ b: DayKey) -> Int { b.epochDay - a.epochDay }

    /// Calendar order (S0): year, then month, then day.
    public static func < (a: DayKey, b: DayKey) -> Bool { (a.y, a.m, a.d) < (b.y, b.m, b.d) }

    static func length(year y: Int, month m: Int) -> Int {
        switch m {
        case 2: return (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }
}

// MARK: - Added by S0 (architecture.md 3.1; JS key names as raw values, so results compare as JSON)

/// The kind of a night: rules.js KIND_NAMES keys (`breaking` is the JS key for Break).
public enum Kind: String, Codable, Sendable, CaseIterable { case origin, bloom, ebb, ease, edge, ripen, breaking, friend, kin, echo, seed }
/// rules.js specialNight.
public enum Special: String, Codable, Sendable { case still, diamond, sweetdew }
/// rules.js holidayOf.
public enum Holiday: String, Codable, Sendable { case valentine, gathering, solstice }
/// copy.js BREATH keys.
public enum BreathBucket: String, Codable, Sendable, CaseIterable { case flash, short, even, deep, long }
/// rules.js currentOf.
public enum Current: String, Codable, Sendable { case still, old, forming, both, toHer, fromHer }
/// Where tonight falls against the night the lamp gives (rules.js tonightOf).
public enum Phase: String, Codable, Sendable { case before, gives, after }
/// Her answer at the night's opener (lamp.js).
public enum NightAnswer: String, Codable, Sendable { case worse, better, same }
/// where.js countries with their own help lines; `other` shows the directory.
public enum HelpCountry: String, Codable, Sendable { case US, GB, CA, AU, IE, NZ, other }
/// A point in a unit square or in points, as the JS `{x, y}`.
public struct Point2: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// What the guardian will bring (oracle.js planOf, normalised again as asking.js planFrom does).
/// Moved from the contract and made Codable with the JS keys {route, act, occasion, occasionInDays}; decoding
/// goes through the normalising init, and encoding writes `act` and `occasionInDays` as null when absent, as the web.
public struct Plan: Codable, Equatable, Sendable {
    public let route: Route, act: Act?, occasion: Bool, occasionInDays: Int?
    public static let plain = Plan(route: .knot, act: nil, occasion: false, occasionInDays: nil)
    public init(route: Route, act: Act?, occasion: Bool, occasionInDays: Int?) {
        let a = route == .when ? act : nil
        self.route = route == .when && a == nil ? .knot : route
        self.act = a
        self.occasion = occasion
        self.occasionInDays = occasion ? occasionInDays.flatMap { (0...30).contains($0) ? $0 : nil } : nil
    }
    enum CodingKeys: String, CodingKey { case route, act, occasion, occasionInDays }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(route: try c.decode(Route.self, forKey: .route), act: try c.decodeIfPresent(Act.self, forKey: .act),
                  occasion: try c.decodeIfPresent(Bool.self, forKey: .occasion) ?? false,
                  occasionInDays: try c.decodeIfPresent(Int.self, forKey: .occasionInDays))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(route, forKey: .route)
        try c.encode(act, forKey: .act)
        try c.encode(occasion, forKey: .occasion)
        try c.encode(occasionInDays, forKey: .occasionInDays)
    }
}
