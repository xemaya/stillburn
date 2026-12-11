// The server in process, for iOS walks and the conformance tests (C; architecture.md 3.13). It answers as
// server/src/app.js does, call by call: the same checks in the same order, the same statuses and error codes, the
// same wallet, lamp, tend and close rules and day windows, on the walk's day clock (the server's day turns at midnight
// in the walk's zone; usage days are UTC days). It plays the client's part as HTTPStillburnAPI does: a request is
// encoded with WireCodec, read by the handler as JSON, answered as JSON and decoded with the same decoders; the bearer
// token comes from the token store, a 201 session stores its token there, and each answer is written to the request
// log with the header names HTTP would carry. It reads the MainActor DayClock, so it is not marked nonisolated.
//
// The walk's `faults` are taken in order, each once, by the first call it names (`call`: a call name such as
// "reading", a StillburnAPI method name, a path, or "*"): `offline` never reaches the server; `status` (with `error`
// as its code) is answered instead of the server's own answer; `error: "lost"` is processed but its answer never
// arrives; `delayMs` holds the answer that long (real ms, on the stage clock), and one held past the client's timeout
// (20 s for restate and reading, 15 s otherwise) ends as a timeout, processed. Only answers that arrive are logged.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

/// What the fake server's model and prewritten lines say. `rules` runs A's rules (StillburnRules), as the real server
/// runs the web's; `standIn` is a fixed stand-in for tests that run before A's rules land.
public struct FakeOracle {
    public var crisis: (String) -> Bool
    public var decline: (String) -> DeclineKind?
    public var shadow: (Door, ShadowKey) -> Shadow?
    public var block: (Shadow, Grade) -> Block
    public var remedy: (_ candidates: [Remedy], _ object: WarmObject?, _ pick: Remedy?, _ still: Bool) -> (remedy: Remedy, foretold: Bool)
    /// copy.js RESTATE_FALLBACK[block].
    public var restateFallback: (Block) -> String

    public init(crisis: @escaping (String) -> Bool, decline: @escaping (String) -> DeclineKind?,
                shadow: @escaping (Door, ShadowKey) -> Shadow?, block: @escaping (Shadow, Grade) -> Block,
                remedy: @escaping ([Remedy], WarmObject?, Remedy?, Bool) -> (remedy: Remedy, foretold: Bool),
                restateFallback: @escaping (Block) -> String) {
        self.crisis = crisis
        self.decline = decline
        self.shadow = shadow
        self.block = block
        self.remedy = remedy
        self.restateFallback = restateFallback
    }

    /// A's rules, and copy.js RESTATE_FALLBACK[block] as the prewritten restatement, as the server answers it
    /// (oracle.js; merge review 13).
    public static var rules: FakeOracle {
        FakeOracle(crisis: { Safety.flagsCrisis($0) }, decline: { Bounds.declineOf($0) },
                   shadow: { Rules.shadowOf($0, $1) }, block: { Rules.blockFor($0, $1) },
                   remedy: { Rules.chooseRemedy(candidates: $0, object: $1, pick: $2, still: $3) },
                   restateFallback: { RESTATE_FALLBACK[$0] })
    }

    /// Fixed answers: "hurt myself" is a crisis, "my lawyer" a legal matter, every shadow's block follows its key, the
    /// remedy is the model's pick or the first candidate.
    public static var standIn: FakeOracle {
        FakeOracle(
            crisis: { $0.lowercased().contains("hurt myself") },
            decline: { $0.lowercased().contains("my lawyer") ? .legal : nil },
            shadow: { door, key in
                guard ShadowKey.valid(for: door).contains(key) else { return nil }
                let i = ShadowKey.allCases.firstIndex(of: key) ?? 0
                return Shadow(key: key, label: key.rawValue, block: Block.allCases[i % Block.allCases.count], cls: "stand-in",
                              remedies: [Remedy.allCases[i % 6], Remedy.allCases[(i + 1) % 6]])
            },
            block: { s, _ in s.block },
            remedy: { c, _, pick, _ in (pick ?? c.first ?? .burn, false) },
            restateFallback: { "The prewritten line for " + $0.rawValue + "." })
    }
}

/// A funnel event the server kept: its name, the account it is tied to (nil for crisis), its props as canonical JSON.
nonisolated public struct KeptEvent: Equatable, Sendable {
    public let name: String
    public let account: String?
    public let props: String?
}

public final class FakeServer: StillburnAPI, @unchecked Sendable {
    /// The invitation a walk's gate is answered with (`server.session` "invite"); it has any number of seats.
    public static let inviteCode = "WALK-GATE"
    /// The lamp a seed lights or closes, so walk files and tests can name it.
    public static let seedLampID = "00000000-0000-4000-8000-00000000a001"
    /// The token of a seeded account's session, put in the token store as if the phone had joined before.
    public static let seedToken = "seed-session"
    /// The stand-in model's lines (server/test/helpers/server.js fakeLlm).
    public static let modelRestateLine = "The one above you takes your work into rooms you are not in, and you have gone quiet."
    public static let modelReadingLine = "Your work went up the stairs under another name, and it is not the measure of you."
    public static let modelFocus = "on your project"

    public struct Limits: Sendable, Equatable {
        public var restatePerDay = 40
        public var readingPerDay = 12
        public var sessionsPerHour = 20
        public var modelPerDay = 600
        public init() {}
    }

    public let config: FakeServerConfig
    public var oracle: FakeOracle
    public var limits = Limits()
    /// POST /api/lamp/gift is open, as on the oracle's server (PREVIEW_FREE_LAMPS=1).
    public var giftOpen = true
    /// Every funnel event the server kept, in order.
    public private(set) var kept: [KeptEvent] = []

    private let day: DayClock
    private let clock: StageClock?
    private let tokens: TokenStore
    private let log: RequestLog?
    private var faults: [WalkFault]

    private var users: [String: User] = [:]
    private var sessions: [String: String] = [:]
    private var lamps: [Lamp] = []
    private var matters: [String: Matter] = [:]
    private var usage: [String: Int] = [:]
    private var purchases: [String: Purchase] = [:]
    private var inflight: Set<String> = []
    private var sessionHits: [Date] = []
    private var seq = 0

    /// `day`: the server's clock. `clock`: the stage clock delays sleep on (none: answers come at once). `tokens`: where
    /// the client keeps its session token. `faults`: the walk's. `log`: the request log the walk turns into `api` lines.
    public init(_ c: FakeServerConfig, day: DayClock, clock: StageClock? = nil, tokens: TokenStore = MemoryTokenStore(),
                faults: [WalkFault] = [], log: RequestLog? = nil, oracle: FakeOracle = .rules) {
        config = c
        self.day = day
        self.clock = clock
        self.tokens = tokens
        self.faults = faults
        self.log = log
        self.oracle = oracle
        if let seed = c.seed { plant(seed) }
    }

    // MARK: StillburnAPI

    public func health() async throws -> HealthResponse {
        try await send(.health, nil, as: HealthResponse.self)
    }

    public func join(invite: String?) async throws -> SessionResponse {
        let body = invite.map { WireCodec.encode(SessionRequest(invite: $0)) } ?? Data("{}".utf8)
        let a = try await exchange(.join, body)
        let r = try WireCodec.decode(SessionResponse.self, status: a.status, data: a.data)
        if a.status == 201, let token = a.token { try tokens.save(token) }
        return r
    }

    public func me() async throws -> MeResponse? {
        let a = try await exchange(.me, nil)
        // As HTTPStillburnAPI: nil only on a 401; any other error throws.
        if a.status == 401 { return nil }
        return try WireCodec.decode(MeResponse.self, status: a.status, data: a.data)
    }

    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse {
        try await send(.consent, WireCodec.encode(r), as: ConsentResponse.self)
    }

    public func setProfile(_ r: ProfileRequest) async throws {
        _ = try await send(.profile, WireCodec.encode(r), as: OKResponse.self)
    }

    public func restate(_ r: RestateRequest) async throws -> RestateResult {
        try await send(.restate, WireCodec.encode(r), as: RestateResult.self)
    }

    public func reading(_ r: ReadingRequest) async throws -> ReadingResult {
        try await send(.reading, WireCodec.encode(r), as: ReadingResult.self)
    }

    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse {
        try await send(.lamp, WireCodec.encode(r), as: LampLitResponse.self)
    }

    public func tend(_ r: TendRequest) async throws -> TendResult {
        try await send(.tend, WireCodec.encode(r), as: TendResult.self)
    }

    public func close(_ r: CloseRequest) async throws -> CloseResponse {
        try await send(.close, WireCodec.encode(r), as: CloseResponse.self)
    }

    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse {
        try await send(.verify, WireCodec.encode(VerifyRequest(signedTransaction: signedTransaction)), as: VerifyResponse.self)
    }

    public func record(_ e: FunnelEvent) async {
        _ = try? await exchange(.event, WireCodec.encode(e.request))
    }

    public func deleteAccount() async throws {
        let a = try await exchange(.delete, WireCodec.encode(DeleteRequest()))
        if a.status == 401 { return }
        _ = try WireCodec.decode(OKResponse.self, status: a.status, data: a.data)
    }

    public func logout() async throws {
        _ = try await send(.logout, nil, as: OKResponse.self)
    }

    #if DEBUG
    public func giftLamp() async throws -> GiftResponse {
        try await send(.gift, nil, as: GiftResponse.self)
    }
    #endif

    // MARK: For tests and walks: the server's side, changed directly

    /// How many accounts exist.
    public var accounts: Int { users.count }

    /// A lamp's status on the server, by id.
    public func status(ofLamp id: String) -> LampStatus? {
        lamps.first { $0.id == id }.flatMap { LampStatus(rawValue: $0.status) }
    }

    /// Closes a lamp on the server as if it had happened elsewhere (lapsed by a later lamp, or closed on another phone).
    public func setStatus(ofLamp id: String, to status: LampStatus, on closed: DayKey? = nil) {
        guard let i = lamps.firstIndex(where: { $0.id == id }) else { return }
        lamps[i].status = status.rawValue
        lamps[i].closedDay = closed ?? serverDay
    }

    /// The account's chart as the server keeps it (mansion nil: never sent, or lost).
    public func profile(of account: String) -> (mansion: Int?, guardian: String?)? {
        users[account].map { ($0.mansion, $0.guardian) }
    }

    /// The account of the token now in the store, if its session is live.
    public var currentAccount: String? {
        tokens.load().flatMap { sessions[$0] }.flatMap { users[$0]?.id }
    }

    /// Ends every session of the account the stored token belongs to: the next call answers 401 (walk R05).
    public func expireSessions() {
        guard let user = currentAccount else { return }
        sessions = sessions.filter { $0.value != user }
    }

    /// The wallet of an account, as /api/me shows it.
    public func walletOf(_ account: String) -> WalletDTO? {
        guard users[account] != nil else { return nil }
        return try? JSONDecoder().decode(WalletDTO.self, from: encode(publicWallet(account)))
    }

    // MARK: The exchange

    struct Answer {
        var status: Int
        var json: FakeJSON
        var user: String?
        var modelJob = false
        var token: String?
    }

    struct Delivered {
        let status: Int
        let data: Data
        let token: String?
    }

    private func send<T: Decodable>(_ call: APICall, _ body: Data?, as: T.Type) async throws -> T {
        let a = try await exchange(call, body)
        return try WireCodec.decode(T.self, status: a.status, data: a.data)
    }

    private func exchange(_ call: APICall, _ body: Data?) async throws -> Delivered {
        try Task.checkCancellation()
        let sent: Data? = call.isPost ? (body ?? Data("{}".utf8)) : nil
        let hadToken = tokens.load() != nil
        let fault = takeFault(call)
        if fault?.offline == true {
            if let ms = fault?.delayMs { try await pause(min(ms, call.timeout * 1000)) }
            throw APIFailure.offline(.notConnectedToInternet)
        }
        var a: Answer
        if let f = fault, let status = f.status {
            a = Answer(status: status, json: .object(["error": .string(f.error ?? Self.code(for: status))]))
        } else {
            a = respond(call, sent)
        }
        let busy = a.modelJob ? a.user : nil
        if let busy { inflight.insert(busy) }
        defer { if let busy { inflight.remove(busy) } }
        if let ms = fault?.delayMs {
            if ms >= call.timeout * 1000 {
                try await pause(call.timeout * 1000)
                throw APIFailure.offline(.timedOut)
            }
            try await pause(ms)
        }
        if fault?.error == "lost", fault?.status == nil { throw APIFailure.offline(.networkConnectionLost) }
        log?.append(.init(method: call.method, path: call.path,
                          headerNames: WireCodec.headerNames(post: call.isPost, token: hadToken, client: false),
                          body: WireCodec.text(sent), status: a.status))
        return Delivered(status: a.status, data: encode(a.json), token: a.token)
    }

    private func takeFault(_ call: APICall) -> WalkFault? {
        guard let i = faults.firstIndex(where: { call.answers(to: $0.call) }) else { return nil }
        return faults.remove(at: i)
    }

    private func pause(_ ms: Double) async throws {
        guard let clock else { return }
        try await clock.sleep(until: clock.now + clock.pace.stage(raw: ms))
    }

    /// The code a forced status carries when the fault names none: the server's own for that status.
    static func code(for status: Int) -> String {
        switch status {
        case 400: return "input"
        case 401: return "auth"
        case 402: return "lamp"
        case 403: return "invite"
        case 404: return "not found"
        case 409: return "lit"
        case 413: return "too large"
        case 415: return "json only"
        case 429: return "busy"
        case 503: return "purchases off"
        default: return "server"
        }
    }

    private func encode(_ v: FakeJSON) -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? e.encode(v)) ?? Data("{}".utf8)
    }

    // MARK: The handler (app.js api())

    private struct Halt: Error {
        let status: Int
        let code: String
        init(_ status: Int, _ code: String) { self.status = status; self.code = code }
    }

    private func respond(_ call: APICall, _ body: Data?) -> Answer {
        do {
            return try route(call, body)
        } catch let h as Halt {
            return Answer(status: h.status, json: .object(["error": .string(h.code)]))
        } catch {
            return Answer(status: 500, json: .object(["error": "server"]))
        }
    }

    private func route(_ call: APICall, _ body: Data?) throws -> Answer {
        if call == .health { return Answer(status: 200, json: ["ok": .bool(true), "model": .bool(config.ai)]) }
        if call == .join { return try session(body) }
        guard let user = authenticate() else { throw Halt(401, "auth") }
        switch call {
        case .me: return Answer(status: 200, json: me(user), user: user)
        case .verify: return try verify(user, body)
        case .gift: return try gift(user)
        case .consent: return try consent(user, body)
        case .delete: return try delete(user, body)
        case .logout:
            if let t = tokens.load() { sessions[t] = nil }
            return Answer(status: 200, json: ["ok": .bool(true)], user: user)
        case .profile: return try setProfile(user, body)
        case .restate: return try restate(user, body)
        case .reading: return try reading(user, body)
        case .lamp: return try lamp(user, body)
        case .tend: return try tend(user, body)
        case .close: return try close(user, body)
        case .event: return try event(user, body)
        default: throw Halt(404, "not found")
        }
    }

    private func readJSON(_ body: Data?, limit: Int = 16 * 1024) throws -> [String: FakeJSON] {
        let d = body ?? Data()
        if d.count > limit { throw Halt(413, "too large") }
        if d.isEmpty { return [:] }
        guard let v = try? JSONDecoder().decode(FakeJSON.self, from: d) else { throw Halt(400, "bad json") }
        if case .object(let o) = v { return o }
        return [:]
    }

    private func authenticate() -> String? {
        guard let token = tokens.load(), token.utf16.count <= 200, let id = sessions[token], users[id] != nil else { return nil }
        return id
    }

    private func session(_ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        if let user = authenticate() { return Answer(status: 200, json: ["user": publicUser(user)], user: user) }
        let now = day.now()
        sessionHits = sessionHits.filter { now.timeIntervalSince($0) < 3600 }
        if sessionHits.count >= limits.sessionsPerHour { throw Halt(429, "busy") }
        sessionHits.append(now)
        if config.session != "open" {
            guard Self.normalizeInvite(b["invite"]?.string) == Self.inviteCode else { throw Halt(403, "invite") }
        }
        let user = newUser()
        let token = config.session == "open" ? (tokens.load() ?? "fake-session-\(seq)") : "fake-session-\(seq)"
        sessions[token] = user
        keep(user, "join", nil)
        return Answer(status: 201, json: ["user": publicUser(user)], user: user, token: token)
    }

    /// app.js normalizeInvite: letters and digits, upper case, "XXXX-XXXX".
    public static func normalizeInvite(_ code: String?) -> String? {
        let s = String((code ?? "").uppercased().unicodeScalars.filter {
            ("A"..."Z").contains($0) || ("0"..."9").contains($0)
        }.map(Character.init))
        guard s.count == 8 else { return nil }
        return String(s.prefix(4)) + "-" + String(s.suffix(4))
    }

    private func me(_ user: String) -> FakeJSON {
        let provider = config.provider ?? ""
        return [
            "user": publicUser(user),
            "lamps": .array(lamps.filter { $0.user == user }.map(publicLamp)),
            "model": .bool(config.ai),
            "ai": ["on": .bool(config.ai), "provider": provider.isEmpty ? .null : .string(provider), "version": .string(noticeVersion)],
            "consent": publicConsent(users[user]?.consents.last),
            "wallet": publicWallet(user),
            "appAccountToken": .string(appAccountToken(user)),
        ]
    }

    private func verify(_ user: String, _ body: Data?) throws -> Answer {
        if !config.purchases { throw Halt(503, "purchases off") }
        let b = try readJSON(body, limit: 64 * 1024)
        func refuse(_ reason: String) -> Answer {
            Answer(status: 400, json: ["error": "purchase", "reason": .string(reason)], user: user)
        }
        guard let jws = b["signedTransaction"]?.string else { return refuse("format") }
        let p: [String: Any]
        switch FakeStore.read(jws) {
        case .failure(let r): return refuse(r.reason)
        case .success(let payload): p = payload
        }
        guard p["bundleId"] as? String == FakeStore.bundleID else { return refuse("bundle") }
        guard let env = p["environment"] as? String, ["Production", "Sandbox"].contains(env) else { return refuse("environment") }
        guard let product = p["productId"] as? String, let each = ProductID(rawValue: product)?.lamps else { return refuse("product") }
        guard let id = p["transactionId"] as? String, (1...30).contains(id.count), id.allSatisfy(\.isASCII), id.allSatisfy(\.isNumber) else {
            return refuse("format")
        }
        let quantity = (p["quantity"] as? NSNumber)?.doubleValue ?? 1
        guard quantity.rounded() == quantity, (1...10).contains(quantity) else { return refuse("quantity") }
        let account = (p["appAccountToken"] as? String)?.lowercased()
        guard let account, account == appAccountToken(user) else { throw Halt(403, "account") }
        if let known = purchases[id], known.user != user { throw Halt(409, "owned") }
        let added = purchases[id] == nil
        if added {
            purchases[id] = Purchase(id: id, user: user, product: product, lamps: each * Int(quantity), preview: false, revoked: 0, seq: next())
        }
        return Answer(status: 200, json: ["added": .bool(added), "lamps": .int(each * Int(quantity)), "wallet": publicWallet(user)],
                      user: user)
    }

    private func gift(_ user: String) throws -> Answer {
        if !giftOpen { throw Halt(404, "not found") }
        var given = false
        if wallet(user).balance < 1 {
            let id = "gift-\(next())"
            purchases[id] = Purchase(id: id, user: user, product: "preview.gift", lamps: 1, preview: true, revoked: 0, seq: seq)
            given = true
        }
        return Answer(status: 200, json: ["given": .bool(given), "wallet": publicWallet(user)], user: user)
    }

    private func consent(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let ai = b["ai"]?.bool, let health = b["health"]?.bool else { throw Halt(400, "input") }
        guard b["version"]?.string == noticeVersion else { throw Halt(409, "version") }
        users[user]?.consents.append(Consent(version: noticeVersion, provider: config.provider ?? "", ai: ai, health: health, at: nowMs))
        return Answer(status: 200, json: ["consent": publicConsent(users[user]?.consents.last)], user: user)
    }

    private func delete(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard b["confirm"]?.string == "delete" else { throw Halt(400, "input") }
        if inflight.contains(user) { throw Halt(429, "busy") }
        users[user] = nil
        sessions = sessions.filter { $0.value != user }
        lamps.removeAll { $0.user == user }
        matters = matters.filter { $0.value.user != user }
        purchases = purchases.filter { $0.value.user != user }
        usage = usage.filter { !$0.key.hasPrefix(user + "|") }
        kept = kept.filter { $0.account != user }
        keep(nil, "deleted", nil)
        return Answer(status: 200, json: ["ok": .bool(true)], user: user)
    }

    private func setProfile(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let mansion = b["mansion"]?.int, (0...26).contains(mansion), let g = b["guardian"]?.string,
              GuardianKey(rawValue: g) != nil else { throw Halt(400, "input") }
        users[user]?.mansion = mansion
        users[user]?.guardian = g
        return Answer(status: 200, json: ["ok": .bool(true)], user: user)
    }

    private func restate(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let (door, key) = shadowKeys(b), let text = Self.str(b["text"], 800), text.utf16.count >= 2 else {
            throw Halt(400, "input")
        }
        var probe: (question: String, answer: String)?
        if let p = b["probe"], p.truthy {
            guard let q = Self.str(p["question"], 160), let a = Self.str(p["answer"], 160) else { throw Halt(400, "input") }
            probe = (q, a)
        }
        var rejected: [String] = []
        if case .array(let r)? = b["rejected"] { rejected = Array(r.compactMap { Self.str($0, 300) }.prefix(3)) }
        let matter = matterOf(b["matter"], user) ?? newMatter(user)
        if oracle.crisis(text) || (probe.map { oracle.crisis($0.answer) } ?? false) {
            keep(nil, "crisis", ["where": "restate-server"])
            return Answer(status: 200, json: ["crisis": .bool(true), "matter": .string(matter)], user: user)
        }
        if let kind = oracle.decline(text) ?? probe.flatMap({ oracle.decline($0.answer) }) {
            matters[matter]?.declined = true
            keep(user, "decline", ["where": "server"])
            return Answer(status: 200, json: ["decline": .string(kind.rawValue), "matter": .string(matter)], user: user)
        }
        guard let shadow = oracle.shadow(door, key) else { throw Halt(400, "input") }
        let allowed = (matters[matter]?.restates ?? 0) < 3 && consented(user)
        let useModel = try modelJob(user, "restate", limits.restatePerDay, allowed: allowed)
        if useModel { matters[matter]?.restates += 1 }
        var out: [String: FakeJSON] = ["line": .string(oracle.restateFallback(shadow.block)), "needMore": .bool(false),
                                       "probe": .null, "crisis": .bool(false), "source": "template"]
        if useModel {
            let plan: [String: FakeJSON] = ["route": "knot", "act": .null, "occasion": .bool(false), "occasionInDays": .null]
            switch config.model ?? "fake" {
            case "down":
                out["reason"] = "timeout"
            case "crisis":
                out = ["crisis": .bool(true)]
                keep(nil, "crisis", ["where": "restate-model"])
            case "probe" where probe == nil && rejected.isEmpty:
                out = ["line": .null, "needMore": .bool(true), "crisis": .bool(false), "source": "model",
                       "probe": ["question": "Is it the work, or the way it is seen?",
                                 "options": .array(["The work", "The way it is seen", "Both"])]]
                out.merge(plan) { $1 }
            default:
                if rejected.contains(Self.modelRestateLine) {
                    out.merge(plan) { $1 }
                    out["reason"] = "checked"
                } else {
                    out = ["line": .string(Self.modelRestateLine), "needMore": .bool(false), "probe": .null,
                           "crisis": .bool(false), "source": "model"]
                    out.merge(plan) { $1 }
                }
            }
        }
        if case .string(let r)? = out["route"] { matters[matter]?.route = r }
        out["matter"] = .string(matter)
        return Answer(status: 200, json: .object(out), user: user, modelJob: true)
    }

    private func reading(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        let object = b["object"].flatMap { $0 == .null ? nil : $0 }
        guard let (door, key) = shadowKeys(b), let line = Self.str(b["line"], 300), let text = Self.str(b["text"], 800),
              let gradeName = b["grade"]?.string, let grade = Grade(rawValue: gradeName),
              object == nil || object?.string.flatMap(WarmObject.init(rawValue:)) != nil,
              let still = b["still"]?.bool else { throw Halt(400, "input") }
        if oracle.crisis(text) || oracle.crisis(line) {
            keep(nil, "crisis", ["where": "reading-server"])
            return Answer(status: 200, json: ["crisis": .bool(true)], user: user)
        }
        let matter = matterOf(b["matter"], user) ?? newMatter(user)
        if let kind = oracle.decline(text) ?? oracle.decline(line) {
            matters[matter]?.declined = true
            keep(user, "decline", ["where": "server"])
            return Answer(status: 200, json: ["decline": .string(kind.rawValue), "matter": .string(matter)], user: user)
        }
        if wallet(user).balance < 1 { throw Halt(402, "lamp") }
        guard let shadow = oracle.shadow(door, key) else { throw Halt(400, "input") }
        let allowed = (matters[matter]?.readings ?? 0) < 1 && consented(user)
        let useModel = try modelJob(user, "reading", limits.readingPerDay, allowed: allowed)
        if useModel { matters[matter]?.readings += 1 }
        let block = oracle.block(shadow, grade)
        let candidates = shadow.remedies
        let warm = object?.string.flatMap(WarmObject.init(rawValue:))
        func slots(focus: FakeJSON, line: FakeJSON, emotion: String, source: String, pick: Remedy?) -> [String: FakeJSON] {
            let r = oracle.remedy(candidates, warm, pick, still)
            return ["block": .string(block.rawValue), "focus": focus, "line": line, "emotion": .string(emotion),
                    "crisis": .bool(false), "source": .string(source), "remedy": .string(r.remedy.rawValue),
                    "foretold": .bool(r.foretold)]
        }
        var out = slots(focus: .null, line: .null, emotion: "other", source: "template", pick: nil)
        if useModel {
            switch config.model ?? "fake" {
            case "down":
                out["reason"] = "timeout"
            case "crisis":
                out = ["crisis": .bool(true)]
                keep(nil, "crisis", ["where": "reading-model"])
            default:
                out = slots(focus: .string(Self.modelFocus), line: .string(Self.modelReadingLine), emotion: "anger",
                            source: "model", pick: candidates.contains(.burn) ? .burn : nil)
            }
        }
        out["matter"] = .string(matter)
        return Answer(status: 200, json: .object(out), user: user, modelJob: true)
    }

    private func lamp(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        let sealed = b["sealedDay"]?.string.flatMap(DayKey.init)
        guard let sealed, abs(DayKey.daysBetween(serverDay, sealed)) <= 2, let (door, key) = shadowKeys(b),
              let block = b["block"]?.string, Block(rawValue: block) != nil,
              let remedy = b["remedy"]?.string, Remedy(rawValue: remedy) != nil,
              let lot = b["lot"]?.int, (1...64).contains(lot), let grade = b["grade"]?.string, Grade(rawValue: grade) != nil,
              let loosen = b["loosenNight"]?.int, (2...7).contains(loosen) else { throw Halt(400, "input") }
        if let burning = lamps.last(where: { $0.user == user && $0.status == "lit" }) {
            let idle = DayKey.daysBetween(burning.tends.last?.day ?? burning.sealed, sealed)
            if idle <= 14 { throw Halt(409, "lit") }
            setStatus(ofLamp: burning.id, to: .lapsed, on: sealed)
        }
        if wallet(user).balance < 1 { throw Halt(402, "lamp") }
        let id = uuid()
        lamps.append(Lamp(id: id, user: user, sealed: sealed, door: door.rawValue, shadow: key.rawValue, block: block,
                          remedy: remedy, lot: lot, grade: grade, loosen: loosen, status: "lit", closedDay: nil,
                          matter: matterOf(b["matter"], user), tends: [Tend(night: 1, day: sealed)]))
        return Answer(status: 201, json: ["id": .string(id), "night": .int(1)], user: user)
    }

    private func tend(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let id = b["id"]?.string, let i = lamps.firstIndex(where: { $0.id == id && $0.user == user }) else {
            throw Halt(404, "lamp")
        }
        // The lamp waits for her through missed nights, however many (server 1eb0923): a lamp no longer lit tends no
        // more, and any day from its sealed day on is taken.
        if lamps[i].status != "lit" { throw Halt(409, lamps[i].status) }
        let day = b["day"]?.string.flatMap(DayKey.init)
        let since = day.map { DayKey.daysBetween(lamps[i].sealed, $0) } ?? -1
        guard let day, since >= 0, let last = lamps[i].tends.last else { throw Halt(400, "input") }
        if last.day == day { return Answer(status: 200, json: ["night": .int(last.night), "already": .bool(true)], user: user) }
        let gap = DayKey.daysBetween(last.day, day)
        if gap < 0 { throw Halt(400, "input") }
        if last.night >= 7 { return Answer(status: 200, json: ["night": .int(7), "done": .bool(true)], user: user) }
        lamps[i].tends.append(Tend(night: last.night + 1, day: day))
        return Answer(status: 200, json: ["night": .int(last.night + 1), "missed": .bool(gap > 1)], user: user)
    }

    private func close(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let id = b["id"]?.string, let i = lamps.firstIndex(where: { $0.id == id && $0.user == user }) else {
            throw Halt(404, "lamp")
        }
        guard let outcome = b["outcome"]?.string, ["returned", "tied"].contains(outcome) else { throw Halt(400, "input") }
        let lamp = lamps[i]
        if lamp.status != "lit" {
            return Answer(status: 200, json: ["status": .string(lamp.status), "already": .bool(true)], user: user)
        }
        guard let last = lamp.tends.last, last.night >= 7 else { throw Halt(409, "not yet") }
        let day = b["day"]?.string.flatMap(DayKey.init)
        let after = day.map { DayKey.daysBetween(last.day, $0) } ?? -1
        // However long after the seventh night (server 1eb0923).
        guard let day, after >= (outcome == "returned" ? 1 : 0) else { throw Halt(400, "input") }
        lamps[i].status = outcome
        lamps[i].closedDay = day
        return Answer(status: 200, json: ["status": .string(outcome)], user: user)
    }

    private func event(_ user: String, _ body: Data?) throws -> Answer {
        let b = try readJSON(body)
        guard let name = b["name"]?.string, let allowed = Self.events[name] else { throw Halt(400, "input") }
        var props: [String: FakeJSON]?
        if let p = b["props"], p.truthy, p.isObjectLike {
            var kept: [String: FakeJSON] = [:]
            for k in allowed {
                switch p[k] {
                case .number(let n)?: kept[k] = .number(n)
                case .bool(let v)?: kept[k] = .bool(v)
                case .string(let s)? where EventValue.word(s).isKept: kept[k] = .string(s)
                default: break
                }
            }
            props = kept
        }
        keep(name == "crisis" ? nil : user, name, props)
        return Answer(status: 200, json: ["ok": .bool(true)], user: user)
    }

    /// app.js EVENTS: the funnel events and the props each may carry. app.js still lists wipe and eyes, which the
    /// 51d7779 opening no longer sends; they are left out here.
    static let events: [String: [String]] = [
        "arrive": ["hour"], "breath": ["bucket"], "take": ["object", "switched"], "birth": [], "appear": [], "seal": [],
        "home": ["dust", "lamp"], "dust": ["level"], "ask": [], "notnow": ["where"],
        "door": ["door", "hit"], "shadow": ["door", "shadow"], "tell": ["words"],
        "restate": ["source", "attempt"], "confirm": ["attempt", "edited"], "turn": [], "reading": ["source", "grade", "lot"],
        "clear": ["remedy"], "lamp": ["night"], "tend": ["night"], "vow": ["answer"], "crisis": ["where"],
        "decline": ["where"], "plan": ["route", "act", "occasion"], "between": ["given"], "mark": ["saved"],
        "markAgain": ["saved"], "night": ["answer", "again", "gave"], "close": ["outcome"], "shop": ["choice"],
        "paywall": ["choice"],
    ]

    // MARK: The store (store.js)

    private struct User {
        let id: String
        let since: Int64
        var guardian: String?
        var mansion: Int?
        var accountToken: String?
        var consents: [Consent] = []
    }

    private struct Consent {
        let version: String
        let provider: String
        let ai: Bool
        let health: Bool
        let at: Int64
    }

    private struct Tend {
        let night: Int
        let day: DayKey
    }

    private struct Lamp {
        let id: String
        let user: String
        let sealed: DayKey
        let door: String
        let shadow: String
        let block: String
        let remedy: String
        let lot: Int
        let grade: String
        let loosen: Int
        var status: String
        var closedDay: DayKey?
        let matter: String?
        var tends: [Tend]
    }

    private struct Matter {
        let id: String
        let user: String
        var restates = 0
        var readings = 0
        var declined = false
        var route: String?
    }

    private struct Purchase {
        let id: String
        let user: String
        let product: String
        let lamps: Int
        let preview: Bool
        var revoked: Int
        let seq: Int
    }

    private var noticeVersion: String { config.noticeVersion ?? AI_NOTICE.version }

    private var nowMs: Int64 { Int64((day.now().timeIntervalSince1970 * 1000).rounded()) }

    /// The server's own day: civilOf(new Date(), 0) in the server's zone, the walk's.
    var serverDay: DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = day.zone
        let c = cal.dateComponents([.year, .month, .day], from: day.now())
        return DayKey(y: c.year ?? 1970, m: c.month ?? 1, d: c.day ?? 1) ?? DayKey(y: 1970, m: 1, d: 1)!
    }

    /// The usage day: the UTC date, as utcDay().
    private var usageDay: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let c = cal.dateComponents([.year, .month, .day], from: day.now())
        return DayKey(y: c.year ?? 1970, m: c.month ?? 1, d: c.day ?? 1)?.description ?? "1970-01-01"
    }

    private func next() -> Int {
        seq += 1
        return seq
    }

    /// Lowercase UUIDs from a counter, so every run names the same things the same way.
    private func uuid() -> String {
        let n = next()
        let hex = String(n, radix: 16)
        return "00000000-0000-4000-8000-" + String(repeating: "0", count: max(0, 12 - hex.count)) + hex
    }

    private func newUser() -> String {
        let id = uuid()
        users[id] = User(id: id, since: nowMs)
        return id
    }

    private func appAccountToken(_ user: String) -> String {
        if let t = users[user]?.accountToken { return t }
        let t = uuid()
        users[user]?.accountToken = t
        return t
    }

    private func newMatter(_ user: String) -> String {
        let id = uuid()
        matters[id] = Matter(id: id, user: user)
        return id
    }

    private func matterOf(_ v: FakeJSON?, _ user: String) -> String? {
        guard let id = v?.string, id.utf16.count <= 64, let m = matters[id], m.user == user else { return nil }
        return m.id
    }

    private func consented(_ user: String) -> Bool {
        guard let c = users[user]?.consents.last else { return false }
        return c.version == noticeVersion && c.provider == (config.provider ?? "") && c.ai && c.health
    }

    /// app.js modelJob: the person's daily limit, one job of hers at a time, then the global cap. True: the model.
    private func modelJob(_ user: String, _ kind: String, _ perDay: Int, allowed: Bool) throws -> Bool {
        let key = user + "|" + usageDay + "|" + kind
        if (usage[key] ?? 0) >= perDay { throw Halt(429, "limit") }
        if inflight.contains(user) { throw Halt(429, "busy") }
        usage[key, default: 0] += 1
        let global = "*|" + usageDay + "|model"
        let useModel = allowed && config.ai && (usage[global] ?? 0) < limits.modelPerDay
        if useModel { usage[global, default: 0] += 1 }
        return useModel
    }

    private func wallet(_ user: String) -> (balance: Int, free: Int, bought: Int, refunded: Int, given: Int, used: Int) {
        let mine = purchases.values.filter { $0.user == user }
        let bought = mine.filter { !$0.preview }.reduce(0) { $0 + $1.lamps }
        let refunded = mine.filter { !$0.preview }.reduce(0) { $0 + $1.revoked }
        let given = mine.filter(\.preview).reduce(0) { $0 + $1.lamps - $1.revoked }
        let used = lamps.filter { $0.user == user }.count
        let free = config.freeLamps
        return (free + bought - refunded + given - used, free, bought, refunded, given, used)
    }

    private func keep(_ account: String?, _ name: String, _ props: [String: FakeJSON]?) {
        kept.append(KeptEvent(name: name, account: account, props: props.flatMap { WireCodec.text(encode(.object($0))) }))
    }

    private func shadowKeys(_ b: [String: FakeJSON]) -> (Door, ShadowKey)? {
        guard let d = b["door"]?.string.flatMap(Door.init(rawValue:)), let k = b["shadow"]?.string.flatMap(ShadowKey.init(rawValue:)),
              ShadowKey.valid(for: d).contains(k) else { return nil }
        return (d, k)
    }

    /// app.js str(): a string whose trimmed length is at most `max`, trimmed; an empty one counts as none.
    static func str(_ v: FakeJSON?, _ max: Int) -> String? {
        guard let s = v?.string else { return nil }
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty || t.utf16.count > max ? nil : t
    }

    private func publicUser(_ id: String) -> FakeJSON {
        guard let u = users[id] else { return .null }
        return ["id": .string(u.id), "since": .int(Int(u.since)), "guardian": u.guardian.map(FakeJSON.string) ?? .null,
                "mansion": u.mansion.map(FakeJSON.int) ?? .null]
    }

    private func publicConsent(_ c: Consent?) -> FakeJSON {
        guard let c else { return .null }
        let current = c.version == noticeVersion && c.provider == (config.provider ?? "")
        return ["version": .string(c.version), "provider": c.provider.isEmpty ? .null : .string(c.provider), "ai": .bool(c.ai),
                "health": .bool(c.health), "at": .int(Int(c.at)), "current": .bool(current),
                "granted": .bool(current && c.ai && c.health)]
    }

    private func publicWallet(_ user: String) -> FakeJSON {
        let w = wallet(user)
        return ["balance": .int(w.balance), "free": .int(w.free), "bought": .int(w.bought), "refunded": .int(w.refunded),
                "given": .int(w.given), "used": .int(w.used),
                "products": .array(ProductID.allCases.map { .string($0.rawValue) }), "purchases": .bool(config.purchases),
                "gift": .bool(giftOpen)]
    }

    private func publicLamp(_ l: Lamp) -> FakeJSON {
        ["id": .string(l.id), "sealedDay": .string(l.sealed.description), "door": .string(l.door), "shadow": .string(l.shadow),
         "block": .string(l.block), "remedy": .string(l.remedy), "lot": .int(l.lot), "grade": .string(l.grade),
         "loosenNight": .int(l.loosen), "status": .string(l.status), "night": .int(l.tends.last?.night ?? 1),
         "lastDay": .string((l.tends.last?.day ?? l.sealed).description)]
    }

    // MARK: Seeds (FakeServerConfig.seed)

    /// A named server state for R walks and tests. Every seed is an account whose session token is already in the
    /// store, as on a phone that joined before:
    /// - "account": its chart sent (mansion 0, the first guardian);
    /// - "mansionNull": no chart on the server (walk R03);
    /// - "lit": its chart, and a lamp sealed yesterday, tended once (walk R01);
    /// - "lapsed", "tied", "returned": its chart, and that lamp closed so (walk R02); tied and returned after seven
    ///   nights;
    /// - "seventh": its chart, and a lamp sealed eight days ago, tended seven nights (the last two days ago), still lit:
    ///   a phone that let it go lost its close (ReconcileTests, HostTests).
    private func plant(_ seed: String) {
        let user = newUser()
        sessions[Self.seedToken] = user
        try? tokens.save(Self.seedToken)
        guard seed != "mansionNull" else { return }
        users[user]?.mansion = 0
        users[user]?.guardian = GuardianKey.allCases[0].rawValue
        let today = serverDay
        func add(_ days: Int) -> DayKey {
            let e = today.epochDay + days
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: "UTC")!
            let d = Date(timeIntervalSince1970: Double(e) * 86_400)
            let c = cal.dateComponents([.year, .month, .day], from: d)
            return DayKey(y: c.year ?? 1970, m: c.month ?? 1, d: c.day ?? 1) ?? today
        }
        func lamp(sealed: DayKey, nights: Int, status: String, closed: DayKey?) {
            let tends = (0..<nights).map { Tend(night: $0 + 1, day: add(DayKey.daysBetween(today, sealed) + $0)) }
            lamps.append(Lamp(id: Self.seedLampID, user: user, sealed: sealed, door: "work", shadow: "above", block: "hiddenHand",
                              remedy: "burn", lot: 1, grade: "even", loosen: 3, status: status, closedDay: closed, matter: nil,
                              tends: tends))
        }
        switch seed {
        case "lit": lamp(sealed: add(-1), nights: 1, status: "lit", closed: nil)
        case "lapsed": lamp(sealed: add(-20), nights: 2, status: "lapsed", closed: add(-2))
        case "tied": lamp(sealed: add(-8), nights: 7, status: "tied", closed: add(-2))
        case "returned": lamp(sealed: add(-9), nights: 7, status: "returned", closed: add(-1))
        case "seventh": lamp(sealed: add(-8), nights: 7, status: "lit", closed: nil)
        default: break
        }
    }
}

// MARK: - JSON as the handler reads and writes it

/// JSON.parse's values: what the server's handler checks a request against, and what it answers with.
nonisolated enum FakeJSON: Codable, Equatable, ExpressibleByStringLiteral, ExpressibleByDictionaryLiteral, ExpressibleByArrayLiteral {
    case null, bool(Bool), number(Double), string(String), array([FakeJSON]), object([String: FakeJSON])

    static func int(_ i: Int) -> FakeJSON { .number(Double(i)) }

    init(stringLiteral value: String) { self = .string(value) }
    init(dictionaryLiteral elements: (String, FakeJSON)...) { self = .object(Dictionary(uniqueKeysWithValues: elements)) }
    init(arrayLiteral elements: FakeJSON...) { self = .array(elements) }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([FakeJSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: FakeJSON].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let n):
            if n.rounded() == n, abs(n) < 9e15 { try c.encode(Int64(n)) } else { try c.encode(n) }
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }

    subscript(key: String) -> FakeJSON? {
        if case .object(let o) = self { return o[key] }
        return nil
    }

    var string: String? { if case .string(let s) = self { return s }; return nil }
    var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    /// Number.isInteger.
    var int: Int? {
        if case .number(let n) = self, n.rounded() == n, abs(n) < 9e15 { return Int(n) }
        return nil
    }
    /// JavaScript truthiness.
    var truthy: Bool {
        switch self {
        case .null: return false
        case .bool(let b): return b
        case .number(let n): return n != 0 && !n.isNaN
        case .string(let s): return !s.isEmpty
        case .array, .object: return true
        }
    }
    /// typeof v === 'object' (arrays included).
    var isObjectLike: Bool {
        switch self { case .array, .object: return true; default: return false }
    }
}
