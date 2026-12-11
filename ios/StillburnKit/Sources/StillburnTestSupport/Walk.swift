// The walk file (architecture.md 5.1, 3.13): one JSON file drives both runners, the web oracle and WalkRunner.
// Files live in Tests/StillburnFlowTests/Walks/walks/<id>.json.

import Foundation
import StillburnRules
import StillburnFlow

nonisolated public struct Walk: Codable, Sendable {
    public var id: String
    public var about: String
    /// Local wall-clock time in `zone`, "yyyy-MM-ddTHH:mm:ss".
    public var start: String
    /// An IANA zone, e.g. "America/New_York".
    public var zone: String
    public var languages: [String]
    public var storefront: String?
    /// "normal" | "reduced" | "fast"
    public var pace: String
    public var phone: WalkPhone
    public var server: FakeServerConfig
    /// "web" (golden from run.mjs) or "ios" (a reviewed .ios.txt)
    public var oracle: String
    public var launches: [WalkLaunch]
    public var faults: [WalkFault]?
    public var checkpoints: [WalkCheckpoint]?
    public var sentinels: WalkSentinels?

    public init(id: String, about: String, start: String, zone: String, languages: [String], storefront: String?, pace: String,
                phone: WalkPhone, server: FakeServerConfig, oracle: String, launches: [WalkLaunch], faults: [WalkFault]? = nil,
                checkpoints: [WalkCheckpoint]? = nil, sentinels: WalkSentinels? = nil) {
        self.id = id; self.about = about; self.start = start; self.zone = zone; self.languages = languages
        self.storefront = storefront; self.pace = pace; self.phone = phone; self.server = server; self.oracle = oracle
        self.launches = launches; self.faults = faults; self.checkpoints = checkpoints; self.sentinels = sentinels
    }

    /// The folder holding `walks/`, `golden/`, `tapes/` and `ios/`. Defaults to the source tree beside this package
    /// (tests and `swift run StillburnWalk` both run from it); tests may point it at their bundled copy (S0).
    @MainActor public static var directory: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/StillburnFlowTests/Walks", isDirectory: true)

    @MainActor public static func load(_ id: String) throws -> Walk {
        let url = directory.appendingPathComponent("walks/\(id).json")
        return try JSONDecoder().decode(Walk.self, from: Data(contentsOf: url))
    }

    @MainActor public static func all() throws -> [Walk] {
        let dir = directory.appendingPathComponent("walks", isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".json") }.sorted()
        return try names.map { try load(String($0.dropLast(5))) }
    }

    /// The reviewed iOS golden (`ios/<id>.ios.txt`) or the web golden (`golden/<id>.txt`), by `oracle` (S0).
    @MainActor public func golden() throws -> String {
        let path = oracle == "ios" ? "ios/\(id).ios.txt" : "golden/\(id).txt"
        return try String(contentsOf: Self.directory.appendingPathComponent(path), encoding: .utf8)
    }

    // MARK: Derived values (S0)

    public var timeZone: TimeZone {
        get throws {
            guard let z = TimeZone(identifier: zone) else { throw WalkError.bad("zone \(zone)") }
            return z
        }
    }

    /// `start` read in `zone`.
    public var startDate: Date {
        get throws {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.calendar = Calendar(identifier: .gregorian)
            f.timeZone = try timeZone
            f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            guard let d = f.date(from: start) else { throw WalkError.bad("start \(start)") }
            return d
        }
    }

    public var stagePace: Pace {
        get throws {
            switch pace {
            case "normal": return .normal
            case "reduced": return .reduced
            case "fast": return .fast
            default: throw WalkError.bad("pace \(pace)")
            }
        }
    }

    /// Every `buy` answer of the walk, in order over all launches: the script FakePurchases(script:) is given.
    public var buys: [WalkAnswer.Buy] {
        launches.flatMap { l in l.answers.compactMap { a -> WalkAnswer.Buy? in if case .buy(let b) = a { return b } else { return nil } } }
    }

    public var initialPhone: PhoneState {
        switch phone {
        case .fresh: return PhoneState()
        case .state(let s): return s
        }
    }
}

nonisolated public enum WalkError: Error, Equatable, CustomStringConvertible {
    case bad(String)
    public var description: String {
        switch self { case .bad(let what): return "walk file: bad \(what)" }
    }
}

/// `"fresh"`, or a PhoneState JSON to start from.
nonisolated public enum WalkPhone: Codable, Sendable, Equatable {
    case fresh
    case state(PhoneState)

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) {
            guard s == "fresh" else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "phone is \"fresh\" or a PhoneState object")
            }
            self = .fresh
        } else {
            self = .state(try c.decode(PhoneState.self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .fresh: try c.encode("fresh")
        case .state(let s): try c.encode(s)
        }
    }
}

nonisolated public struct WalkLaunch: Codable, Sendable, Equatable {
    /// Ends the previous launch (as a kill), moves the day clock, and boots a new Flow with the same stores.
    public var advance: WalkAdvance?
    /// Before this launch the phone forgets everything it keeps but its session: the app's file and its outbox go with
    /// a reinstall while the Keychain keeps the token, as iOS clears a page's storage and leaves its cookie. Silent in
    /// the transcript; the oracle does the same (walk.mjs `cleared`).
    public var cleared: Bool?
    public var answers: [WalkAnswer]
    /// `park`, `end`, or `prompt:<n>`
    public var until: String
    public init(advance: WalkAdvance? = nil, cleared: Bool? = nil, answers: [WalkAnswer], until: String) {
        self.advance = advance; self.cleared = cleared; self.answers = answers; self.until = until
    }
}

nonisolated public struct WalkAdvance: Codable, Sendable, Equatable {
    public var days: Int
    /// "HH:mm", local.
    public var at: String?
    public init(days: Int, at: String? = nil) { self.days = days; self.at = at }
}

/// A named snapshot moment (5.1 `checkpoints`, §6). The runner calls its checkpoint hook with `.named(name)` at the
/// first gesture event of a prompt of kind `ask` whose progress reaches `progress`, after putting exactly that progress
/// on the prompt's item; without `progress`, at the first gesture event of such a prompt (one eye open). Each
/// checkpoint fires once per run (S0 review D3, E2).
nonisolated public struct WalkCheckpoint: Codable, Sendable, Equatable {
    public var name: String
    public var ask: String
    public var progress: Double?
    public init(name: String, ask: String, progress: Double? = nil) { self.name = name; self.ask = ask; self.progress = progress }
}

nonisolated public struct WalkSentinels: Codable, Sendable, Equatable {
    public var told: String?
    public var gift: String?
    public var theirBirth: String?
    public init(told: String? = nil, gift: String? = nil, theirBirth: String? = nil) {
        self.told = told; self.gift = gift; self.theirBirth = theirBirth
    }
}

/// One entry of a launch's `answers` (5.1). Declared here so B and C compile alone (R13). In JSON each answer is an
/// object with one key, the kind: `{"tap": {}}`, `{"choose": "love"}`, `{"choose": "#0"}`, `{"hold": {}}` or
/// `{"hold": [600, 800]}`, `{"breath": {"ms": 4200}}`, `{"take": {"object": "lamp", "first": "key"}}`,
/// `{"dates": "1994-03-02"}`, `{"text": "..."}` or `{"text": null}`, `{"notice": {"ai": true, "health": true}}`,
/// `{"ring": {"degPerMs": 0.8}}`, `{"keep": true}`, `{"buy": "purchased"}` or
/// `{"buy": {"product": "three", "outcome": "pending"}}`, `{"sheet": {"open": "keeping"}}`, `{"approve": {}}`,
/// `{"phase": "background"}`, `{"tick": "04:01"}`; `trace`, `swipe`, `gather` and `dust` take `{}`.
/// The sheets a walk step opens: `keeping`, the corner's entry (host.openMenu); `mark`, the resting lamp's "See your
/// mark again" (host.openMark), whose sheet the oracle also names keeping (C-13).
nonisolated public enum SheetStep: String, Codable, Sendable { case keeping, mark }

nonisolated public enum WalkAnswer: Codable, Sendable, Equatable {
    case tap, choose(String), clicked(String), hold([Double]?), breath(ms: Double), take(object: WarmObject, first: WarmObject?)
    case dates(DayKey), text(String?), notice(ai: Bool, health: Bool), ring(degPerMs: Double), trace, swipe, gather
    /// The main screen's thick dust (home.js dustOn): her taps on the card, as the policy times them.
    case dust
    /// `sheet`: a sheet the walk opens itself, as the user does: the corner's keeping sheet, or the resting lamp's
    /// mark (C-13). Every other view opens from inside these or from the scripts, so a walk file naming one is refused
    /// when it is read (S0 review B1).
    case keep(Bool), buy(Buy), sheet(SheetStep)
    /// An Ask-to-Buy approval: FakePurchases yields the pending purchase on `updates()` (S0 review C2).
    case approve
    /// R5: background / inactive / active, within a launch.
    case phase(LifecyclePhase)
    /// R5: "04:01" — move the day clock there and call host.dayTick().
    case tick(String)

    /// A buy names the pack and what the App Store answers (S0 review C2). The bare-string form, `{"buy": "purchased"}`,
    /// buys pack one. The runner answers a `buy` prompt itself: it calls `services.purchases.buy(product, account:)`
    /// with the account's appAccountToken at the dwell time and replies `.bought` with what that returns, so the
    /// purchase goes through FakePurchases (or the App Store, live) and never through the walk policy.
    public struct Buy: Codable, Sendable, Equatable {
        public enum Outcome: String, Codable, Sendable { case purchased, pending, cancelled, failed }
        public var product: ProductID
        public var outcome: Outcome
        public init(product: ProductID = .one, outcome: Outcome) { self.product = product; self.outcome = outcome }

        enum CodingKeys: String, CodingKey { case product, outcome }

        public init(from decoder: Decoder) throws {
            if let bare = try? decoder.singleValueContainer().decode(Outcome.self) {
                self.init(product: .one, outcome: bare)
                return
            }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let name = try c.decodeIfPresent(String.self, forKey: .product) ?? "one"
            guard let product = ProductID(rawValue: name) ?? ProductID.allCases.first(where: { "\($0)" == name }) else {
                throw DecodingError.dataCorruptedError(forKey: .product, in: c, debugDescription: "no product \(name): one or three")
            }
            self.init(product: product, outcome: try c.decode(Outcome.self, forKey: .outcome))
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode("\(product)", forKey: .product)
            try c.encode(outcome, forKey: .outcome)
        }
    }

    /// The kind, as the JSON key and as `Ask.kind` name it.
    public var kind: String {
        switch self {
        case .tap: return "tap"
        case .choose: return "choose"
        case .clicked: return "clicked"
        case .hold: return "hold"
        case .breath: return "breath"
        case .take: return "take"
        case .dates: return "dates"
        case .text: return "text"
        case .notice: return "notice"
        case .dust: return "dust"
        case .ring: return "ring"
        case .trace: return "trace"
        case .swipe: return "swipe"
        case .gather: return "gather"
        case .keep: return "keep"
        case .buy: return "buy"
        case .sheet: return "sheet"
        case .approve: return "approve"
        case .phase: return "phase"
        case .tick: return "tick"
        }
    }

    /// Steps the runner applies itself at the next prompt, rather than answers to a prompt.
    public var isControl: Bool {
        switch self {
        case .sheet, .approve, .phase, .tick: return true
        default: return false
        }
    }

    struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
    private struct Empty: Codable {}
    private struct Presses: Codable { var presses: [Double]? }
    private struct Ms: Codable { var ms: Double }
    private struct Take: Codable { var object: WarmObject; var first: WarmObject? }
    private struct Notice: Codable { var ai: Bool; var health: Bool }
    private struct Ring: Codable { var degPerMs: Double }
    private struct SheetOpen: Codable { var open: String }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        guard c.allKeys.count == 1, let k = c.allKeys.first else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "an answer is an object with one key"))
        }
        func sheet(_ name: String) throws -> SheetStep {
            guard let s = SheetStep(rawValue: name) else {
                throw DecodingError.dataCorruptedError(forKey: k, in: c,
                                                       debugDescription: "sheet \(name): only keeping and mark open from a walk step")
            }
            return s
        }
        switch k.stringValue {
        case "tap": self = .tap
        case "choose": self = .choose(try c.decode(String.self, forKey: k))
        case "clicked": self = .clicked((try? c.decode(String.self, forKey: k)) ?? "")
        case "hold":
            if let a = try? c.decode([Double].self, forKey: k) { self = .hold(a) } else { self = .hold(try c.decode(Presses.self, forKey: k).presses) }
        case "breath": self = .breath(ms: try c.decode(Ms.self, forKey: k).ms)
        case "take":
            let t = try c.decode(Take.self, forKey: k)
            self = .take(object: t.object, first: t.first)
        case "dates": self = .dates(try c.decode(DayKey.self, forKey: k))
        case "text": self = .text(try c.decodeIfPresent(String.self, forKey: k))
        case "notice":
            let n = try c.decode(Notice.self, forKey: k)
            self = .notice(ai: n.ai, health: n.health)
        case "dust": self = .dust
        case "ring":
            if let v = try? c.decode(Double.self, forKey: k) { self = .ring(degPerMs: v) } else { self = .ring(degPerMs: try c.decode(Ring.self, forKey: k).degPerMs) }
        case "trace": self = .trace
        case "swipe": self = .swipe
        case "gather": self = .gather
        case "keep": self = .keep((try? c.decode(Bool.self, forKey: k)) ?? true)
        case "buy": self = .buy(try c.decode(Buy.self, forKey: k))
        case "approve": self = .approve
        case "sheet":
            if let s = try? c.decode(String.self, forKey: k) { self = .sheet(try sheet(s)) } else { self = .sheet(try sheet(try c.decode(SheetOpen.self, forKey: k).open)) }
        case "phase": self = .phase(try c.decode(LifecyclePhase.self, forKey: k))
        case "tick": self = .tick(try c.decode(String.self, forKey: k))
        default:
            throw DecodingError.dataCorruptedError(forKey: k, in: c, debugDescription: "unknown answer kind \(k.stringValue)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        let k = Key(kind)
        switch self {
        case .tap, .dust, .trace, .swipe, .gather, .approve: try c.encode(Empty(), forKey: k)
        case .choose(let v), .clicked(let v), .tick(let v): try c.encode(v, forKey: k)
        case .hold(let presses): if let presses { try c.encode(presses, forKey: k) } else { try c.encode(Empty(), forKey: k) }
        case .breath(let ms): try c.encode(Ms(ms: ms), forKey: k)
        case .take(let object, let first): try c.encode(Take(object: object, first: first), forKey: k)
        case .dates(let d): try c.encode(d, forKey: k)
        case .text(let s): try c.encode(s, forKey: k)
        case .notice(let ai, let health): try c.encode(Notice(ai: ai, health: health), forKey: k)
        case .ring(let v): try c.encode(Ring(degPerMs: v), forKey: k)
        case .keep(let b): try c.encode(b, forKey: k)
        case .buy(let b): try c.encode(b, forKey: k)
        case .sheet(let s): try c.encode(SheetOpen(open: s.rawValue), forKey: k)
        case .phase(let p): try c.encode(p, forKey: k)
        }
    }
}

/// The walk's `server` object (5.1): read by FakeServer (C) and by the oracle's server (B).
nonisolated public struct FakeServerConfig: Codable, Sendable, Equatable {
    public var ai: Bool
    public var model: String?
    public var freeLamps: Int
    /// "invite" | "open"
    public var session: String
    public var purchases: Bool
    public var noticeVersion: String?
    /// R21: a neutral stand-in such as "Example Model Co"; never a real provider.
    public var provider: String?
    /// "ok" | "fail" | "empty"; R4 (walks P06, P07).
    public var offers: String?
    public var canPay: Bool?
    /// A named server state for R walks: "lit", "lapsed", "mansionNull", ...
    public var seed: String?

    public init(ai: Bool, model: String? = nil, freeLamps: Int = 1, session: String = "invite", purchases: Bool = true,
                noticeVersion: String? = nil, provider: String? = nil, offers: String? = nil, canPay: Bool? = nil, seed: String? = nil) {
        self.ai = ai; self.model = model; self.freeLamps = freeLamps; self.session = session; self.purchases = purchases
        self.noticeVersion = noticeVersion; self.provider = provider; self.offers = offers; self.canPay = canPay; self.seed = seed
    }
}

/// A server call made slow, failing or offline for one walk (5.1 `faults`).
nonisolated public struct WalkFault: Codable, Sendable, Equatable {
    public var call: String
    public var delayMs: Double?
    public var status: Int?
    public var error: String?
    public var offline: Bool?
    public init(call: String, delayMs: Double? = nil, status: Int? = nil, error: String? = nil, offline: Bool? = nil) {
        self.call = call; self.delayMs = delayMs; self.status = status; self.error = error; self.offline = offline
    }
}
