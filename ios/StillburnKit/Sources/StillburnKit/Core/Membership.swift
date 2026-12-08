import Foundation
import Observation

/// One way to subscribe, as the store prices it for this shopper today.
public struct Plan: Identifiable, Equatable, Sendable {
    public enum Term: Sendable { case week, year }

    public static let yearlyID = "app.stillburn.ios.yearly"
    public static let weeklyID = "app.stillburn.ios.weekly"

    public let id: String
    public let term: Term
    /// The price in the shopper's own currency, written as the store writes it: "$49.99".
    public let price: String
    /// Days free before the first charge, when this Apple Account may still have them.
    public let trialDays: Int?
    /// For a yearly plan, what it comes to each week, written the same way.
    public let perWeek: String?

    public init(id: String, term: Term, price: String, trialDays: Int? = nil, perWeek: String? = nil) {
        self.id = id
        self.term = term
        self.price = price
        self.trialDays = trialDays
        self.perWeek = perWeek
    }

    var name: String { term == .year ? "Yearly" : "Weekly" }
    var period: String { term == .year ? "a year" : "a week" }

    /// What the button says.
    var action: String { trialDays.map { "Begin \($0)-day trial" } ?? "Subscribe" }

    /// What will be charged, and when, said once under the button.
    var terms: String {
        if let days = trialDays { return "\(days) days free, then \(price) \(period). Renews until you cancel." }
        return "\(price) \(period), starting today. Renews until you cancel."
    }
}

public enum PurchaseResult: Sendable, Equatable {
    case subscribed
    /// They closed the App Store's sheet.
    case cancelled
    /// Waiting on someone else, such as a parent asked to approve it.
    case pending
}

/// What the book needs from a store: the App Store in the app, a stand-in in
/// tests and in the snapshot tool.
public protocol SubscriptionStore: Sendable {
    func plans() async throws -> [Plan]
    func purchase(_ plan: Plan) async throws -> PurchaseResult
    /// True while this Apple Account holds a subscription that has not run out.
    func isSubscribed() async -> Bool
    /// Ask the store for this Apple Account's purchases again; true if one is current.
    func restore() async throws -> Bool
    /// Yields whenever a purchase changes away from the paywall: a renewal, a
    /// refund, an approval that was waited for.
    func changes() -> AsyncStream<Void>
}

/// Whether the book's pages are open to this keeper, and the plans that would
/// open them. The reveal and the mirror are free; everything after is not.
@MainActor @Observable
public final class Membership {
    public enum Access: Sendable { case unknown, open, closed }

    public private(set) var access: Access = .unknown
    /// The plans to offer, yearly first. Empty until loaded.
    public private(set) var plans: [Plan] = []
    /// The store could not be reached for the plans.
    public private(set) var plansFailed = false

    @ObservationIgnored private let store: SubscriptionStore

    public init(store: SubscriptionStore) {
        self.store = store
    }

    /// Look now, then again whenever the store says something changed. Runs
    /// for as long as the calling task does.
    public func watch() async {
        await check()
        for await _ in store.changes() { await check() }
    }

    /// Look again: a subscription may have run out or renewed while the book was away.
    public func check() async {
        access = await store.isSubscribed() ? .open : .closed
    }

    public func loadPlans() async {
        do {
            let loaded = try await store.plans()
            plans = loaded.sorted { $0.term == .year && $1.term != .year }
            plansFailed = loaded.isEmpty
        } catch {
            plansFailed = true
        }
    }

    public func buy(_ plan: Plan) async throws -> PurchaseResult {
        let result = try await store.purchase(plan)
        if result == .subscribed { access = .open }
        return result
    }

    /// True if a current subscription was found and the book is open again.
    public func restore() async throws -> Bool {
        let found = try await store.restore()
        access = found ? .open : .closed
        return found
    }

    /// A membership with its plans already in hand, for snapshots and previews,
    /// which draw a single frame and run no tasks.
    public static func sample(subscribed: Bool = false, trial: Bool = true, unreachable: Bool = false) -> Membership {
        let store = SampleSubscriptions(subscribed: subscribed, trial: trial)
        store.unreachable = unreachable
        let membership = Membership(store: store)
        membership.access = subscribed ? .open : .closed
        membership.plansFailed = unreachable
        if !unreachable {
            membership.plans = [Plan(id: Plan.yearlyID, term: .year, price: "$49.99", trialDays: trial ? 3 : nil, perWeek: "$0.96"),
                                Plan(id: Plan.weeklyID, term: .week, price: "$6.99")]
        }
        return membership
    }
}

/// A store that never leaves the device: two plans at the launch prices, and
/// whatever answer it is told to give. For snapshots, previews and tests.
public final class SampleSubscriptions: SubscriptionStore, @unchecked Sendable {
    public var subscribed: Bool
    public var trial: Bool
    public var outcome: PurchaseResult = .subscribed
    public var unreachable = false

    public init(subscribed: Bool = false, trial: Bool = true) {
        self.subscribed = subscribed
        self.trial = trial
    }

    public func plans() async throws -> [Plan] {
        if unreachable { throw URLError(.notConnectedToInternet) }
        return [Plan(id: Plan.weeklyID, term: .week, price: "$6.99"),
                Plan(id: Plan.yearlyID, term: .year, price: "$49.99", trialDays: trial ? 3 : nil, perWeek: "$0.96")]
    }

    public func purchase(_ plan: Plan) async throws -> PurchaseResult {
        if unreachable { throw URLError(.notConnectedToInternet) }
        if outcome == .subscribed { subscribed = true }
        return outcome
    }

    public func isSubscribed() async -> Bool { subscribed }

    public func restore() async throws -> Bool {
        if unreachable { throw URLError(.notConnectedToInternet) }
        return subscribed
    }

    public func changes() -> AsyncStream<Void> { AsyncStream { _ in } }
}
