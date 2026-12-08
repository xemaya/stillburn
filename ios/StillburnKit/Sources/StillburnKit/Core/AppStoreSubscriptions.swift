import Foundation
import StoreKit

/// The App Store itself, through StoreKit 2. Prices, trials and what this
/// Apple Account holds all come from Apple; nothing passes through us.
///
/// In a debug run from Xcode the products come from Stillburn.storekit, so the
/// whole flow can be tried on a simulator without an App Store Connect account.
public struct AppStoreSubscriptions: SubscriptionStore {
    public static let productIDs: Set<String> = [Plan.yearlyID, Plan.weeklyID]

    public init() {}

    public func plans() async throws -> [Plan] {
        var plans: [Plan] = []
        for product in try await Product.products(for: Self.productIDs) {
            guard let subscription = product.subscription else { continue }
            let yearly = subscription.subscriptionPeriod.unit == .year
            var trial: Int?
            if let intro = subscription.introductoryOffer, intro.paymentMode == .freeTrial,
               await subscription.isEligibleForIntroOffer {
                trial = Self.days(in: intro.period)
            }
            let perWeek = yearly ? (product.price / 52).formatted(product.priceFormatStyle) : nil
            plans.append(Plan(id: product.id, term: yearly ? .year : .week, price: product.displayPrice,
                              trialDays: trial, perWeek: perWeek))
        }
        return plans
    }

    public func purchase(_ plan: Plan) async throws -> PurchaseResult {
        guard let product = try await Product.products(for: [plan.id]).first else { throw StoreKitError.unknown }
        let result: Product.PurchaseResult
        do {
            result = try await product.purchase()
        } catch StoreKitError.userCancelled {
            return .cancelled
        }
        switch result {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw StoreKitError.unknown }
            await transaction.finish()
            return .subscribed
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    public func isSubscribed() async -> Bool {
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement, Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    public func restore() async throws -> Bool {
        try await StoreKit.AppStore.sync()
        return await isSubscribed()
    }

    public func changes() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let listener = Task.detached {
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    continuation.yield()
                }
            }
            continuation.onTermination = { _ in listener.cancel() }
        }
    }

    private static func days(in period: Product.SubscriptionPeriod) -> Int {
        switch period.unit {
        case .day: period.value
        case .week: period.value * 7
        case .month: period.value * 30
        case .year: period.value * 365
        @unknown default: period.value
        }
    }
}
