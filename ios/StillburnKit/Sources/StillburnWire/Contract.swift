// The wire contract between the native app and the Stillburn server (server/src/app.js), from
// docs/rebuild/swift/StillburnAPIContract.swift, UserDTO on (architecture.md 2.2). The enumerations, DayKey and
// Plan moved to StillburnRules/Keys/Keys.swift. One rename (S0): the server reading's slots are
// `ReadingSlotsDTO` here, because StillburnRules declares `ReadingSlots` (the `r` of reading.js turnAndRead,
// architecture.md 3.3) and the two names would be ambiguous in every file importing both.

import Foundation
import StillburnRules

// MARK: - Shared response pieces

public struct UserDTO: Decodable, Sendable, Equatable {
    public let id: String
    /// Milliseconds since 1970 (JavaScript Date.now()).
    public let since: Int64
    public let guardian: GuardianKey?
    public let mansion: Int?
}

public struct AINoticeState: Decodable, Sendable, Equatable {
    /// A model is configured on the server. False: never show the notice, never send her words.
    public let on: Bool
    /// The provider the notice must name (LLM_PROVIDER_NAME); null while unset.
    public let provider: String?
    /// The notice version the server accepts consent for (copy.js AI_NOTICE.version).
    public let version: String
}

public struct ConsentDTO: Decodable, Sendable, Equatable {
    public let version: String
    public let provider: String?
    public let ai: Bool
    public let health: Bool
    /// Milliseconds since 1970.
    public let at: Int64
    /// Answered for the notice and provider as they are now.
    public let current: Bool
    /// current, and both agreements given: only then may her words be sent.
    public let granted: Bool
}

public struct WalletDTO: Decodable, Sendable, Equatable {
    /// free + bought - refunded + given - used. Never below 0.
    public let balance: Int
    public let free: Int
    public let bought: Int
    public let refunded: Int
    public let given: Int
    public let used: Int
    public let products: [String]
    /// The server can verify App Store purchases (bundle ID and trusted root configured).
    public let purchases: Bool
    /// POST /api/lamp/gift is open (preview servers only, never production).
    public let gift: Bool
}

public struct LampDTO: Decodable, Sendable, Equatable {
    public let id: String
    public let sealedDay: DayKey
    public let door: Door
    public let shadow: ShadowKey
    public let block: Block
    public let remedy: Remedy
    public let lot: Int
    public let grade: Grade
    public let loosenNight: Int
    public let status: LampStatus
    /// How many nights were tended (1...7), not the calendar night.
    public let night: Int
    /// The day of the last tend (the sealed day if none since).
    public let lastDay: DayKey
}

/// Decodes an array, dropping elements that fail (a lamp a newer server writes in a way this build can't read).
public struct LossyArray<Element: Decodable & Sendable>: Decodable, Sendable {
    public let elements: [Element]
    private struct Skip: Decodable {}
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [Element] = []
        while !c.isAtEnd {
            if let e = try? c.decode(Element.self) { out.append(e) } else { _ = try? c.decode(Skip.self) }
        }
        elements = out
    }
}

// MARK: - Requests and responses, route by route

public struct HealthResponse: Decodable, Sendable { public let ok: Bool; public let model: Bool }

public struct SessionRequest: Encodable, Sendable { public var invite: String; public init(invite: String) { self.invite = invite } }
public struct SessionResponse: Decodable, Sendable { public let user: UserDTO }

public struct MeResponse: Decodable, Sendable {
    public let user: UserDTO
    public let lamps: [LampDTO]
    public let model: Bool
    public let ai: AINoticeState
    public let consent: ConsentDTO?
    public let wallet: WalletDTO
    /// Lowercase UUID; pass it to Product.purchase(options: [.appAccountToken(_:)]).
    public let appAccountToken: String?

    enum CodingKeys: String, CodingKey { case user, lamps, model, ai, consent, wallet, appAccountToken }
    /// The same account with her new answer to the notice, as api.js keeps it after POST /api/consent
    /// (`if (me) me.consent = r.consent`), so the answer shows without another GET /api/me (C-18). The memberwise
    /// init is C's, beside `with(wallet:)` in HTTPStillburnAPI.swift.
    public func with(consent: ConsentDTO?) -> MeResponse {
        MeResponse(user: user, lamps: lamps, model: model, ai: ai, consent: consent, wallet: wallet, appAccountToken: appAccountToken)
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decode(UserDTO.self, forKey: .user)
        lamps = try c.decode(LossyArray<LampDTO>.self, forKey: .lamps).elements
        model = try c.decode(Bool.self, forKey: .model)
        ai = try c.decode(AINoticeState.self, forKey: .ai)
        consent = try c.decodeIfPresent(ConsentDTO.self, forKey: .consent)
        wallet = try c.decode(WalletDTO.self, forKey: .wallet)
        appAccountToken = try c.decodeIfPresent(String.self, forKey: .appAccountToken)
    }
    /// The lamp burning now, if any (the server allows one).
    public var litLamp: LampDTO? { lamps.last { $0.status == .lit } }
    /// The notice must be shown before her words are first sent (consent.js noticeDue).
    public var noticeDue: Bool { ai.on && !(consent?.current ?? false) }
    /// Her words may be sent (consent.js aiAllowed).
    public var aiAllowed: Bool { ai.on && (consent?.granted ?? false) }
    public var accountToken: UUID? { appAccountToken.flatMap(UUID.init(uuidString:)) }
}

public struct ConsentRequest: Encodable, Sendable {
    public var version: String, ai: Bool, health: Bool
    public init(version: String, ai: Bool, health: Bool) { self.version = version; self.ai = ai; self.health = health }
}
public struct ConsentResponse: Decodable, Sendable { public let consent: ConsentDTO }

public struct ProfileRequest: Encodable, Sendable {
    /// 0...26 (the Cluster is 0). Never the birth date.
    public var mansion: Int
    public var guardian: GuardianKey
    public init(mansion: Int, guardian: GuardianKey) { self.mansion = mansion; self.guardian = guardian }
}
public struct OKResponse: Decodable, Sendable { public let ok: Bool }

public struct ProbeAnswer: Codable, Sendable, Equatable {
    public var question: String
    public var answer: String
    public init(question: String, answer: String) { self.question = question; self.answer = answer }
}

public struct RestateRequest: Encodable, Sendable {
    public var door: Door
    public var shadow: ShadowKey
    /// Her words, 2...800 UTF-16 code units after trimming.
    public var text: String
    /// Her answer to the one question asked; question and answer 1...160 each.
    public var probe: ProbeAnswer?
    /// Lines she said "Not quite" to; the server reads the first 3, each up to 300.
    public var rejected: [String]
    /// Her civil day (04:00 boundary). Used only if within a day of the server's.
    public var today: DayKey?
    /// The matter id from an earlier answer for this matter; omit to start a new one.
    public var matter: String?
    public init(door: Door, shadow: ShadowKey, text: String, probe: ProbeAnswer? = nil, rejected: [String] = [],
                today: DayKey? = nil, matter: String? = nil) {
        self.door = door; self.shadow = shadow; self.text = text; self.probe = probe; self.rejected = rejected
        self.today = today; self.matter = matter
    }
}

// Plan moved to StillburnRules/Keys/Keys.swift (architecture.md 3.1), Codable with the JS keys.

public struct ProbeQuestion: Decodable, Sendable, Equatable { public let question: String; public let options: [String] }

public enum RestateResult: Sendable, Equatable {
    /// Show the help page. Already counted on the server: send no crisis event.
    case crisis(matter: String?)
    /// Turn away (asking.js declined). Already counted on the server.
    case declined(DeclineKind, matter: String?)
    /// One question with three answers to tap; ask once, then send the answer as `probe`.
    case ask(ProbeQuestion, plan: Plan?, matter: String)
    /// The line to recognise. plan nil: keep the plan the phone already has (or Plan.plain).
    case line(String, source: LineSource, plan: Plan?, matter: String, reason: String?)
}

struct RestateWire: Decodable {
    let crisis: Bool?, decline: DeclineKind?, line: String?, needMore: Bool?, probe: ProbeQuestion?
    let route: Route?, act: Act?, occasion: Bool?, occasionInDays: Int?
    let source: LineSource?, reason: String?, matter: String?
}

extension RestateResult: Decodable {
    public init(from decoder: Decoder) throws {
        let w = try RestateWire(from: decoder)
        let plan = w.route.map { Plan(route: $0, act: w.act, occasion: w.occasion ?? false, occasionInDays: w.occasionInDays) }
        if w.crisis == true { self = .crisis(matter: w.matter); return }
        if let kind = w.decline { self = .declined(kind, matter: w.matter); return }
        guard let matter = w.matter else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "restate: no matter"))
        }
        if w.needMore == true, let q = w.probe { self = .ask(q, plan: plan, matter: matter); return }
        guard let line = w.line else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "restate: no line"))
        }
        self = .line(line, source: w.source ?? .unknown, plan: plan, matter: matter, reason: w.reason)
    }
}

public struct ReadingRequest: Encodable, Sendable {
    public var door: Door
    public var shadow: ShadowKey
    /// The lot's grade, cast on the phone (rules.js lotFor).
    public var grade: Grade
    /// The confirmed line, 1...300.
    public var line: String
    /// Her words, 1...800.
    public var text: String
    public var object: WarmObject?
    /// rules.js isStillNight(natal, sealed).
    public var still: Bool
    public var matter: String?
    public init(door: Door, shadow: ShadowKey, grade: Grade, line: String, text: String, object: WarmObject?, still: Bool, matter: String?) {
        self.door = door; self.shadow = shadow; self.grade = grade; self.line = line; self.text = text
        self.object = object; self.still = still; self.matter = matter
    }
}

public struct ReadingSlotsDTO: Sendable, Equatable {
    public let block: Block
    /// "on your project": follows the block's name. Null: the block's name alone.
    public let focus: String?
    /// The model's verdict sentence. Null: only the prewritten verdict lines.
    public let line: String?
    public let emotion: Emotion
    public let remedy: Remedy
    /// The warm-up object foretold the remedy.
    public let foretold: Bool
    public let source: LineSource
    public let matter: String
    /// Why the model's part was not used ("timeout", "checked: ..."). Debug only: may echo her words.
    public let reason: String?
}

public enum ReadingResult: Sendable, Equatable {
    case crisis(matter: String?)
    case declined(DeclineKind, matter: String?)
    case slots(ReadingSlotsDTO)
}

struct ReadingWire: Decodable {
    let crisis: Bool?, decline: DeclineKind?, block: Block?, focus: String?, line: String?, emotion: Emotion?
    let remedy: Remedy?, foretold: Bool?, source: LineSource?, matter: String?, reason: String?
}

extension ReadingResult: Decodable {
    public init(from decoder: Decoder) throws {
        let w = try ReadingWire(from: decoder)
        if w.crisis == true { self = .crisis(matter: w.matter); return }
        if let kind = w.decline { self = .declined(kind, matter: w.matter); return }
        guard let block = w.block, let remedy = w.remedy, let matter = w.matter else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "reading: incomplete"))
        }
        self = .slots(ReadingSlotsDTO(block: block, focus: w.focus, line: w.line, emotion: w.emotion ?? .other, remedy: remedy,
                                   foretold: w.foretold ?? false, source: w.source ?? .unknown, matter: matter, reason: w.reason))
    }
}

public struct LampRequest: Encodable, Sendable {
    /// Within 2 days of the server's own day, or 400.
    public var sealedDay: DayKey
    public var door: Door, shadow: ShadowKey, block: Block, remedy: Remedy
    /// The lot's King Wen number, 1...64.
    public var lot: Int
    public var grade: Grade
    /// 2...7.
    public var loosenNight: Int
    public var matter: String?
    public init(sealedDay: DayKey, door: Door, shadow: ShadowKey, block: Block, remedy: Remedy, lot: Int, grade: Grade,
                loosenNight: Int, matter: String?) {
        self.sealedDay = sealedDay; self.door = door; self.shadow = shadow; self.block = block; self.remedy = remedy
        self.lot = lot; self.grade = grade; self.loosenNight = loosenNight; self.matter = matter
    }
}
public struct LampLitResponse: Decodable, Sendable { public let id: String; public let night: Int }

public struct TendRequest: Encodable, Sendable { public var id: String; public var day: DayKey
    public init(id: String, day: DayKey) { self.id = id; self.day = day } }

public enum TendResult: Sendable, Equatable {
    case tended(night: Int, missed: Bool)
    /// Already tended on this day.
    case already(night: Int)
    /// The seventh night was tended before; nothing changes.
    case done
}
struct TendWire: Decodable { let night: Int; let missed: Bool?; let already: Bool?; let done: Bool? }
extension TendResult: Decodable {
    public init(from decoder: Decoder) throws {
        let w = try TendWire(from: decoder)
        if w.done == true { self = .done } else if w.already == true { self = .already(night: w.night) }
        else { self = .tended(night: w.night, missed: w.missed ?? false) }
    }
}

public struct CloseRequest: Encodable, Sendable { public var id: String; public var outcome: CloseOutcome; public var day: DayKey
    public init(id: String, outcome: CloseOutcome, day: DayKey) { self.id = id; self.outcome = outcome; self.day = day } }
public struct CloseResponse: Decodable, Sendable {
    /// The lamp's status now: the outcome sent, or what it already was.
    public let status: LampStatus
    public let already: Bool?
}

public struct VerifyRequest: Encodable, Sendable { public var signedTransaction: String
    public init(signedTransaction: String) { self.signedTransaction = signedTransaction } }
public struct VerifyResponse: Decodable, Sendable {
    /// True the first time this transactionId is counted.
    public let added: Bool
    /// The lamps this transaction carries (0 if Apple has revoked it). Not what was credited: read wallet.
    public let lamps: Int
    public let wallet: WalletDTO
}

public struct GiftResponse: Decodable, Sendable { public let given: Bool; public let wallet: WalletDTO }

public struct DeleteRequest: Encodable, Sendable { public let confirm = "delete"; public init() {} }

// MARK: - Funnel events (app.js EVENTS)

public enum EventValue: Encodable, Sendable, Equatable {
    case int(Int), bool(Bool), word(String)
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self { case .int(let v): try c.encode(v); case .bool(let v): try c.encode(v); case .word(let v): try c.encode(v) }
    }
    /// The server keeps a string only if it matches ^[a-z0-9_-]{1,24}$ (case-insensitive).
    public var isKept: Bool {
        guard case .word(let s) = self else { return true }
        return (1...24).contains(s.utf16.count) && s.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "_" || $0 == "-"
        }
    }
}

public struct EventRequest: Encodable, Sendable {
    public let name: String
    public let props: [String: EventValue]?
}

/// home.js's `lamp` prop on the `home` event: no lamp, one lit until tomorrow night, or one due tonight.
public enum HomeLampState: String, Sendable, Equatable { case none, lit, due }

public enum FunnelEvent: Sendable, Equatable {
    case arrive(hour: Int)
    case breath(bucket: String)                 // flash | short | even | deep | long
    case take(object: WarmObject, switched: Bool)
    case birth, wipe, eyes, seal, turn
    /// The guardian appeared in its light (opening.js 51d7779).
    case appear
    /// The main screen (home.js): the dust found there (dust.js level) and where the lamp stands.
    case home(dust: Int, lamp: HomeLampState)
    /// The card's dust cleared, at the level it was.
    case dust(level: Int)
    /// The way in to the asking, from the main screen.
    case ask
    /// "Not tonight": back to the main screen from the asking, and where from (asking.js notNow).
    case notnow(where: String)
    case door(Door, hit: Bool)
    case shadow(Door, ShadowKey)
    case tell(words: Int)
    case restate(source: String, attempt: Int)  // model | template | local
    case confirm(attempt: Int, edited: Bool)
    case plan(route: Route, act: Act?, occasion: Bool)
    case between(given: Bool)
    case reading(source: String, grade: Grade, lot: Int) // model | template | offline | local
    case clear(Remedy)
    case mark(saved: Bool), markAgain(saved: Bool)
    case lamp                                   // night 1, lit
    case tend(night: Int)
    case night(answer: String, again: Bool, gave: Bool) // worse | better | same
    case vow(yes: Bool)
    case close(CloseOutcome)
    case shop(choice: String)
    case paywall(choice: String)
    /// Only when this phone caught it; stored with no account.
    case crisis(where: String)
    /// Only when this phone turned it away.
    case decline(where: String)

    public var request: EventRequest {
        func ev(_ n: String, _ p: [String: EventValue]? = nil) -> EventRequest { EventRequest(name: n, props: p) }
        switch self {
        case .arrive(let h): return ev("arrive", ["hour": .int(h)])
        case .breath(let b): return ev("breath", ["bucket": .word(b)])
        case .take(let o, let s): return ev("take", ["object": .word(o.rawValue), "switched": .bool(s)])
        case .birth: return ev("birth")
        case .wipe: return ev("wipe")
        case .eyes: return ev("eyes")
        case .seal: return ev("seal")
        case .turn: return ev("turn")
        case .appear: return ev("appear")
        case .home(let d, let l): return ev("home", ["dust": .int(d), "lamp": .word(l.rawValue)])
        case .dust(let l): return ev("dust", ["level": .int(l)])
        case .ask: return ev("ask")
        case .notnow(let w): return ev("notnow", ["where": .word(w)])
        case .door(let d, let hit): return ev("door", ["door": .word(d.rawValue), "hit": .bool(hit)])
        case .shadow(let d, let s): return ev("shadow", ["door": .word(d.rawValue), "shadow": .word(s.rawValue)])
        case .tell(let w): return ev("tell", ["words": .int(w)])
        case .restate(let s, let a): return ev("restate", ["source": .word(s), "attempt": .int(a)])
        case .confirm(let a, let e): return ev("confirm", ["attempt": .int(a), "edited": .bool(e)])
        case .plan(let r, let a, let o): return ev("plan", ["route": .word(r.rawValue), "act": .word(a?.rawValue ?? "none"), "occasion": .bool(o)])
        case .between(let g): return ev("between", ["given": .bool(g)])
        case .reading(let s, let g, let l): return ev("reading", ["source": .word(s), "grade": .word(g.rawValue), "lot": .int(l)])
        case .clear(let r): return ev("clear", ["remedy": .word(r.rawValue)])
        case .mark(let s): return ev("mark", ["saved": .bool(s)])
        case .markAgain(let s): return ev("markAgain", ["saved": .bool(s)])
        case .lamp: return ev("lamp", ["night": .int(1)])
        case .tend(let n): return ev("tend", ["night": .int(n)])
        case .night(let a, let again, let gave): return ev("night", ["answer": .word(a), "again": .bool(again), "gave": .bool(gave)])
        case .vow(let yes): return ev("vow", ["answer": .word(yes ? "yes" : "no")])
        case .close(let o): return ev("close", ["outcome": .word(o.rawValue)])
        case .shop(let c): return ev("shop", ["choice": .word(c)])
        case .paywall(let c): return ev("paywall", ["choice": .word(c)])
        case .crisis(let w): return ev("crisis", ["where": .word(w)])
        case .decline(let w): return ev("decline", ["where": .word(w)])
        }
    }
}

// MARK: - Errors

/// Every error body is {"error": code}; 400 "purchase" adds "reason".
public struct ErrorBody: Decodable, Sendable { public let error: String; public let reason: String? }

public enum ServerError: Error, Sendable, Equatable {
    case auth                       // 401 auth: no session, expired, or account deleted
    case invite                     // 403 invite: unknown, revoked or used up
    case origin                     // 403 origin: an Origin header naming another host (never send one)
    case account                    // 403 account: the transaction's appAccountToken is not this account's
    case input                      // 400 input
    case badJSON                    // 400 bad json | aborted
    case purchase(reason: String)   // 400 purchase: not the App Store's, or not for this app
    case needsLamp                  // 402 lamp: balance below 1
    case lampNotFound               // 404 lamp
    case notFound                   // 404 not found: no such route, or the gift switch is off
    case lit                        // 409 lit: another lamp burns
    case notYet                     // 409 not yet: closing before the seventh night was tended
    case staleNotice                // 409 version: consent for a notice version the server no longer shows
    case owned                      // 409 owned: this transaction was counted for another account
    case tooLarge                   // 413 too large
    case jsonOnly                   // 415 json only: Content-Type was not application/json
    case limit                      // 429 limit: daily restate or reading limit
    case busy                       // 429 busy: a model job of hers is running, or too many new sessions from this IP
    case server                     // 500 server
    case purchasesOff               // 503 purchases off
    case unexpected(status: Int, code: String?)

    public init(status: Int, body: ErrorBody?) {
        let code = body?.error
        switch (status, code) {
        case (401, _): self = .auth
        case (403, "invite"): self = .invite
        case (403, "origin"): self = .origin
        case (403, "account"): self = .account
        case (400, "input"): self = .input
        case (400, "bad json"), (400, "aborted"): self = .badJSON
        case (400, "purchase"): self = .purchase(reason: body?.reason ?? "")
        case (402, _): self = .needsLamp
        case (404, "lamp"): self = .lampNotFound
        case (404, _): self = .notFound
        case (409, "lit"): self = .lit
        case (409, "not yet"): self = .notYet
        case (409, "version"): self = .staleNotice
        case (409, "owned"): self = .owned
        case (413, _): self = .tooLarge
        case (415, _): self = .jsonOnly
        case (429, "limit"): self = .limit
        case (429, _): self = .busy
        case (500, _): self = .server
        case (503, _): self = .purchasesOff
        default: self = .unexpected(status: status, code: code)
        }
    }
}

// MARK: - The session token

public enum SessionToken {
    public static let cookieName = "sb_session"
    /// The token from a 201 POST /api/session (its Set-Cookie header). Send it back as "Authorization: Bearer <token>".
    public static func from(_ response: HTTPURLResponse) -> String? {
        if let header = response.value(forHTTPHeaderField: "Set-Cookie"), let t = parse(setCookie: header) { return t }
        guard let url = response.url else { return nil }
        let fields = response.allHeaderFields.reduce(into: [String: String]()) { acc, kv in
            if let k = kv.key as? String, let v = kv.value as? String { acc[k] = v }
        }
        return HTTPCookie.cookies(withResponseHeaderFields: fields, for: url).first { $0.name == cookieName && !$0.value.isEmpty }?.value
    }
    /// "sb_session=<token>; Path=/; HttpOnly; ..." -> "<token>". Nil for the clearing cookie (empty value).
    public static func parse(setCookie header: String) -> String? {
        for piece in header.split(separator: ",") {
            let first = piece.split(separator: ";", maxSplits: 1).first.map(String.init) ?? ""
            let kv = first.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if kv.count == 2, kv[0] == cookieName, !kv[1].isEmpty, kv[1].utf8.count <= 200 { return kv[1] }
        }
        return nil
    }
}
