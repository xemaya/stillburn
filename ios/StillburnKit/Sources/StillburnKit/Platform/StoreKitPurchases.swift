// The App Store, live (C; architecture.md 3.10, 3.11): StoreKit 2. The two packs come from the App Store
// (Stillburn.storekit when run from Xcode): a pack's title and line are the product's displayName and description,
// worded there as copy.js VOW.packs words them, and its price is displayPrice; nothing is hard-coded. A purchase is
// made with the account's appAccountToken. Every transaction for a pack, verified on the phone or not, goes to the
// server with its JWS: the server checks the signature itself, and PurchaseCoordinator's FinishRule decides from its
// answer whether to finish it.

#if canImport(StoreKit)
import Foundation
import StoreKit
import StillburnRules
import StillburnFlow

public final class StoreKitPurchases: Purchases {
    /// The products last fetched, for buy().
    private var products: [ProductID: Product] = [:]

    public init() {}

    /// False under parental controls: the packs show, buying is off (walk P07).
    public var canMakePayments: Bool { AppStore.canMakePayments }

    /// Throws, or returns fewer than two offers, when the App Store can't be reached (walk P06).
    public func offers() async throws -> [PackOffer] {
        let found = try await Product.products(for: ProductID.allCases.map(\.rawValue))
        var offers: [PackOffer] = []
        for id in ProductID.allCases {
            guard let p = found.first(where: { $0.id == id.rawValue }) else { continue }
            products[id] = p
            offers.append(PackOffer(product: id, title: p.displayName, line: p.description, displayPrice: p.displayPrice))
        }
        return offers
    }

    public func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome {
        let product: Product
        if let known = products[id] {
            product = known
        } else {
            guard let fetched = try await Product.products(for: [id.rawValue]).first else { return .failed("no product") }
            products[id] = fetched
            product = fetched
        }
        switch try await product.purchase(options: [.appAccountToken(account)]) {
        case .success(let result):
            guard let p = Self.signed(result) else { return .failed("not a pack") }
            return .purchased(p)
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .failed("unknown purchase result")
        }
    }

    /// Transactions the App Store still holds unfinished: sent again at each launch and on each return to the app.
    public func unfinished() async -> [SignedPurchase] {
        var out: [SignedPurchase] = []
        for await result in Transaction.unfinished {
            if let p = Self.signed(result) { out.append(p) }
        }
        return out
    }

    /// Transaction.updates: Ask to Buy approvals, purchases made on another device, renewals of trust. PurchaseCoordinator
    /// listens once for the app's life.
    public func updates() -> AsyncStream<SignedPurchase> {
        AsyncStream { continuation in
            let listener = Task {
                for await result in Transaction.updates {
                    if let p = Self.signed(result) { continuation.yield(p) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in listener.cancel() }
        }
    }

    public func finish(_ transactionID: UInt64) async {
        for await result in Transaction.unfinished where result.unsafePayloadValue.id == transactionID {
            await result.unsafePayloadValue.finish()
        }
    }

    /// A transaction for one of the packs, as the server reads it; nil for any other product.
    static func signed(_ result: VerificationResult<Transaction>) -> SignedPurchase? {
        let t = result.unsafePayloadValue
        guard let product = ProductID(rawValue: t.productID) else { return nil }
        return SignedPurchase(jws: result.jwsRepresentation, transactionID: t.id, product: product)
    }
}
#endif
