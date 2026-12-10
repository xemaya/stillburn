// StoreKit purchases against the server's ledger (C; architecture.md 3.11). S0 stub: the declarations.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public enum VerifyOutcome: Equatable, Sendable { case counted(WalletDTO), finishedUncounted(String), keep(String), rejoin }

public enum FinishRule {
    public static let finishReasons: Set<String> = ["bundle", "environment", "product", "quantity", "format"]
    /// The table in 0.4.
    public static func outcome(_ r: Result<VerifyResponse, APIFailure>) -> VerifyOutcome { fatalError("stream C") }
}

public final class PurchaseCoordinator {
    let api: StillburnAPI
    let purchases: Purchases
    let onWallet: (WalletDTO) -> Void

    public init(api: StillburnAPI, purchases: Purchases, onWallet: @escaping (WalletDTO) -> Void) {
        self.api = api
        self.purchases = purchases
        self.onWallet = onWallet
    }

    /// One Transaction.updates listener for the app's life (FlowHost owns it, R5).
    public func start() { fatalError("stream C") }
    /// At launch and on .active; 403 account retried at most daily.
    public func resendUnfinished() async { fatalError("stream C") }
    public func verify(_ p: SignedPurchase) async -> VerifyOutcome { fatalError("stream C") }
}
