// The app's lifecycle without SwiftUI (architecture.md 3.10, critic R5). S0 wrote the skeleton from the prototype's
// ScriptedRun; C owns it. Everything AppModel used to decide (0.4 Background, resume-active, err-retry, the restart
// after Erase, the foreground flush, resend and reconcile) lives here, so walks test it.
//
// - start(): the purchases listener (once for the app's life), the launch's own work in a tracked task beside the boot
//   (SessionBootstrap.ensure, the outbox flush, unfinished purchases), then Flow.boot(). Under `.open` the session
//   has a task of its own, and the boot's first read of /api/me waits for it.
// - restart(): the web's location.replace / reload: cancel, await, stage.clear(), `relaunch`, new Flow, the launch's
//   work, boot.
// - scene(): the privacy cover and the live clock's pause; on the return to .active: the boot error screen retries
//   (err-retry); a flow parked on the main screen (a lamp lit until tomorrow night, nothing to choose) whose civil
//   night changed while away starts again;
//   otherwise the outbox is flushed, unfinished purchases sent again, /api/me read and reconciled (resume-active).
// - dayTick(): the app's minute timer (walks send `tick`): the 04:00 turn restarts a parked flow, the "no person on
//   the other side" line is raised again after three hours in one sitting (R19), and the outbox sends what is due.
// The scripts see Services.api wrapped in FlushingAPI, so the outbox is flushed after any successful call; `services`
// keeps the plain API, with `verify` filled by the purchases coordinator.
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
    /// The services as given, with `verify` filled by `purchases`. The scripts' copy has the API wrapped in FlushingAPI.
    public let services: Services
    public let flags: FlowFlags
    /// The one Transaction.updates listener, the resend of unfinished purchases, and Services.verify (R5).
    public let purchases: PurchaseCoordinator
    public let bootstrap: SessionBootstrap
    /// The launch's session under `.open`: SessionBootstrap.ensure, in a tracked task of its own beside the boot. A
    /// script's read of /api/me waits until it has ended (FlushingAPI.session). Nil under `.invite`.
    private var session: Spawned<MeResponse?>?
    /// The scene's phase, as last told.
    public private(set) var phase: LifecyclePhase = .active

    /// What the scripts are given: `services` with the API wrapped so the outbox flushes after each success.
    private let scripts: Services
    private var started = false
    /// The civil night (04:00 boundary) the current launch began in.
    private var night: DayKey
    /// When the scene left .active, and the civil night then.
    private var leftNight: DayKey?
    /// One sitting: since the launch began or the scene came back to .active.
    private var sittingSince: Date
    /// The last disclosure: its stage time as last seen on the stage, and when it was raised on the wall clock.
    private var seenDisclosure: StageMS?
    private var disclosedAt: Date?

    /// Three hours in one sitting raise the disclosure again (R19).
    public static let sitting: TimeInterval = 3 * 3600

    /// `record`: keep a transcript (walks, Desk); the app passes false (S0).
    public init(services: Services, clock: StageClock, flags: FlowFlags, record: Bool = false) {
        self.flags = flags
        let stage = Stage(clock: clock, record: record)
        self.stage = stage
        let box = HostBox()
        let coordinator = PurchaseCoordinator(api: services.api, purchases: services.purchases,
                                              onWallet: { [box] w in box.host?.counted(w) })
        coordinator.spawn = { [weak stage] body in _ = stage?.spawn { await body() } }
        coordinator.now = { [day = services.day] in day.now() }
        coordinator.refusals = services.outbox.store as? RefusalStore
        purchases = coordinator
        var given = services
        given.verify = { [coordinator] p in await coordinator.verify(p) }
        self.services = given
        var scripts = given
        let flushing = FlushingAPI(services.api, outbox: services.outbox,
                                   spawn: { [weak stage] body in _ = stage?.spawn { await body() } })
        // native: no-invite. Under `.open` the launch makes the account, and a script's read waits for it.
        if services.session == .open { flushing.session = { [box] in try await box.host?.sessionEnded() } }
        scripts.api = flushing
        self.scripts = scripts
        bootstrap = SessionBootstrap(api: services.api, tokens: services.tokens, policy: services.session)
        flow = Flow(stage: stage, services: scripts, flags: flags)
        let now = services.day.now()
        night = Self.civilNight(now, zone: services.day.zone)
        sittingSince = now
        services.outbox.attach(phone: services.phone)
        services.outbox.attach(ledger: clock.ledger)
        box.host = self
    }

    /// The purchases listener (once), the launch's own work beside the boot, then Flow.boot().
    public func start() {
        if !started {
            started = true
            purchases.start()
        }
        launch()
        boot(flow)
    }

    /// The web's location.replace / reload: cancel, await, stage.clear(), log `relaunch`, new Flow, boot().
    public func restart() async {
        restarting = true
        await stop()
        stage.clear()
        stage.log("relaunch")
        flow = Flow(stage: stage, services: scripts, flags: flags)
        launch()
        boot(flow)
        restarting = false
    }

    /// 0.4 Background, with the night check, err-retry and the foreground sync on the return to .active.
    public func scene(_ p: LifecyclePhase) {
        stage.log("phase " + p.rawValue)
        let was = phase
        phase = p
        covered = p != .active
        if let live = stage.clock as? LiveClock {
            if p == .active { live.resume() } else { live.pause() }
        }
        let now = services.day.now()
        guard p == .active else {
            if was == .active { leftNight = Self.civilNight(now, zone: services.day.zone) }
            return
        }
        guard was != .active else { return }
        let away = leftNight
        leftNight = nil
        sittingSince = now
        if stage.showsError {
            relaunch()
            return
        }
        if parked, let away, Self.civilNight(now, zone: services.day.zone) != away {
            relaunch()
            return
        }
        foreground()
    }

    /// Wall-clock check while active: the 04:00 turn, the three-hour disclosure (R19), the outbox's due records. The
    /// app's timer calls it; walks send `tick`. Logs `tick HH:mm` (local, the day clock's zone).
    public func dayTick() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = services.day.zone
        let now = services.day.now()
        let c = cal.dateComponents([.hour, .minute], from: now)
        stage.log("tick " + Self.two(c.hour ?? 0) + ":" + Self.two(c.minute ?? 0))
        if parked, Self.civilNight(now, zone: services.day.zone) != night {
            relaunch()
            return
        }
        disclose(now)
        if services.outbox.hasDue {
            let outbox = services.outbox
            _ = stage.spawn { await outbox.flush() }
        }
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

    /// The main screen's "See your mark again" (home.js): Flow.showMark over the main screen, a ledger-tracked child
    /// run kept as `menu`, since one sheet opens at a time (mark.js `showing`, keeping.js `openSheet`). Nil when the
    /// lamp gave no mark.
    @discardableResult public func openMark() -> Spawned<Void>? {
        if let menu, menu.result == nil { return menu }
        let phone = flow.s.phone.get()
        guard let lamp = phone.lamp,
              let mark = Compose.markOfLamp(mark: lamp.reading.mark, lot: lamp.reading.lot, chart: phone.chart) else { return nil }
        let flow = self.flow
        let run = stage.spawn { await flow.showMark(mark) }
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

    // MARK: Inside

    /// The flow rests on the main screen with nothing to choose: a lamp lit until tomorrow night (home.js, whose
    /// promise never settles then).
    var parked: Bool {
        stage.prompts.contains { if case .parked = $0.ask { return true } else { return false } }
    }

    private func boot(_ flow: Flow) {
        flow.requestRestart = { [weak self] in self?.relaunch() }
        main = stage.spawn { try await flow.boot() }
    }

    /// A restart asked for from inside a launch (Flow.requestRestart, the night check, the 04:00 turn, err-retry).
    private func relaunch() {
        guard !restarting else { return }
        restarting = true
        _ = stage.spawn { [weak self] in await self?.restart() }
    }

    /// The launch's own work, tracked beside the boot: the session (`.open` only), the outbox, unfinished purchases.
    private func launch() {
        services.outbox.launched()
        let now = services.day.now()
        night = Self.civilNight(now, zone: services.day.zone)
        sittingSince = now
        seenDisclosure = nil
        disclosedAt = nil
        let bootstrap = self.bootstrap, outbox = services.outbox, coordinator = purchases, invite = flags.invite
        let flow = self.flow, stage = self.stage
        // native: no-invite. Under `.open` the session gets a task of its own, which the boot's first read waits for
        // (FlushingAPI.session): sent before the join is answered, that read would find no account, and the boot would
        // ask for an invitation. Under `.invite` nothing is sent, and the boot's read and gate decide (the web's order).
        let session = services.session == .open ? stage.spawn { try await bootstrap.ensure(invite: invite) } : nil
        self.session = session
        _ = stage.spawn {
            if let session, case .success(let me?)? = try? await stage.ended(session), flow.me == nil { flow.me = me }
            await outbox.flush(force: true)
            await coordinator.resendUnfinished()
        }
    }

    /// What a script's read waits for under `.open` (FlushingAPI.session): the launch's session, until it has ended,
    /// however it ended. Then the stored token is the account's, or the read finds none and the boot's gate decides.
    /// At once once it has ended. Cancelling the waiting task throws.
    fileprivate func sessionEnded() async throws {
        guard let session, session.result == nil else { return }
        _ = try await stage.ended(session)
    }

    /// resume-active: flush, resend, read /api/me and reconcile, in that order (0.4 Background). A flush already
    /// running (the minute tick's, or one after a call) is waited for, so /api/me is read after the outbox's turn.
    private func foreground() {
        let s = services
        let outbox = s.outbox, coordinator = purchases
        let flow = self.flow
        _ = stage.spawn {
            await outbox.flush(force: true, wait: true)
            await coordinator.resendUnfinished()
            guard let me = try? await s.api.me() else { return }
            flow.me = me
            let today = Self.civilNight(s.day.now(), zone: s.day.zone)
            let plan = Reconcile.plan(phone: s.phone.get(), me: me, today: today)
            guard !plan.isEmpty else { return }
            Reconcile.apply(plan, phone: s.phone, outbox: outbox, day: s.day)
            await outbox.flush(force: true)
        }
    }

    /// A purchase counted: the flow's cached /api/me carries the new wallet.
    private func counted(_ w: WalletDTO) {
        flow.me = flow.me?.with(wallet: w)
    }

    /// R19: the scripts raise the disclosure on each night's first screen; after three hours in one sitting it is
    /// raised again. View-only: nothing is logged.
    private func disclose(_ now: Date) {
        if stage.disclosureAt != seenDisclosure {
            seenDisclosure = stage.disclosureAt
            if stage.disclosureAt != nil { disclosedAt = now }
        }
        let since = max(sittingSince, disclosedAt ?? sittingSince)
        guard now.timeIntervalSince(since) >= Self.sitting else { return }
        stage.raiseDisclosure()
        seenDisclosure = stage.disclosureAt
        disclosedAt = now
    }

    /// rules.js civilOf(date, 4): the calendar day of the instant four hours earlier, in the zone.
    nonisolated static func civilNight(_ d: Date, zone: TimeZone) -> DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: d.addingTimeInterval(-4 * 3600))
        return DayKey(y: c.year ?? 1970, m: c.month ?? 1, d: c.day ?? 1) ?? DayKey(y: 1970, m: 1, d: 1)!
    }

    private static func two(_ n: Int) -> String { n < 10 ? "0" + String(n) : String(n) }
}

/// Lets the purchases coordinator, made before the host, reach it once it exists.
private final class HostBox {
    weak var host: FlowHost?
}

extension Stage {
    /// A tracked task's result, waited for parked on the stage (counted as blocked, so walk time moves); cancelling the
    /// waiting task throws.
    fileprivate func ended<T: Sendable>(_ s: Spawned<T>) async throws -> Result<T, Error> {
        try await park { (w: Waiter<Result<T, Error>>) in s.whenDone { w.settle(.success($0)) } }
    }
}
