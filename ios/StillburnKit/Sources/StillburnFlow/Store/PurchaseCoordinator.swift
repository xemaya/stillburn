// StoreKit purchases against the server's ledger (C; architecture.md 3.11, 0.4). A signed transaction is sent to
// POST /api/iap/verify, and the answer decides by the finish table whether StoreKit may forget it. A transaction is
// finished only when the server has counted it, or when it can never be counted: never on a network error, a 401, a
// 403 `account` or a server fault, so a lamp she paid for is never lost.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public enum VerifyOutcome: Equatable, Sendable { case counted(WalletDTO), finishedUncounted(String), keep(String), rejoin }

public enum FinishRule {
    /// 400 `purchase` reasons that say the transaction is not one this app can ever count: finished, uncounted.
    public static let finishReasons: Set<String> = ["bundle", "environment", "product", "quantity", "format"]

    /// The table in 0.4 (it overrides the contract's §4.5 for 403):
    /// 200 -> counted (also when already counted for her); 400 `purchase` with a reason above -> finished uncounted;
    /// 400 `purchase` with any other reason (root, chain, intermediate, leaf, expired, key, signature, alg, der) ->
    /// kept, the chain may be fixed on the server; 403 `account` -> kept, retried at most daily; 409 `owned` ->
    /// finished uncounted; 401 -> rejoin, then retry; 429, 503, 5xx, any other answer, offline or unreadable -> kept.
    public static func outcome(_ r: Result<VerifyResponse, APIFailure>) -> VerifyOutcome {
        switch r {
        case .success(let v):
            return .counted(v.wallet)
        case .failure(.server(let e)):
            switch e {
            case .purchase(let reason): return finishReasons.contains(reason) ? .finishedUncounted(reason) : .keep("purchase " + reason)
            case .owned: return .finishedUncounted("owned")
            case .account: return .keep("account")
            case .auth: return .rejoin
            case .purchasesOff: return .keep("purchases off")
            case .busy: return .keep("busy")
            case .server: return .keep("server")
            default: return .keep(String(describing: e))
            }
        case .failure(.offline(let code)):
            return .keep("offline \(code.rawValue)")
        case .failure(.decoding):
            return .keep("unreadable")
        }
    }
}

public final class PurchaseCoordinator {
    let api: StillburnAPI
    let purchases: Purchases
    let onWallet: (WalletDTO) -> Void

    /// How a verify that the updates listener starts is run. FlowHost makes it a tracked stage task, so a walk's
    /// virtual time waits for it; by default it is a plain task.
    public var spawn: (@escaping () async -> Void) -> Void = { body in Task { await body() } }
    /// The wall clock, for the daily retry of a transaction refused as another account's.
    public var now: () -> Date = { Date() }

    /// Where the refusals are kept between launches: FlowHost gives the outbox's file store (refused.json beside
    /// outbox.json, merge review 11). Without one they last as long as this coordinator.
    public var refusals: RefusalStore? {
        didSet { refused = refusals?.loadRefusals() ?? [:] }
    }

    private var listener: Task<Void, Never>?
    /// 403 `account`: when each such transaction was last sent (E6: it stays unfinished, and is tried at most daily).
    private var refused: [UInt64: Date] = [:]
    /// Transactions being verified now: a launch's resend and the updates listener may meet the same one.
    private var verifying: Set<UInt64> = []
    /// Every outcome, in order: what tests and walks read.
    public private(set) var outcomes: [(transaction: UInt64, outcome: VerifyOutcome)] = []

    public init(api: StillburnAPI, purchases: Purchases, onWallet: @escaping (WalletDTO) -> Void) {
        self.api = api
        self.purchases = purchases
        self.onWallet = onWallet
    }

    /// One Transaction.updates listener for the app's life (FlowHost owns it, R5). Calling it again does nothing.
    /// StoreKit hands it every unfinished transaction once at each launch: one refused as another account's less than
    /// a day ago is left to the daily resend, as resendUnfinished leaves it (the review of 2026-12-10).
    public func start() {
        guard listener == nil else { return }
        let stream = purchases.updates()
        listener = Task { [weak self] in
            for await p in stream {
                guard let self else { return }
                if self.refusedRecently(p.transactionID) { continue }
                self.spawn { _ = await self.verify(p) }
            }
        }
    }

    /// Ends the listener (tests).
    public func stop() {
        listener?.cancel()
        listener = nil
    }

    /// At launch and on .active: every unfinished transaction is sent again, in StoreKit's order. One refused as
    /// another account's (403) is sent again only a day after it was last tried.
    public func resendUnfinished() async {
        let unfinished = await purchases.unfinished()
        // A transaction finished elsewhere (a refund, another device) is forgotten here too.
        let open = Set(unfinished.map(\.transactionID))
        if refused.keys.contains(where: { !open.contains($0) }) {
            refused = refused.filter { open.contains($0.key) }
            refusals?.saveRefusals(refused)
        }
        for p in unfinished {
            if refusedRecently(p.transactionID) { continue }
            _ = await verify(p)
        }
    }

    /// Refused as another account's (403) less than a day ago: not sent again yet (E6; the finish table's "retried at
    /// most daily"). A buy in the shop is verified at once all the same.
    private func refusedRecently(_ id: UInt64) -> Bool {
        guard let last = refused[id] else { return false }
        return now().timeIntervalSince(last) < 86_400
    }

    /// When a transaction was last refused as another account's; nil once it is finished. Kept between launches.
    private func refusal(_ id: UInt64, _ at: Date?) {
        guard refused[id] != at else { return }
        refused[id] = at
        refusals?.saveRefusals(refused)
    }

    /// Sends one transaction and finishes it if the table says so. A rejoin is left to the flow (the gate under the
    /// invite policy); the transaction stays unfinished and the next resend tries it again.
    public func verify(_ p: SignedPurchase) async -> VerifyOutcome {
        guard !verifying.contains(p.transactionID) else { return .keep("being verified") }
        verifying.insert(p.transactionID)
        defer { verifying.remove(p.transactionID) }
        let result: Result<VerifyResponse, APIFailure>
        do {
            result = .success(try await api.verifyPurchase(p.jws))
        } catch let e as APIFailure {
            result = .failure(e)
        } catch {
            return .keep("cancelled")
        }
        let outcome = FinishRule.outcome(result)
        outcomes.append((p.transactionID, outcome))
        switch outcome {
        case .counted(let wallet):
            refusal(p.transactionID, nil)
            await purchases.finish(p.transactionID)
            onWallet(wallet)
        case .finishedUncounted:
            refusal(p.transactionID, nil)
            await purchases.finish(p.transactionID)
        case .keep(let why):
            if why == "account" { refusal(p.transactionID, now()) }
        case .rejoin:
            break
        }
        return outcome
    }
}
