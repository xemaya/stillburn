// The random inputs of StillburnParity (A; architecture.md 4.3): texts mutated from the corpus the fixtures hold
// (the server's lists and eval texts), with random Unicode, whitespace and leetspeak; instants in a zone, with its
// DST changes and the quarter hours its clock turns on; days, lamps and nights; zones and language lists.
// Everything comes from one seeded stream, so a seed names its cases.

import Foundation
import StillburnRules

// MARK: - The stream

/// mulberry32, as make-fixtures uses it: small, fast and seedable.
struct Rand {
    private var a: UInt32
    init(seed: UInt32) { a = seed }

    mutating func next32() -> UInt32 {
        a = a &+ 0x6D2B_79F5
        var t = (a ^ (a >> 15)) &* (1 | a)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return t ^ (t >> 14)
    }

    /// A number in `r`, from 64 bits (the bias over ranges far below 2^64 is nil).
    mutating func int(_ r: ClosedRange<Int>) -> Int {
        let span = UInt64(r.upperBound - r.lowerBound) + 1
        return r.lowerBound + Int(next() % span)
    }

    mutating func chance(_ p: Double) -> Bool { Double(next32()) / 4_294_967_296 < p }

    mutating func pick<T>(_ list: [T]) -> T { list[int(0...(list.count - 1))] }
}

/// The stream of one job: the run's seed, the function and the zone, so each job's cases stay the same when others change.
func seed(_ base: UInt32, _ parts: String...) -> UInt32 {
    var h: UInt32 = 0x811C_9DC5
    for p in parts { for b in p.utf8 { h = (h ^ UInt32(b)) &* 0x0100_0193 }; h = (h ^ 0x2F) &* 0x0100_0193 }
    return base ^ h
}

// MARK: - Scalars

/// Where a random scalar comes from, with a weight. Ranges are numbers, never characters, so this file holds none.
private let POOLS: [(weight: Int, ranges: [ClosedRange<UInt32>])] = [
    (30, [0x20...0x7E]),                                                   // ASCII
    (10, [0x09...0x0D, 0x20...0x20, 0xA0...0xA0, 0x1680...0x1680, 0x2000...0x200A, 0x2028...0x2029, 0x202F...0x202F,
          0x205F...0x205F, 0x3000...0x3000, 0xFEFF...0xFEFF]),            // the JS whitespace set
    (5, [0x85...0x85, 0x180E...0x180E, 0x200B...0x200D, 0x2060...0x2060, 0xAD...0xAD]), // near it, and not in it
    (5, [0x27...0x27, 0x60...0x60, 0xB4...0xB4, 0x2018...0x201F, 0x2032...0x2033]),     // apostrophes and quotes
    (5, [0x30...0x39, 0x40...0x40, 0x24...0x24, 0x21...0x21]),           // leet: digits, @, $, !
    (8, [0xC0...0xFF, 0x100...0x17F, 0x180...0x24F, 0x1E00...0x1EFF, 0x1E9E...0x1E9E, 0xFB00...0xFB06]), // Latin
    (5, [0x370...0x3FF, 0x1F00...0x1FFF, 0x345...0x345]),                 // Greek, final sigma, iota subscript
    (3, [0x400...0x52F]),                                                 // Cyrillic
    (3, [0x531...0x58A, 0x10A0...0x10FF, 0x1C90...0x1CBF, 0x13A0...0x13FD, 0xAB70...0xABBF]), // Armenian, Georgian, Cherokee
    (4, [0x300...0x36F, 0x1AB0...0x1AFF, 0x20D0...0x20FF]),               // combining marks
    (3, [0x900...0x97F, 0x966...0x96F, 0x600...0x6FF, 0x660...0x669, 0x6F0...0x6F9, 0x590...0x5FF, 0xE00...0xE7F]), // Indic, Arabic, Hebrew, Thai
    (3, [0xFF01...0xFF5E, 0x2160...0x2188, 0x24B6...0x24E9, 0xB2...0xB3, 0xB9...0xB9, 0x2070...0x209F, 0xBC...0xBE]), // fullwidth, Roman numerals, circled, super/subscripts, fractions
    (4, [0x1F300...0x1F64F, 0x1F3FB...0x1F3FF, 0x1F1E6...0x1F1FF, 0xFE0F...0xFE0F, 0x2600...0x27BF]), // emoji and their joiners
    (3, [0x10400...0x1044F, 0x1E900...0x1E95F, 0x1D400...0x1D7FF, 0x16E40...0x16E9F]), // astral letters that case-map
    (3, [0x0...0xD7FF, 0xE000...0xFFFF]),                                 // anywhere in the BMP
    (1, [0x10000...0x10FFFF]),                                            // anywhere beyond it
    (5, [0x2E...0x2E, 0x3F...0x3F, 0x21...0x21, 0x3B...0x3B, 0x0A...0x0A, 0x2C...0x2C, 0x2026...0x2026, 0x2014...0x2014]), // sentence ends
]
private let POOL_TOTAL = POOLS.reduce(0) { $0 + $1.weight }

extension Rand {
    mutating func scalar() -> Unicode.Scalar {
        var w = int(0...(POOL_TOTAL - 1))
        var pool = POOLS[0].ranges
        for p in POOLS { if w < p.weight { pool = p.ranges; break }; w -= p.weight }
        while true {
            let r = pick(pool)
            if let u = Unicode.Scalar(UInt32(int(Int(r.lowerBound)...Int(r.upperBound)))) { return u }
        }
    }

    mutating func whitespaceRun() -> String {
        let set: [UInt32] = [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x20, 0x20, 0xA0, 0x1680, 0x2000, 0x2005, 0x200A, 0x2028, 0x2029,
                             0x202F, 0x205F, 0x3000, 0xFEFF, 0x85, 0x180E, 0x200B]
        var s = String.UnicodeScalarView()
        for _ in 0..<int(1...3) { s.append(Unicode.Scalar(pick(set))!) }
        return String(s)
    }
}

// MARK: - Texts

/// The texts the crisis check, the declines, the matter's number and the string functions are fuzzed on.
struct Texts {
    let corpus: [String]
    let words: [String]

    /// The texts of the safety, bounds and lots fixtures (Han left out there already).
    init(fixtures: URL) throws {
        var texts: [String] = []
        func rows(_ file: String, _ key: String) throws -> [Value] {
            let v = try JSONDecoder().decode(Value.self, from: Data(contentsOf: fixtures.appendingPathComponent(file)))
            return v[key].array
        }
        for r in try rows("safety.json", "rows") { if let s = r[0].string { texts.append(s) } }
        for r in try rows("safety.json", "normalised") { if let s = r[0].string { texts.append(s) } }
        for r in try rows("bounds.json", "rows") { if let s = r[0].string { texts.append(s) } }
        for r in try rows("lots.json", "matterNumber") { if let s = r[0].string { texts.append(s) } }
        guard texts.count > 3_000 else { throw ParityError("the corpus holds \(texts.count) texts; the fixtures look wrong") }
        corpus = texts
        words = Array(Set(texts.flatMap { JS.splitSpaces($0) }.filter { !$0.isEmpty })).sorted()
    }

    func text(_ r: inout Rand) -> String {
        switch r.int(0...99) {
        case 0..<50: return mutate(r.pick(corpus), times: r.int(0...4), &r)
        case 50..<65:
            let joins = [". ", "? ", "! ", "; ", "\n", " and ", ", ", " ", "...", "\u{2014}", ".", "\n\n"]
            return mutate(r.pick(corpus) + r.pick(joins) + r.pick(corpus), times: r.int(0...2), &r)
        case 65..<80:
            var s = ""
            for i in 0..<r.int(0...14) { s += (i == 0 ? "" : (r.chance(0.8) ? " " : r.whitespaceRun())) + r.pick(words) }
            return mutate(s, times: r.int(0...3), &r)
        case 80..<95:
            var s = String.UnicodeScalarView()
            for _ in 0..<r.int(0...28) { s.append(r.scalar()) }
            return String(s)
        default:
            let edges = ["", " ", "\t", "\n", "\u{FEFF}", "\u{85}", "\u{180E}", "\u{200B}", "a\u{2028}b", " \u{A0} ",
                         "\u{1680}x\u{1680}", "x", "X", "\u{130}", "\u{3A3}", "\u{3A3}\u{3A3}", "A\u{3A3}", "\u{3A3}A", "I'M",
                         "kill", "k i l l", "k1ll", "die", "5u1c1d3", "s\u{1E9E}", "\u{1E9E}", "\u{DF}", "\u{FB03}", "\u{149}",
                         "\u{1F600}", "\u{1F469}\u{200D}\u{1F469}\u{200D}\u{1F467}", "1 2 3 4 5 6 7 8 9 10 11 12",
                         "1 2 3 4 5 6 7 8 9 10 11 12 13", String(Unicode.Scalar(UInt32(0x3000))!)] // the ideographic space, by number
            return mutate(r.pick(edges), times: r.int(0...1), &r)
        }
    }

    private static let leet: [UInt32: [UInt32]] = [
        0x61: [0x34, 0x40], 0x65: [0x33], 0x69: [0x31, 0x21], 0x6F: [0x30], 0x73: [0x35, 0x24], 0x74: [0x37],
        0x6C: [0x31], 0x62: [0x38], 0x67: [0x39], 0x41: [0x34, 0x40], 0x45: [0x33], 0x49: [0x31], 0x4F: [0x30], 0x53: [0x35, 0x24],
    ]

    func mutate(_ text: String, times: Int, _ r: inout Rand) -> String {
        var u = Array(text.unicodeScalars)
        for _ in 0..<times {
            let at = u.isEmpty ? 0 : r.int(0...u.count)
            switch r.int(0...11) {
            case 0, 1: u.insert(r.scalar(), at: at)
            case 2:
                if !u.isEmpty { let i = r.int(0...(u.count - 1)); u.removeSubrange(i..<min(u.count, i + r.int(1...5))) }
            case 3: if !u.isEmpty { u[r.int(0...(u.count - 1))] = r.scalar() }
            case 4, 5: // leet in one word, or all through
                let all = r.chance(0.3)
                let from = all || u.isEmpty ? 0 : r.int(0...(u.count - 1))
                var i = from
                while i < u.count, all || !JS.isSpace(u[i]) {
                    if let to = Texts.leet[u[i].value], r.chance(0.7) { u[i] = Unicode.Scalar(r.pick(to))! }
                    i += 1
                }
            case 6: // case
                switch r.int(0...2) {
                case 0: u = Array(String(String.UnicodeScalarView(u)).uppercased().unicodeScalars)
                case 1: u = u.map { s in s.value < 0x80 && r.chance(0.5) ? Unicode.Scalar(s.value ^ (isLetter(s) ? 0x20 : 0))! : s }
                default: u = Array(String(String.UnicodeScalarView(u)).capitalized.unicodeScalars)
                }
            case 7: // a space becomes a run of whitespace
                if let i = u.indices.filter({ u[$0] == " " }).randomElement(using: &r) {
                    u.replaceSubrange(i...i, with: r.whitespaceRun().unicodeScalars)
                } else { u.insert(contentsOf: r.whitespaceRun().unicodeScalars, at: at) }
            case 8: // a sentence end
                let ends: [UInt32] = [0x2E, 0x3F, 0x21, 0x3B, 0x0A, 0x2C, 0x2026, 0x2014, 0x27, 0x2019]
                u.insert(Unicode.Scalar(r.pick(ends))!, at: at)
            case 9: // a word twice, or two words run together
                if let i = u.indices.filter({ u[$0] == " " }).randomElement(using: &r) {
                    if r.chance(0.5) { u.remove(at: i) } else { u.insert(contentsOf: u[..<i].suffix(6), at: i) }
                }
            case 10: // a combining mark after a letter
                u.insert(Unicode.Scalar(UInt32(r.int(0x300...0x36F)))!, at: at)
            default: // the apostrophe changes, or goes
                if let i = u.indices.filter({ u[$0] == "'" || u[$0] == "\u{2019}" }).randomElement(using: &r) {
                    let to: [UInt32] = [0x27, 0x2019, 0x2018, 0x60, 0xB4]
                    if r.chance(0.3) { u.remove(at: i) } else { u[i] = Unicode.Scalar(r.pick(to))! }
                } else { u.insert(Unicode.Scalar(r.pick([0x27, 0x2019] as [UInt32]))!, at: at) }
            }
        }
        return String(String.UnicodeScalarView(u))
    }

    private func isLetter(_ s: Unicode.Scalar) -> Bool { (0x41...0x5A).contains(s.value) || (0x61...0x7A).contains(s.value) }
}

extension Rand: RandomNumberGenerator {
    /// Two draws, high then low.
    mutating func next() -> UInt64 { (UInt64(next32()) << 32) | UInt64(next32()) }
}

// MARK: - Instants, days, nights

/// The eleven zones of civil.json: DST both ways, the half and quarter hours, the date line.
let ZONES = ["America/Los_Angeles", "America/New_York", "America/St_Johns", "Asia/Kolkata", "Australia/Lord_Howe",
             "Australia/Sydney", "Europe/Dublin", "Europe/London", "Pacific/Auckland", "Pacific/Chatham", "UTC"]

/// Instants in milliseconds, 1970...2099, as the app's clock gives them (whole milliseconds).
struct Instants {
    static let from = 0
    static let to = 4_102_444_800_000 - 1
    /// The zone's DST changes in the range.
    let changes: [Int]

    init(zone: TimeZone) {
        var out: [Int] = []
        var at = Date(timeIntervalSince1970: 0)
        while let next = zone.nextDaylightSavingTimeTransition(after: at), next.timeIntervalSince1970 * 1000 < Double(Instants.to) {
            out.append(Int((next.timeIntervalSince1970 * 1000).rounded()))
            at = next
        }
        changes = out
    }

    /// Anywhere; near a DST change; or on the quarter hours every zone's clock turns on (the 04:00 boundary among them),
    /// to the millisecond either side.
    func next(_ r: inout Rand) -> Int {
        let edge = [0, 0, 1, -1, 999, -999, 1_000, -1_000, 59_999, -60_000]
        switch r.int(0...9) {
        case 0..<4: return r.int(Instants.from...Instants.to)
        case 4..<7 where !changes.isEmpty:
            return clamp(r.pick(changes) + r.int(-4 * 3_600_000...4 * 3_600_000) / 900_000 * 900_000 + r.pick(edge))
        default:
            return clamp(r.int(Instants.from...Instants.to) / 900_000 * 900_000 + r.pick(edge))
        }
    }

    private func clamp(_ ms: Int) -> Int { min(Instants.to, max(Instants.from, ms)) }
}

func date(ms: Int) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

let FIRST_DAY = DayKey(y: 1900, m: 1, d: 1)!
/// The days the bundled lunar table covers, less a week, so a lamp's seven nights stay inside it.
let DAY_COUNT = Rules.daysBetween(FIRST_DAY, DayKey(y: 2100, m: 12, d: 24)!)

extension Rand {
    mutating func day() -> DayKey { Rules.addDays(FIRST_DAY, int(0...DAY_COUNT)) }
    mutating func natal() -> Int { int(0...26) }
    mutating func act() -> Act { pick([.speak, .leave, .mend, .finish, .begin]) }
    mutating func kind() -> Kind { pick(Kind.allCases) }
}

// MARK: - Zones and languages

struct Places {
    let zones: [String]

    init() {
        let odd = ["", "UTC", "GMT", "UCT", "Universal", "Zulu", "Etc/UTC", "Etc/GMT", "Etc/GMT+5", "Etc/GMT-14", "US/Pacific",
                   "US/Eastern", "US/Hawaii", "Canada/Newfoundland", "Canada/Pacific", "GB", "GB-Eire", "Eire", "NZ", "NZ-CHAT",
                   "Europe/Belfast", "Pacific/Honolulu", "America/Indiana/Knox", "America/Kentucky/Louisville",
                   "America/North_Dakota/New_Salem", "Australia/ACT", "Australia/", "Australia", "America/Montreal",
                   "America/Nipigon", "America/Pangnirtung", "America/Blanc-Sablon", "America/Indianapolis", "Asia/Calcutta"]
        zones = TimeZone.knownTimeZoneIdentifiers + odd
    }

    /// A zone: one Apple knows, one of the odd names, or one of those changed (case, an extra character, a slash).
    func zone(_ r: inout Rand) -> String {
        let z = r.pick(zones)
        guard r.chance(0.25) else { return z }
        switch r.int(0...5) {
        case 0: return z.lowercased()
        case 1: return z.uppercased()
        case 2: return z + String(Character(r.scalar()))
        case 3: return " " + z
        case 4: return z.replacingOccurrences(of: "/", with: "_")
        default: return z + "/"
        }
    }

    func languages(_ r: inout Rand) -> [String] {
        let tags = ["en-US", "en_US", "en-GB", "en-gb", "en-UK", "en-uk", "fr-CA", "en-AU", "en-IE", "mi-NZ", "en-NZ", "es-419",
                    "zh-Hans-CN", "en", "de-DE", "pt-BR", "", "-US", "_GB", "en--US", "en-US-u-ca-chinese", "x-ca", "EN-us",
                    "en-Latn-US", "ga-IE", "en-150", "fil-PH", "en-CA"]
        let regions = ["US", "GB", "UK", "CA", "AU", "IE", "NZ", "us", "gb", "Uk", "cA", "XX", "419"]
        var out: [String] = []
        for _ in 0..<r.int(0...4) {
            switch r.int(0...9) {
            case 0..<6: out.append(r.pick(tags))
            case 6..<8: out.append(r.pick(["en", "fr", "mi", "x", ""]) + r.pick(["-", "_"]) + r.pick(regions))
            default:
                var s = String.UnicodeScalarView()
                for _ in 0..<r.int(0...6) { s.append(r.chance(0.3) ? Unicode.Scalar(r.pick([0x2D, 0x5F] as [UInt32]))! : r.scalar()) }
                out.append(String(s))
            }
        }
        return out
    }
}
