// Replays a walk's tape (B; architecture.md 3.13): an unmatched request is a failure. Nonisolated with a lock round
// its state, as probe-contracts TapeAPI2. S0 stub: the declaration only.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public final class TapeAPI: StillburnAPI, @unchecked Sendable {
    public init(tape: Tape, log: RequestLog) {}

    public func health() async throws -> HealthResponse { fatalError("stream B") }
    public func join(invite: String?) async throws -> SessionResponse { fatalError("stream B") }
    public func me() async throws -> MeResponse? { fatalError("stream B") }
    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse { fatalError("stream B") }
    public func setProfile(_ r: ProfileRequest) async throws { fatalError("stream B") }
    public func restate(_ r: RestateRequest) async throws -> RestateResult { fatalError("stream B") }
    public func reading(_ r: ReadingRequest) async throws -> ReadingResult { fatalError("stream B") }
    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse { fatalError("stream B") }
    public func tend(_ r: TendRequest) async throws -> TendResult { fatalError("stream B") }
    public func close(_ r: CloseRequest) async throws -> CloseResponse { fatalError("stream B") }
    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse { fatalError("stream B") }
    public func record(_ e: FunnelEvent) async { fatalError("stream B") }
    public func deleteAccount() async throws { fatalError("stream B") }
    public func logout() async throws { fatalError("stream B") }
    #if DEBUG
    public func giftLamp() async throws -> GiftResponse { fatalError("stream B") }
    #endif
}
