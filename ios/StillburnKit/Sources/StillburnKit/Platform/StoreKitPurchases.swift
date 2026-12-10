// The App Store, live (C; architecture.md 3.10, 3.11): StoreKit 2 products, purchases made with the account's
// appAccountToken, unfinished transactions and Transaction.updates. S0 stub (S0 review C9, D4): the init App/Live.swift
// calls; every member traps until C writes it.

#if canImport(StoreKit)
import Foundation
import StoreKit
import StillburnRules
import StillburnFlow

public final class StoreKitPurchases: Purchases {
    public init() {}
    public var canMakePayments: Bool { fatalError("stream C") }
    public func offers() async throws -> [PackOffer] { fatalError("stream C") }
    public func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome { fatalError("stream C") }
    public func unfinished() async -> [SignedPurchase] { fatalError("stream C") }
    public func updates() -> AsyncStream<SignedPurchase> { fatalError("stream C") }
    public func finish(_ transactionID: UInt64) async { fatalError("stream C") }
}
#endif
