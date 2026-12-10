// What the scripts may call besides the stage (architecture.md 3.10): the API, the stores, the day clock, purchases,
// haptics, links and the storefront. Live, App/Live.swift (D) builds them; headless, the walk runner does.

import Foundation
import StillburnRules
import StillburnWire

public protocol Haptics: AnyObject { func play(_ k: HapticKind) }
nonisolated public enum HapticKind: Sendable { case stamp, flare, tick, lit }

public final class SilentHaptics: Haptics {
    public init() {}
    public func play(_ k: HapticKind) {}
}

/// Safari or tel:, never an in-app browser (E11).
public protocol Links: AnyObject { func open(_ t: LinkTarget) }

/// Not named `Storefront`: StoreKit exports that type and the name is ambiguous in any file importing both (R2).
public protocol StorefrontSource: AnyObject { func country() async -> String? }

nonisolated public struct SignedPurchase: Equatable, Sendable {
    public let jws: String
    public let transactionID: UInt64
    public let product: ProductID
    public init(jws: String, transactionID: UInt64, product: ProductID) {
        self.jws = jws
        self.transactionID = transactionID
        self.product = product
    }
}

nonisolated public enum BuyOutcome: Equatable, Sendable { case purchased(SignedPurchase), pending, cancelled, failed(String) }

public protocol Purchases: AnyObject {
    /// AppStore.canMakePayments; false: packs, no buy (walk P07).
    var canMakePayments: Bool { get }
    /// displayPrice from StoreKit, never hard-coded. Throws, or returns fewer than two offers, when the App Store
    /// can't be reached: the packs show without a price, buying is off, "Not now" still works (walk P06).
    func offers() async throws -> [PackOffer]
    /// appAccountToken = me.appAccountToken
    func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome
    func unfinished() async -> [SignedPurchase]
    func updates() -> AsyncStream<SignedPurchase>
    func finish(_ transactionID: UInt64) async
}

public struct Services {
    public var api: StillburnAPI
    public var tokens: TokenStore
    public var phone: PhoneStore
    public var outbox: Outbox
    public var day: DayClock
    public var purchases: Purchases
    public var haptics: Haptics
    public var links: Links
    public var storefront: StorefrontSource
    /// Locale.preferredLanguages
    public var languages: [String]
    public var session: SessionPolicy
    /// Who verifies a fresh purchase with the server and finishes it (S0 review C2): the paywall script (B) calls it
    /// after `purchases.buy` answers `.purchased`. FlowHost (C) fills it with its PurchaseCoordinator's verify; the
    /// default keeps the transaction unfinished, so nothing is counted or lost before C lands.
    public var verify: (SignedPurchase) async -> VerifyOutcome
    public init(api: StillburnAPI, tokens: TokenStore, phone: PhoneStore, outbox: Outbox, day: DayClock, purchases: Purchases,
                haptics: Haptics, links: Links, storefront: StorefrontSource, languages: [String], session: SessionPolicy,
                verify: @escaping (SignedPurchase) async -> VerifyOutcome = { _ in .keep("no verifier") }) {
        self.api = api
        self.tokens = tokens
        self.phone = phone
        self.outbox = outbox
        self.day = day
        self.purchases = purchases
        self.haptics = haptics
        self.links = links
        self.storefront = storefront
        self.languages = languages
        self.session = session
        self.verify = verify
    }
}

nonisolated public struct FlowFlags: Sendable, Equatable {
    public var reset: Bool
    public var invite: String?
    public var fast: Bool
    public init(reset: Bool = false, invite: String? = nil, fast: Bool = false) {
        self.reset = reset
        self.invite = invite
        self.fast = fast
    }
}
