// The server in process, for iOS walks (C; architecture.md 3.13): configured by the walk's `server` object.
// It reads the MainActor DayClock, so it is not marked nonisolated. S0 stub: the declaration only.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

public final class FakeServer: StillburnAPI, @unchecked Sendable {
    public init(_ c: FakeServerConfig, day: DayClock) {}

    public func health() async throws -> HealthResponse { fatalError("stream C") }
    public func join(invite: String?) async throws -> SessionResponse { fatalError("stream C") }
    public func me() async throws -> MeResponse? { fatalError("stream C") }
    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse { fatalError("stream C") }
    public func setProfile(_ r: ProfileRequest) async throws { fatalError("stream C") }
    public func restate(_ r: RestateRequest) async throws -> RestateResult { fatalError("stream C") }
    public func reading(_ r: ReadingRequest) async throws -> ReadingResult { fatalError("stream C") }
    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse { fatalError("stream C") }
    public func tend(_ r: TendRequest) async throws -> TendResult { fatalError("stream C") }
    public func close(_ r: CloseRequest) async throws -> CloseResponse { fatalError("stream C") }
    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse { fatalError("stream C") }
    public func record(_ e: FunnelEvent) async { fatalError("stream C") }
    public func deleteAccount() async throws { fatalError("stream C") }
    public func logout() async throws { fatalError("stream C") }
    #if DEBUG
    public func giftLamp() async throws -> GiftResponse { fatalError("stream C") }
    #endif
}
