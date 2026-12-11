// The HTTP client (C; architecture.md 3.6, 5.1), and what FakeServer shares with it: the calls of the contract
// (method, path, timeout), the canonical request body, the header names a request carries, and how an answer becomes
// its value or its failure. Ephemeral URLSession: no cookie store, no URL cache. Content-Type on every POST, Bearer
// when a token is stored, never an Origin header. Timeouts 20 s (restate, reading) and 15 s otherwise. No retries:
// the scripts and the outbox decide. Every request is made under the base URL it is given (<API_BASE_URL> in the app).

import Foundation
import StillburnRules

/// One call of the contract (map-server-contract.md). HTTPStillburnAPI and FakeServer both go through this table, so
/// they send the same method and path and give up after the same time.
public struct APICall: Sendable, Equatable, CustomStringConvertible {
    public let name: String
    public let method: String
    public let path: String
    /// Seconds before the client gives up: 20 for the two model calls (above the server's 15 s model timeout), else
    /// 15. The contract allows 30; no call needs more than 20 (the server answers a model call by 15 s or falls back).
    public let timeout: TimeInterval
    /// Other names a walk fault may give this call (the StillburnAPI method name).
    public let aliases: [String]

    init(_ name: String, _ method: String, _ path: String, timeout: TimeInterval = 15, aliases: [String] = []) {
        self.name = name
        self.method = method
        self.path = path
        self.timeout = timeout
        self.aliases = aliases
    }

    public var isPost: Bool { method == "POST" }
    public var description: String { method + " " + path }

    public static let health = APICall("health", "GET", "/api/health")
    public static let join = APICall("join", "POST", "/api/session", aliases: ["session"])
    public static let me = APICall("me", "GET", "/api/me")
    public static let consent = APICall("consent", "POST", "/api/consent", aliases: ["answerNotice", "notice"])
    public static let profile = APICall("profile", "POST", "/api/profile", aliases: ["setProfile"])
    public static let restate = APICall("restate", "POST", "/api/restate", timeout: 20)
    public static let reading = APICall("reading", "POST", "/api/reading", timeout: 20)
    public static let lamp = APICall("lamp", "POST", "/api/lamp", aliases: ["lightLamp"])
    public static let tend = APICall("tend", "POST", "/api/lamp/tend")
    public static let close = APICall("close", "POST", "/api/lamp/close")
    public static let verify = APICall("verify", "POST", "/api/iap/verify", aliases: ["verifyPurchase", "iap"])
    public static let event = APICall("event", "POST", "/api/event", aliases: ["record"])
    public static let delete = APICall("delete", "POST", "/api/account/delete", aliases: ["deleteAccount"])
    public static let logout = APICall("logout", "POST", "/api/logout")
    public static let gift = APICall("gift", "POST", "/api/lamp/gift", aliases: ["giftLamp"])

    public static let all: [APICall] = [health, join, me, consent, profile, restate, reading, lamp, tend, close, verify,
                                        event, delete, logout, gift]

    /// A walk fault's `call` names this call: its name, an alias, its path, "METHOD path", or "*" for any call.
    public func answers(to call: String) -> Bool {
        call == "*" || call == name || aliases.contains(call) || call == path || call == description
    }
}

/// The wire format both clients share.
public enum WireCodec {
    /// Sorted keys and unescaped slashes (JSON.stringify's): the bytes sent, and the body the request log keeps.
    public static func encode<T: Encodable>(_ value: T) -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? e.encode(value)) ?? Data("{}".utf8)
    }

    /// The canonical body as text, for the request log.
    public static func text(_ data: Data?) -> String? {
        data.flatMap { String(data: $0, encoding: .utf8) }
    }

    /// The header names a request carries, lowercased and sorted: what the request log keeps (never their values).
    public static func headerNames(post: Bool, token: Bool, client: Bool) -> [String] {
        var names: [String] = []
        if token { names.append("authorization") }
        if post { names.append("content-type") }
        if client { names.append("x-stillburn-client") }
        return names
    }

    /// A non-2xx answer as the contract's failure: `{error, reason?}` read into ServerError.
    public static func failure(status: Int, data: Data) -> APIFailure {
        .server(ServerError(status: status, body: try? JSONDecoder().decode(ErrorBody.self, from: data)))
    }

    /// The value of a 2xx answer, or the failure of any other.
    public static func decode<T: Decodable>(_ type: T.Type, status: Int, data: Data) throws -> T {
        guard (200..<300).contains(status) else { throw failure(status: status, data: data) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch let e as DecodingError {
            throw APIFailure.decoding(String(describing: T.self) + ": " + describe(e))
        } catch {
            throw APIFailure.decoding(String(describing: T.self))
        }
    }

    /// Where decoding failed, never the values (they may be her words).
    static func describe(_ e: DecodingError) -> String {
        let path: [CodingKey]
        switch e {
        case .typeMismatch(_, let c), .valueNotFound(_, let c), .dataCorrupted(let c): path = c.codingPath
        case .keyNotFound(let k, let c): path = c.codingPath + [k]
        @unknown default: path = []
        }
        return path.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
    }
}

/// The token proposed with S3: 32 random bytes, base64url.
enum ProposedToken {
    static func make() -> String {
        var g = SystemRandomNumberGenerator()
        let bytes = (0..<32).map { _ in UInt8.random(in: 0...255, using: &g) }
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

public final class HTTPStillburnAPI: StillburnAPI, @unchecked Sendable {
    private let base: URL
    private let tokens: TokenStore
    private let client: ClientInfo
    private let log: RequestLog?
    private let session: URLSession

    public convenience init(base: URL, tokens: TokenStore, client: ClientInfo, log: RequestLog? = nil) {
        self.init(base: base, tokens: tokens, client: client, log: log, protocols: [])
    }

    /// `protocols`: URLProtocol classes that answer before the network (the wire tests' stub).
    init(base: URL, tokens: TokenStore, client: ClientInfo, log: RequestLog?, protocols: [AnyClass]) {
        self.base = base
        self.tokens = tokens
        self.client = client
        self.log = log
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpCookieAcceptPolicy = .never
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.waitsForConnectivity = false
        c.timeoutIntervalForRequest = APICall.restate.timeout
        if !protocols.isEmpty { c.protocolClasses = protocols + (c.protocolClasses ?? []) }
        session = URLSession(configuration: c)
    }

    /// The request a call makes: its URL under the base, method, timeout and headers, and the body on a POST (an empty
    /// object when the call has none). No Origin header, ever.
    public func request(_ call: APICall, body: Data?) -> URLRequest {
        var r = URLRequest(url: base.appendingPathComponent(String(call.path.dropFirst())))
        r.httpMethod = call.method
        r.timeoutInterval = call.timeout
        r.httpShouldHandleCookies = false
        if let token = tokens.load() { r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if call.isPost {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = body ?? Data("{}".utf8)
        }
        if client.sendsClientHeader { r.setValue(client.build, forHTTPHeaderField: "X-Stillburn-Client") }
        return r
    }

    /// Sends one call and returns the status and body. Transport errors are `.offline`; a cancelled task throws
    /// CancellationError. Each answer is written to the request log (never a header value).
    private func exchange(_ call: APICall, body: Data?) async throws -> (HTTPURLResponse, Data) {
        let r = request(call, body: body)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: r)
        } catch let e as URLError {
            if Task.isCancelled || e.code == .cancelled { throw CancellationError() }
            throw APIFailure.offline(e.code)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw APIFailure.offline(.unknown)
        }
        guard let http = response as? HTTPURLResponse else { throw APIFailure.offline(.badServerResponse) }
        let names = (r.allHTTPHeaderFields ?? [:]).keys.map { $0.lowercased() }.sorted()
        log?.append(.init(method: call.method, path: call.path, headerNames: names,
                          body: call.isPost ? WireCodec.text(r.httpBody) : nil, status: http.statusCode))
        return (http, data)
    }

    private func send<T: Decodable>(_ call: APICall, _ body: Data?, as: T.Type) async throws -> T {
        let (http, data) = try await exchange(call, body: body)
        return try WireCodec.decode(T.self, status: http.statusCode, data: data)
    }

    private func sendOK(_ call: APICall, _ body: Data?) async throws {
        _ = try await send(call, body, as: OKResponse.self)
    }

    public nonisolated(nonsending) func health() async throws -> HealthResponse {
        try await send(.health, nil, as: HealthResponse.self)
    }

    public nonisolated(nonsending) func join(invite: String?) async throws -> SessionResponse {
        if client.proposesToken, tokens.load() == nil { try tokens.save(ProposedToken.make()) }
        let body = invite.map { WireCodec.encode(SessionRequest(invite: $0)) } ?? Data("{}".utf8)
        let (http, data) = try await exchange(.join, body: body)
        let r = try WireCodec.decode(SessionResponse.self, status: http.statusCode, data: data)
        if http.statusCode == 201, let token = SessionToken.from(http) { try tokens.save(token) }
        return r
    }

    public nonisolated(nonsending) func me() async throws -> MeResponse? {
        let (http, data) = try await exchange(.me, body: nil)
        // api.js me() (3915f62): only a 401 says there is no account. Any other answer is a server that could not
        // answer for now, and throws (APIFailure.server), so the boot asks again instead of sending her to the door.
        if http.statusCode == 401 { return nil }
        return try WireCodec.decode(MeResponse.self, status: http.statusCode, data: data)
    }

    public nonisolated(nonsending) func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse {
        try await send(.consent, WireCodec.encode(r), as: ConsentResponse.self)
    }

    public nonisolated(nonsending) func setProfile(_ r: ProfileRequest) async throws {
        try await sendOK(.profile, WireCodec.encode(r))
    }

    public nonisolated(nonsending) func restate(_ r: RestateRequest) async throws -> RestateResult {
        try await send(.restate, WireCodec.encode(r), as: RestateResult.self)
    }

    public nonisolated(nonsending) func reading(_ r: ReadingRequest) async throws -> ReadingResult {
        try await send(.reading, WireCodec.encode(r), as: ReadingResult.self)
    }

    public nonisolated(nonsending) func lightLamp(_ r: LampRequest) async throws -> LampLitResponse {
        try await send(.lamp, WireCodec.encode(r), as: LampLitResponse.self)
    }

    public nonisolated(nonsending) func tend(_ r: TendRequest) async throws -> TendResult {
        try await send(.tend, WireCodec.encode(r), as: TendResult.self)
    }

    public nonisolated(nonsending) func close(_ r: CloseRequest) async throws -> CloseResponse {
        try await send(.close, WireCodec.encode(r), as: CloseResponse.self)
    }

    public nonisolated(nonsending) func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse {
        try await send(.verify, WireCodec.encode(VerifyRequest(signedTransaction: signedTransaction)), as: VerifyResponse.self)
    }

    public nonisolated(nonsending) func record(_ e: FunnelEvent) async {
        _ = try? await exchange(.event, body: WireCodec.encode(e.request))
    }

    public nonisolated(nonsending) func deleteAccount() async throws {
        let (http, data) = try await exchange(.delete, body: WireCodec.encode(DeleteRequest()))
        if http.statusCode == 401 { return }
        _ = try WireCodec.decode(OKResponse.self, status: http.statusCode, data: data)
    }

    public nonisolated(nonsending) func logout() async throws {
        try await sendOK(.logout, nil)
    }

    #if DEBUG
    public nonisolated(nonsending) func giftLamp() async throws -> GiftResponse {
        try await send(.gift, nil, as: GiftResponse.self)
    }
    #endif
}

extension MeResponse {
    /// The same answer with a newer wallet: a purchase counted since /api/me was read (FlowHost keeps the flow's
    /// cache current with it, as a fresh /api/me would).
    public func with(wallet: WalletDTO) -> MeResponse {
        MeResponse(user: user, lamps: lamps, model: model, ai: ai, consent: consent, wallet: wallet, appAccountToken: appAccountToken)
    }

    init(user: UserDTO, lamps: [LampDTO], model: Bool, ai: AINoticeState, consent: ConsentDTO?, wallet: WalletDTO,
         appAccountToken: String?) {
        self.user = user
        self.lamps = lamps
        self.model = model
        self.ai = ai
        self.consent = consent
        self.wallet = wallet
        self.appAccountToken = appAccountToken
    }
}
