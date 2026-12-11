// The App Store, scripted by the walk (C; architecture.md 3.13), and the stand-in signed transactions it sells.
// A `buy` answer is taken from the script in order; a purchase stays unfinished until the app finishes it, as with
// StoreKit; an Ask-to-Buy purchase waits until a walk's `approve` step yields it on `updates()`.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

/// The stand-in App Store's signed transactions: shaped like StoreKit 2's JWS (an ES256 header with a chain, the
/// payload's fields), signed with a checksum instead of a key. FakeServer reads them back and gives the reasons the
/// real server gives (`format`, `alg`, `root`, `signature`, `bundle`, `environment`, `product`, `quantity`).
nonisolated public enum FakeStore {
    public static let bundleID = "app.test.stillburn"
    public static let environment = "Sandbox"
    public static let chain = ["fake-leaf", "fake-intermediate", "fake-root"]

    /// The fields of one transaction; each may be bent to make a broken one on purpose (walk P04, FinishTests).
    public struct Transaction: Sendable, Equatable {
        public var id: UInt64
        public var product: String
        public var account: String?
        public var bundle: String = FakeStore.bundleID
        public var environment: String = FakeStore.environment
        public var quantity: Int = 1
        public var signedDate: Int64 = 1_765_000_000_000
        public init(id: UInt64, product: String, account: String?) {
            self.id = id
            self.product = product
            self.account = account
        }
    }

    /// Signs a transaction: base64url header, payload and checksum, as a JWS.
    public static func sign(_ t: Transaction, alg: String = "ES256", chain: [String] = FakeStore.chain,
                            badSignature: Bool = false) -> String {
        var payload: [String: Any] = [
            "transactionId": String(t.id), "originalTransactionId": String(t.id), "bundleId": t.bundle,
            "productId": t.product, "purchaseDate": t.signedDate - 1000, "originalPurchaseDate": t.signedDate - 1000,
            "quantity": t.quantity, "type": "Consumable", "inAppOwnershipType": "PURCHASED", "signedDate": t.signedDate,
            "environment": t.environment, "transactionReason": "PURCHASE", "storefront": "USA",
        ]
        if let a = t.account { payload["appAccountToken"] = a }
        let head = base64url(json(["alg": alg, "x5c": chain]))
        let body = base64url(json(payload))
        let sum = checksum(head + "." + body) &+ (badSignature ? 1 : 0)
        return head + "." + body + "." + base64url(Data(String(sum, radix: 16).utf8))
    }

    /// The payload of a signed transaction, or the reason the server would refuse it.
    public static func read(_ jws: String) -> Result<[String: Any], Refusal> {
        let parts = jws.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard jws.utf8.count <= 60_000, parts.count == 3, let header = object(parts[0]), let payload = object(parts[1]) else {
            return .failure(Refusal("format"))
        }
        guard header["alg"] as? String == "ES256" else { return .failure(Refusal("alg")) }
        guard let x5c = header["x5c"] as? [String], (2...3).contains(x5c.count) else { return .failure(Refusal("chain")) }
        guard x5c == Array(chain.prefix(x5c.count)) else { return .failure(Refusal("root")) }
        let sum = String(checksum(parts[0] + "." + parts[1]), radix: 16)
        guard let sig = decode64url(parts[2]), String(data: sig, encoding: .utf8) == sum else {
            return .failure(Refusal("signature"))
        }
        return .success(payload)
    }

    public struct Refusal: Error, Equatable { public let reason: String; init(_ r: String) { reason = r } }

    static func json(_ v: Any) -> Data {
        (try? JSONSerialization.data(withJSONObject: v, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data()
    }

    static func object(_ part: String) -> [String: Any]? {
        guard let d = decode64url(part), let v = try? JSONSerialization.jsonObject(with: d) else { return nil }
        return v as? [String: Any]
    }

    static func base64url(_ d: Data) -> String {
        d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func decode64url(_ s: String) -> Data? {
        var t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while t.count % 4 != 0 { t += "=" }
        return Data(base64Encoded: t)
    }

    /// FNV-1a over the signed part: a payload changed after signing no longer matches.
    static func checksum(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x100_0000_01b3
        }
        return h
    }
}

public final class FakePurchases: Purchases {
    private var script: [WalkAnswer.Buy]
    private let offersMode: String?
    private let canPay: Bool
    private var nextID: UInt64 = 2_000_000_100_000_000
    private var waiting: [SignedPurchase] = []
    private var open: [SignedPurchase] = []
    private var listeners: [AsyncStream<SignedPurchase>.Continuation] = []

    /// Every transaction the app has finished, in order.
    public private(set) var finished: [UInt64] = []
    /// Every product asked for, in order.
    public private(set) var asked: [ProductID] = []

    /// `script`: the walk's `buy` answers in order. `offers`: "ok" (default), "fail" (the App Store can't be reached)
    /// or "empty" (no products). `canPay`: AppStore.canMakePayments.
    public init(script: [WalkAnswer.Buy], offers: String?, canPay: Bool) {
        self.script = script
        offersMode = offers
        self.canPay = canPay
    }

    public var canMakePayments: Bool { canPay }

    /// The two packs as Stillburn.storekit lists them, with its placeholder prices.
    public func offers() async throws -> [PackOffer] {
        switch offersMode ?? "ok" {
        case "fail": throw APIFailure.offline(.notConnectedToInternet)
        case "empty": return []
        default:
            return [PackOffer(product: .one, title: "One lamp", line: "One matter, seven nights", displayPrice: "$2.99"),
                    PackOffer(product: .three, title: "Three lamps", line: "The next three matters", displayPrice: "$6.99")]
        }
    }

    public func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome {
        asked.append(id)
        guard canPay else { return .failed("payments are off") }
        guard !script.isEmpty else { return .failed("no buy left in the walk's script") }
        let step = script.removeFirst()
        switch step.outcome {
        case .purchased:
            let p = make(id, account: account.uuidString.lowercased())
            open.append(p)
            return .purchased(p)
        case .pending:
            waiting.append(make(id, account: account.uuidString.lowercased()))
            return .pending
        case .cancelled: return .cancelled
        case .failed: return .failed("the App Store refused")
        }
    }

    public func unfinished() async -> [SignedPurchase] { open }

    /// StoreKit hands every unfinished transaction to the Transaction.updates listener once at each launch; with this
    /// on, each new `updates()` listener (one a launch) is handed them. Off by default: a walk's launch resend meets
    /// them already (walk P04).
    public var replaysUnfinished = false

    public func updates() -> AsyncStream<SignedPurchase> {
        let (stream, c) = AsyncStream<SignedPurchase>.makeStream()
        listeners.append(c)
        if replaysUnfinished { for p in open { c.yield(p) } }
        return stream
    }

    public func finish(_ transactionID: UInt64) async {
        open.removeAll { $0.transactionID == transactionID }
        finished.append(transactionID)
    }

    /// A walk's `{"approve": {}}` step: the Ask-to-Buy purchase left pending is approved, and yielded on `updates()`
    /// (S0 review C2). It stays unfinished until the app finishes it.
    public func approvePending() {
        guard !waiting.isEmpty else { return }
        let p = waiting.removeFirst()
        open.append(p)
        for c in listeners { c.yield(p) }
    }

    /// A transaction left unfinished by an earlier launch (walk P04): it is there when the app asks at launch.
    public func leaveUnfinished(_ p: SignedPurchase) { open.append(p) }

    /// A new transaction for this App Store's next id, signed as given.
    public func make(_ product: ProductID, account: String?, bend: (inout FakeStore.Transaction) -> Void = { _ in },
                     badSignature: Bool = false) -> SignedPurchase {
        let id = nextID
        nextID += 1
        var t = FakeStore.Transaction(id: id, product: product.rawValue, account: account)
        bend(&t)
        return SignedPurchase(jws: FakeStore.sign(t, badSignature: badSignature), transactionID: id, product: product)
    }
}
