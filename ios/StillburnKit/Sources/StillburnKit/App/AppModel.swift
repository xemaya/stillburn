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

    /// The app's minute timer while the scene is active -> host.dayTick() (3.10): the 04:00 turn, the three-hour
    /// disclosure (R19) and the outbox's due records. StillburnRoot runs it in a task that ends when the scene leaves
    /// active, so a phone in a pocket is not woken.
    public func ticking() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Self.untilNextMinute(Date())))
            if Task.isCancelled { return }
            host.dayTick()
        }
    }

    /// Seconds from `now` to just past the next minute of the wall clock, so 04:00 is seen at 04:00 and not a minute on.
    nonisolated static func untilNextMinute(_ now: Date) -> Double {
        60 - now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60) + 0.25
    }

    /// Reduce Motion halves waits and fades (Q32): the live clock's pace follows the system setting.
    public func reduceMotion(_ on: Bool) {
        guard let live = host.stage.clock as? LiveClock, live.pace == .normal || live.pace == .reduced else { return }
        live.pace = on ? .reduced : .normal
    }

    /// The chrome's menu entry -> host.openMenu()
    public func openMenu() { host.openMenu() }

    /// The resting lamp's mark again (a button tagged `opens: .mark`) -> host.openMark(); nothing when the lamp gave no
    /// mark, or while another sheet is open.
    public func openMark() { _ = host.openMark() }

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
                     buy: { [weak self] p in await self?.buy(p) ?? .cancelled },
                     openMark: { [weak self] in self?.openMark() })
    }
}
