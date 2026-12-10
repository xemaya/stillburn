// Services that do nothing, for walks before the fakes land, snapshots and Desk (architecture.md 2.2, 3.13):
// NullAPI (events recorded, everything else offline), NoPurchases, RecordingLinks, FixedStorefront.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

/// Every call fails as offline, except `record`, which keeps the event (and logs `POST /api/event` when given a log).
nonisolated public final class NullAPI: StillburnAPI, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [FunnelEvent] = []
    private let log: RequestLog?

    public init(log: RequestLog? = nil) { self.log = log }

    /// The events recorded so far, in order.
    public var events: [FunnelEvent] { lock.withLock { kept } }

    private func offline() -> APIFailure { .offline(.notConnectedToInternet) }

    public func health() async throws -> HealthResponse { throw offline() }
    public func join(invite: String?) async throws -> SessionResponse { throw offline() }
    public func me() async throws -> MeResponse? { throw offline() }
    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse { throw offline() }
    public func setProfile(_ r: ProfileRequest) async throws { throw offline() }
    public func restate(_ r: RestateRequest) async throws -> RestateResult { throw offline() }
    public func reading(_ r: ReadingRequest) async throws -> ReadingResult { throw offline() }
    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse { throw offline() }
    public func tend(_ r: TendRequest) async throws -> TendResult { throw offline() }
    public func close(_ r: CloseRequest) async throws -> CloseResponse { throw offline() }
    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse { throw offline() }

    public func record(_ e: FunnelEvent) async {
        lock.withLock { kept.append(e) }
        guard let log else { return }
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        let body = (try? enc.encode(e.request)).flatMap { String(data: $0, encoding: .utf8) }
        log.append(.init(method: "POST", path: "/api/event", headerNames: ["content-type"], body: body, status: 204))
    }

    public func deleteAccount() async throws { throw offline() }
    public func logout() async throws { throw offline() }
    #if DEBUG
    public func giftLamp() async throws -> GiftResponse { throw offline() }
    #endif
}

/// No App Store: packs without prices, buying off.
public final class NoPurchases: Purchases {
    public init() {}
    public var canMakePayments: Bool { false }
    public func offers() async throws -> [PackOffer] { throw APIFailure.offline(.notConnectedToInternet) }
    public func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome { .failed("no App Store") }
    public func unfinished() async -> [SignedPurchase] { [] }
    public func updates() -> AsyncStream<SignedPurchase> { AsyncStream { $0.finish() } }
    public func finish(_ transactionID: UInt64) async {}
}

/// Keeps every link opened, opens nothing.
public final class RecordingLinks: Links {
    public private(set) var opened: [LinkTarget] = []
    public init() {}
    public func open(_ t: LinkTarget) { opened.append(t) }
}

/// A storefront country fixed by the walk (`storefront`, e.g. "USA"), or none.
public final class FixedStorefront: StorefrontSource {
    let code: String?
    public init(_ code: String?) { self.code = code }
    public func country() async -> String? { code }
}
