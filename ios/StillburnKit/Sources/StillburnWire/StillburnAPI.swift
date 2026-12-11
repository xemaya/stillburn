// The client side of the contract (architecture.md 3.6): the protocol every API speaks, its failures, the
// session policy, and the token store. Foundation only, nonisolated. The HTTP client is C's
// (HTTPStillburnAPI.swift); every request is made under <API_BASE_URL>, which never comes from a source literal.

import Foundation
import StillburnRules

public enum APIFailure: Error, Sendable, Equatable {
    case server(ServerError)              // the contract's cases: auth ... purchasesOff, unexpected
    case offline(URLError.Code)           // any transport error
    case decoding(String)
}

/// `.invite` today; `.open` after server changes S2 + S3.
public enum SessionPolicy: Sendable, Equatable { case invite, open }

public struct ClientInfo: Sendable, Equatable {
    /// "ios/<build>", sent as X-Stillburn-Client only when sendsClientHeader (S14).
    public var build: String
    public var sendsClientHeader: Bool
    /// S3: 32 random bytes, base64url, as Bearer on POST /api/session.
    public var proposesToken: Bool
    public init(build: String, sendsClientHeader: Bool = false, proposesToken: Bool = false) {
        self.build = build
        self.sendsClientHeader = sendsClientHeader
        self.proposesToken = proposesToken
    }
}

public protocol TokenStore: AnyObject, Sendable {
    func load() -> String?
    func save(_ token: String) throws
    func clear()
}

/// Every requirement is `nonisolated(nonsending)` (a departure from 3.6's literal declaration, S0 review H1): a call runs
/// on the caller's actor up to its first suspension, so two calls made in order on the main actor reach a test double
/// (NullAPI, TapeAPI) in that order, and their `event` and `api` lines keep call order. Without it, StillburnWire (no
/// NonisolatedNonsendingByDefault) made each call hop to the global executor, and `eventsAreLoggedWithSortedProps`
/// failed about one run in seven. Conformers in StillburnTestSupport (NullAPI, TapeAPI, FakeServer) are nonsending by
/// default there; a conformer in a module without that feature (HTTPStillburnAPI here) marks its methods
/// `nonisolated(nonsending)` too if the order of its calls matters.
public protocol StillburnAPI: AnyObject, Sendable {
    nonisolated(nonsending) func health() async throws -> HealthResponse
    /// Stores the token; invite nil once `.open`.
    nonisolated(nonsending) func join(invite: String?) async throws -> SessionResponse
    /// Nil only on a 401: the server says there is no account (api.js 3915f62). Any other HTTP error throws
    /// APIFailure.server, and offline throws APIFailure.offline.
    nonisolated(nonsending) func me() async throws -> MeResponse?
    nonisolated(nonsending) func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse
    nonisolated(nonsending) func setProfile(_ r: ProfileRequest) async throws
    nonisolated(nonsending) func restate(_ r: RestateRequest) async throws -> RestateResult
    nonisolated(nonsending) func reading(_ r: ReadingRequest) async throws -> ReadingResult
    nonisolated(nonsending) func lightLamp(_ r: LampRequest) async throws -> LampLitResponse
    nonisolated(nonsending) func tend(_ r: TendRequest) async throws -> TendResult
    nonisolated(nonsending) func close(_ r: CloseRequest) async throws -> CloseResponse
    nonisolated(nonsending) func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse
    /// Never throws; errors swallowed as the web.
    nonisolated(nonsending) func record(_ e: FunnelEvent) async
    /// 401 counts as done.
    nonisolated(nonsending) func deleteAccount() async throws
    /// Tests only.
    nonisolated(nonsending) func logout() async throws
    #if DEBUG
    nonisolated(nonsending) func giftLamp() async throws -> GiftResponse
    #endif
}

/// The token in memory (tests, walks, previews). S0.
public final class MemoryTokenStore: TokenStore, @unchecked Sendable {
    private let lock = NSLock()
    private var token: String?
    public init(_ token: String? = nil) { self.token = token }
    public func load() -> String? { lock.withLock { token } }
    public func save(_ token: String) throws { lock.withLock { self.token = token } }
    public func clear() { lock.withLock { token = nil } }
}
