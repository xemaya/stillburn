// The App Store, scripted by the walk (C; architecture.md 3.13). S0 stub: the declaration only.

import Foundation
import StillburnRules
import StillburnFlow

public final class FakePurchases: Purchases {
    public init(script: [WalkAnswer.Buy], offers: String?, canPay: Bool) {}

    public var canMakePayments: Bool { fatalError("stream C") }
    public func offers() async throws -> [PackOffer] { fatalError("stream C") }
    public func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome { fatalError("stream C") }
    public func unfinished() async -> [SignedPurchase] { fatalError("stream C") }
    public func updates() -> AsyncStream<SignedPurchase> { fatalError("stream C") }
    public func finish(_ transactionID: UInt64) async { fatalError("stream C") }
    /// A walk's `{"approve": {}}` step: the Ask-to-Buy purchase left pending is approved, and yielded on `updates()`
    /// (S0 review C2).
    public func approvePending() { fatalError("stream C") }
}
