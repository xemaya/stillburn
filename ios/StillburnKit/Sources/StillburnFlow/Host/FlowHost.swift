// The app's lifecycle without SwiftUI (architecture.md 3.10, critic R5). S0 wrote this skeleton from the
// prototype's ScriptedRun; C owns it after. Everything AppModel used to decide (0.4 Background, resume-active,
// err-retry, the restart after Erase, the foreground flush, resend and reconcile) lives here, so walks test it.
//
// S0 skeleton: start() boots the flow, restart() relaunches it on the same stage, scene() keeps the cover and the
// live clock's pause, dayTick() logs the tick. C adds SessionBootstrap.ensure, the outbox flush, unfinished
// purchases, the night check on .active and the three-hour disclosure (R19).
// S0 review: the menu's run is kept as `menu` (B1), stop() takes `main` and `menu` out before it waits on them, so
// a runner never reads a restart as the end of the launch (B2), and init attaches the phone store to the outbox (C6).

import Foundation
import StillburnRules
import StillburnWire

nonisolated public enum LifecyclePhase: String, Codable, Sendable { case active, inactive, background }

public final class FlowHost {
    public private(set) var stage: Stage
    /// Privacy cover while not active (E3).
    public private(set) var covered: Bool = false
    /// The running boot task (main.js), if any. Walk runners wait on it. Nil while a restart is under way.
    public private(set) var main: Spawned<Void>?
    /// The corner sheet's run (Flow.openKeeping), from openMenu until it has finished or the launch stops.
    public private(set) var menu: Spawned<Void>?
    /// From the moment a restart is asked for (Flow.requestRestart, or restart() called) until the new boot is running:
    /// the old launch is ending, not finished (S0 review B2).
    public private(set) var restarting = false
    /// The flow of the current launch.
    public private(set) var flow: Flow
    public let services: Services
    public let flags: FlowFlags

    /// `record`: keep a transcript (walks, Desk); the app passes false (S0).
    public init(services: Services, clock: StageClock, flags: FlowFlags, record: Bool = false) {
        self.services = services
        self.flags = flags
        let stage = Stage(clock: clock, record: record)
        self.stage = stage
        self.flow = Flow(stage: stage, services: services, flags: flags)
        services.outbox.attach(phone: services.phone)
    }

    /// SessionBootstrap.ensure, outbox flush, unfinished purchases (C), then Flow.boot().
    public func start() {
        boot(flow)
    }

    /// The web's location.replace / reload: cancel, await, stage.clear(), log `relaunch`, new Flow, boot().
    public func restart() async {
        restarting = true
        await stop()
        stage.clear()
        stage.log("relaunch")
        flow = Flow(stage: stage, services: services, flags: flags)
        boot(flow)
        restarting = false
    }

    /// 0.4 Background, including the night check on .active (C).
    public func scene(_ p: LifecyclePhase) {
        stage.log("phase " + p.rawValue)
        covered = p != .active
        if let live = stage.clock as? LiveClock {
            if p == .active { live.resume() } else { live.pause() }
        }
    }

    /// Wall-clock check while active: the 04:00 turn, the three-hour disclosure (R19). The app's timer calls it;
    /// walks send `tick`. S0 logs `tick HH:mm` (local, the day clock's zone); C adds the checks.
    public func dayTick() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = services.day.zone
        let c = cal.dateComponents([.hour, .minute], from: services.day.now())
        stage.log("tick " + Self.two(c.hour ?? 0) + ":" + Self.two(c.minute ?? 0))
    }

    /// The chrome's menu entry: Flow.openKeeping(), a ledger-tracked child run, kept as `menu`. While one is still
    /// running it is returned again (keeping.js: `if (openSheet) return;`).
    @discardableResult public func openMenu() -> Spawned<Void> {
        if let menu, menu.result == nil { return menu }
        let flow = self.flow
        let run = stage.spawn { await flow.openKeeping() }
        menu = run
        return run
    }

    /// Cancels the running boot task and the menu's run without waiting for them to unwind (S0).
    public func cancel() {
        main?.cancel()
        menu?.cancel()
    }

    /// Cancels the running boot task and the menu's run and waits until both have unwound. Both are taken out first,
    /// so nothing reads a cancelled launch as finished while it unwinds (S0 review B2).
    public func stop() async {
        let runs = [main, menu].compactMap { $0 }
        main = nil
        menu = nil
        for r in runs { r.cancel() }
        for r in runs { await r.finished() }
    }

    private func boot(_ flow: Flow) {
        flow.requestRestart = { [weak self] in
            guard let self, !self.restarting else { return }
            self.restarting = true
            _ = self.stage.spawn { await self.restart() }
        }
        main = stage.spawn { try await flow.boot() }
    }

    private static func two(_ n: Int) -> String { n < 10 ? "0" + String(n) : String(n) }
}
