// Replays a walk's tape (B; architecture.md 3.13, 5.3): each request the app makes is matched with a call of the tape,
// and the tape's answer is decoded into the contract's types. An unmatched request is a failure: it is kept in
// `failures`, answered as a lost network would be, and the walk test fails on it. Nonisolated with a lock round its
// state (probe-contracts TapeAPI2); its methods are nonsending, so calls made in order on the main actor match in order.
//
// Matching. A request matches a call when method, path and body are equal, the body written as tape.mjs writes it:
// canonical JSON (keys sorted at every level, null members left out), with the ids TapeAPI handed out, and any id new to
// the tape, as `<id:n>`, signed transactions as `<jws:n>`, both numbered by first appearance as the tape numbers them,
// and the account token as `<acct>`. The invite is sent as the walk's literal `<invite>`. Calls are matched in the
// tape's order, except events: the web posts an event the moment it happens, while Flow.event hands it to a background
// task, so an event may arrive after a request the web made later. An event matches the first unmatched event of the
// tape with its body; every other request must be the tape's next request that is not an event.
//
// Answers. A 2xx answer is decoded with its placeholders turned into values: `<id:n>` into a fixed UUID per n
// (TapeAPI.uuid), `<acct>` into TapeAPI.account, `<jws:n>` into a token of a signed transaction's shape. Other statuses
// are the server's errors, read as ServerError: me() is nil on any of them and record() swallows them, as api.js does,
// and deleteAccount() counts a 401 as done. A call the walk's fault took offline throws as a lost network.
//
// Each request answered is written to the RequestLog with its body as sent, raw ids included: the walk's `api` line,
// whose ids Transcript.render numbers, as the golden numbers the server's own. Nothing is written for a call that got
// no answer (offline, or unmatched), as on the web.
//
// Late answers. A call the walk's fault held back carries `delayMs` (tape.mjs): its answer, and its log entry, wait that
// long on the stage clock, as the web waited for them (review 1210-B 2). Without a clock they come at once.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

nonisolated public final class TapeAPI: StillburnAPI, @unchecked Sendable {
    private let lock = NSLock()
    private let tape: Tape
    private let log: RequestLog
    /// The stage clock a late answer waits on.
    private let clock: (any StageClock)?
    private var used: [Bool]
    /// Lowercased UUID -> its n in the tape's numbering.
    private var ids: [String: Int] = [:]
    private var nextID = 1
    private var jws: [String: Int] = [:]
    private var problems: [String] = []
    private var asked = 0

    public init(tape: Tape, log: RequestLog, clock: (any StageClock)? = nil) {
        self.tape = tape
        self.log = log
        self.clock = clock
        used = Array(repeating: false, count: tape.calls.count)
    }

    /// Every request the tape could not answer, in order. Empty on a good replay.
    public var failures: [String] { lock.withLock { problems } }

    /// The tape's calls no request has matched yet. Empty when a walk asked for everything the web did.
    public var unmatched: [Tape.Call] {
        lock.withLock { tape.calls.indices.filter { !used[$0] }.map { tape.calls[$0] } }
    }

    /// The UUID handed out for `<id:n>`.
    public static func uuid(_ n: Int) -> String {
        let hex = String(n, radix: 16)
        return "7a9e0000-0000-4000-8000-" + String(repeating: "0", count: max(0, 12 - hex.count)) + hex
    }

    /// The account token handed out for `<acct>`.
    public static let account = "acc00000-0000-4000-8000-000000000ac7"

    /// The signed transaction handed out for `<jws:n>`: three base64url parts, as tape.mjs recognises one.
    public static func signed(_ n: Int) -> String { "eyJ0YXBlIjp0cnVlfQ.eyJqd3MiOjF9.tape\(n)" }

    // MARK: The contract

    public func health() async throws -> HealthResponse { try await value(exchange("GET", "/api/health", nil)) }

    public func join(invite: String?) async throws -> SessionResponse {
        try await value(exchange("POST", "/api/session", invite.map { body(SessionRequest(invite: $0)) } ?? "{}"))
    }

    public func me() async throws -> MeResponse? {
        let a = try await exchange("GET", "/api/me", nil)
        // As HTTPStillburnAPI (api.js me()): nil only on a 401, the server's word that there is no account; any other
        // error throws, so the boot asks again.
        if a.status == 401 { return nil }
        return try value(a)
    }

    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse {
        try await value(exchange("POST", "/api/consent", body(r)))
    }

    public func setProfile(_ r: ProfileRequest) async throws {
        let _: OKResponse = try await value(exchange("POST", "/api/profile", body(r)))
    }

    public func restate(_ r: RestateRequest) async throws -> RestateResult { try await value(exchange("POST", "/api/restate", body(r))) }
    public func reading(_ r: ReadingRequest) async throws -> ReadingResult { try await value(exchange("POST", "/api/reading", body(r))) }
    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse { try await value(exchange("POST", "/api/lamp", body(r))) }
    public func tend(_ r: TendRequest) async throws -> TendResult { try await value(exchange("POST", "/api/lamp/tend", body(r))) }
    public func close(_ r: CloseRequest) async throws -> CloseResponse { try await value(exchange("POST", "/api/lamp/close", body(r))) }

    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse {
        try await value(exchange("POST", "/api/iap/verify", body(VerifyRequest(signedTransaction: signedTransaction))))
    }

    public func record(_ e: FunnelEvent) async {
        _ = try? await exchange("POST", "/api/event", body(e.request))
    }

    public func deleteAccount() async throws {
        let a = try await exchange("POST", "/api/account/delete", body(DeleteRequest()))
        if a.status == 401 || (200..<300).contains(a.status) { return }
        throw serverError(a)
    }

    public func logout() async throws {
        let a = try await exchange("POST", "/api/logout", "{}")
        guard (200..<300).contains(a.status) else { throw serverError(a) }
    }

    #if DEBUG
    public func giftLamp() async throws -> GiftResponse { try await value(exchange("POST", "/api/lamp/gift", "{}")) }
    #endif

    // MARK: Matching

    private struct Answer {
        let status: Int
        /// The answer's body with its placeholders turned into values, or nil.
        let text: String?
    }

    /// The canonical JSON of a request, as the web would have sent it.
    private func body<E: Encodable>(_ e: E) -> String {
        guard let data = try? JSONEncoder().encode(e), let text = String(data: data, encoding: .utf8),
              let v = try? JSONValue.parse(text) else { return "<unencodable \(E.self)>" }
        return v.canonical
    }

    /// Matches the request with the tape, writes its `api` line, and returns the answer; throws as a lost network when
    /// the tape cannot answer it.
    private func exchange(_ method: String, _ path: String, _ sent: String?) async throws -> Answer {
        let (answer, entry, delay) = try lock.withLock { () throws -> (Answer, RequestLog.Entry, Double?) in
            asked += 1
            let wire = sent.map(placeholders)
            let event = method == "POST" && path == "/api/event"
            let found: Int?
            if event {
                found = tape.calls.indices.first { !used[$0] && tape.calls[$0].isEvent && tape.calls[$0].body == wire }
            } else {
                found = tape.calls.indices.first { !used[$0] && !tape.calls[$0].isEvent }
            }
            let shown = "\(method) \(path)" + (wire.map { " " + $0 } ?? "")
            guard let i = found else {
                problems.append("request \(asked), \(shown): the tape holds " + (event ? "no such event" : "no more requests"))
                throw APIFailure.offline(.cannotConnectToHost)
            }
            let call = tape.calls[i]
            guard event || (call.method == method && call.path == path && call.body == wire) else {
                problems.append("request \(asked), \(shown): the tape's next request is \(call.describe)")
                throw APIFailure.offline(.cannotConnectToHost)
            }
            used[i] = true
            if call.offline == true { throw APIFailure.offline(.notConnectedToInternet) }
            let text = call.response.map { values(in: $0).canonical }
            let entry = RequestLog.Entry(method: method, path: path, headerNames: method == "GET" ? [] : ["content-type"],
                                         body: sent, status: call.status)
            return (Answer(status: call.status, text: text), entry, call.delayMs)
        }
        if let delay, let clock { try await Self.hold(clock, delay) }
        log.append(entry)
        return answer
    }

    /// Waits `ms` (real ms, as the fault gave them) on the stage clock, as FakeServer's delays do.
    @MainActor private static func hold(_ clock: any StageClock, _ ms: Double) async throws {
        try await clock.sleep(until: clock.now + clock.pace.stage(raw: ms))
    }

    /// A 2xx answer decoded, or the server's error.
    private func value<T: Decodable>(_ a: Answer) throws -> T {
        guard (200..<300).contains(a.status) else { throw serverError(a) }
        return try decode(T.self, a)
    }

    private func decode<T: Decodable>(_ type: T.Type, _ a: Answer) throws -> T {
        guard let text = a.text else { throw APIFailure.decoding("tape: \(T.self): the answer has no body") }
        do {
            return try JSONDecoder().decode(T.self, from: Data(text.utf8))
        } catch {
            throw APIFailure.decoding("tape: \(T.self): \(error)")
        }
    }

    private func serverError(_ a: Answer) -> APIFailure {
        let body = a.text.flatMap { try? JSONDecoder().decode(ErrorBody.self, from: Data($0.utf8)) }
        return .server(ServerError(status: a.status, body: body))
    }

    // MARK: Placeholders (tape.mjs tapeNormaliser, both ways)

    private static let uuidPattern = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
    private static let acctRE = try! NSRegularExpression(pattern: "(\"appAccountToken\":\")\(uuidPattern)\"")
    private static let jwsRE = try! NSRegularExpression(pattern: "eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+")
    private static let uuidRE = try! NSRegularExpression(pattern: uuidPattern)
    private static let placeholderRE = try! NSRegularExpression(pattern: "<(id|jws):([0-9]+)>|<acct>")

    /// A request's canonical body as the tape writes it. Called under the lock.
    private func placeholders(_ s: String) -> String {
        var out = Self.replace(Self.acctRE, in: s) { m in m[1] + "<acct>\"" }
        out = Self.replace(Self.jwsRE, in: out) { m in
            if jws[m[0]] == nil { jws[m[0]] = jws.count + 1 }
            return "<jws:\(jws[m[0]]!)>"
        }
        return Self.replace(Self.uuidRE, in: out) { m in
            let k = m[0].lowercased()
            if let n = ids[k] { return "<id:\(n)>" }
            ids[k] = nextID
            nextID += 1
            return "<id:\(nextID - 1)>"
        }
    }

    /// The tape's answer with values for its placeholders; every `<id:n>` it names is known from then on. Called under the
    /// lock.
    private func values(in v: JSONValue) -> JSONValue {
        v.mapStrings { s in
            Self.replace(Self.placeholderRE, in: s) { m in
                switch m[1] {
                case "id":
                    let n = Int(m[2]) ?? 0
                    let u = Self.uuid(n)
                    ids[u] = n
                    nextID = max(nextID, n + 1)
                    return u
                case "jws":
                    let n = Int(m[2]) ?? 0
                    let t = Self.signed(n)
                    jws[t] = n
                    return t
                default:
                    return Self.account
                }
            }
        }
    }

    /// Replaces every match of `re` in `s` by `f(groups)`, groups[0] being the whole match ("" for a group that did not
    /// take part).
    private static func replace(_ re: NSRegularExpression, in s: String, _ f: ([String]) -> String) -> String {
        let ns = s as NSString
        var out = ""
        var last = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let groups = (0..<m.numberOfRanges).map { i -> String in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
            out += f(groups)
            last = m.range.location + m.range.length
        }
        return out + ns.substring(from: last)
    }
}
