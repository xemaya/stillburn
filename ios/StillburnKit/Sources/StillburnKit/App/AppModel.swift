// A thin SwiftUI wrapper (D; architecture.md 3.12, R5): every decision is FlowHost's (3.10), so walks test it.
// S0 wrote the mapping, which is all there is, and two additions from the S0 review: `covered` mirrors the host's
// privacy cover, which SwiftUI cannot observe on the plain FlowHost class (D7), and `actions` gives item views the
// menu, links and purchases (D2, C2).

import SwiftUI
import Observation
import StillburnRules
import StillburnFlow

@Observable public final class AppModel {
    public let host: FlowHost
    /// host.covered, copied after every scene change, so a PrivacyCover reading it redraws at once (S0 review D7).
    public private(set) var covered: Bool

    public init(host: FlowHost) {
        self.host = host
        self.covered = host.covered
    }

    /// -> host.scene(.active / .inactive / .background), then the cover is read back.
    public func onScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active: host.scene(.active)
        case .inactive: host.scene(.inactive)
        case .background: host.scene(.background)
        @unknown default: host.scene(.background)
        }
        covered = host.covered
    }

    /// Reduce Motion halves waits and fades (Q32): the live clock's pace follows the system setting.
    public func reduceMotion(_ on: Bool) {
        guard let live = host.stage.clock as? LiveClock, live.pace == .normal || live.pace == .reduced else { return }
        live.pace = on ? .reduced : .normal
    }

    /// The chrome's menu entry -> host.openMenu()
    public func openMenu() { host.openMenu() }

    /// A link no script waits on (help lines, links) -> host.services.links.open (S0 review D2).
    public func open(_ t: LinkTarget) { host.services.links.open(t) }

    /// A pack bought for an `Ask.buy` prompt: the App Store's answer, made for this account (S0 review C2, D2). The
    /// paywall script verifies a `.purchased` answer through `Services.verify`.
    public func buy(_ p: ProductID) async -> BuyOutcome {
        guard let account = host.flow.me?.accountToken else { return .failed("no account") }
        do {
            return try await host.services.purchases.buy(p, account: account)
        } catch {
            return .failed(String(describing: error))
        }
    }

    /// What StageView's item views may do besides answering (`\.stageActions`; 3.12 as amended).
    public var actions: StageActions {
        StageActions(openMenu: { [weak self] in self?.openMenu() },
                     open: { [weak self] t in self?.open(t) },
                     buy: { [weak self] p in await self?.buy(p) ?? .cancelled })
    }
}
