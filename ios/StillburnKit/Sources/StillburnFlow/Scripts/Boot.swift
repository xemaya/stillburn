// main.js (B): the first run, start to finish: the door, the warm-up, the guardian, the asking, the lot, the
// reading, the clearing, the first lamp. Coming back on a later night tends the lamp. Not Main.swift: SwiftPM takes a
// file named main.swift, in any letter case, as an executable's entry point.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    /// How one asking ends, for boot's loop: main.js askAndRead's `{}`, `{again: true}`, `{rested: true}` and
    /// `{crisis: true, local}`.
    enum Asked: Equatable {
        case done, again, rested
        case crisis(local: Bool)
    }

    // js: main.js#turnAway e02fb49d
    /// Turned away (doc 12 §10): say so, and go back to the doors. Where it was noticed is all that is kept.
    func turnAway(_ kind: DeclineKind, local: Bool) async throws -> Asked {
        if local { event(.decline(where: "phone")) }
        try await declined(kind)
        return .again
    }

    // js: main.js#askAndRead f9cf6277
    func askAndRead(_ chart: Chart, _ warm: Warm?) async throws -> Asked {
        let left = await lampsLeft()
        let door = try await doors(Rules.guessDoor(s.day.now(), in: s.day.zone),
                                   note: (left?.balance ?? 1) < 1 ? PAYWALL.doors : nil)
        let shadow = try await shadows(door)
        // The first time her words would go to the model, she is told where they go, and asked (doc 04 §6).
        let ai = try await beforeTelling()
        let text: String
        switch try await tell(door, shadow, ai: ai) {
        case .text(let t): text = t
        case .crisis(let local): return .crisis(local: local)
        case .decline(let kind, let local): return try await turnAway(kind, local: local)
        }
        let line: String
        var plan: Plan
        let matter: String?
        switch try await confirm(door: door, shadow: shadow, text: text, guardian: chart.guardian, ai: ai) {
        case .matter(let l, let p, let m): (line, plan, matter) = (l, p, m)
        case .crisis(let local): return .crisis(local: local)
        case .decline(let kind, let local): return try await turnAway(kind, local: local)
        }
        // A new matter needs a lamp of its own. The first is free; past it, the next is offered here, once she has been
        // heard and before the lot (doc 07 §9.1). Set down for now, she rests.
        guard try await lampFor() else { return .rested }
        let sealed = Civil.night(of: s.day.now(), in: s.day.zone)
        try await planAhead(plan: plan, guardian: chart.guardian, sealed: sealed)
        // Between: their star, if she knows their birthday. If not, the lot speaks alone.
        let between = plan.route == .between ? try await theirStar(chart.natal) : nil
        if plan.route == .between && between == nil {
            plan = Plan(route: .knot, act: plan.act, occasion: plan.occasion, occasionInDays: plan.occasionInDays)
        }
        let reading: StoredReading
        switch try await turnAndRead(chart: chart, warm: warm, door: door, shadow: shadow, text: text, line: line, plan: plan,
                                     between: between, matter: matter, sealed: sealed, ai: ai) {
        case .reading(let r): reading = r
        case .crisis: return .crisis(local: false)
        case .decline(let kind): return try await turnAway(kind, local: false)
        }
        try await clearing(reading.remedy, line: line, guardian: chart.guardian)
        // A mark for the day she walks in, or the night the stars chose: given with the lamp.
        let mark = Compose.markOf(plan: plan, reading: reading.composed, chart: chart, sealed: sealed)
        if let mark { try await giveMark(mark, lampLit: reading.remedy == .lamp) }
        var lit = reading
        lit.mark = mark.map { ReadingMark(label: $0.label, day: $0.day) }
        // native: paywall-402. A lamp the server would not light, set down at the next lamp, rests her as lampFor's
        // does: the sanctuary, then the doors (C10).
        guard try await firstLamp(reading: lit, warm: warm) else { return .rested }
        return .done
    }

    // js: main.js#accountOrNone 4f15f100
    /// Her account, or nil when the server says there is none (a 401). A server restarting or a connection dropping is
    /// not the same as no account: it is asked again after 1, 2, 4 and 8 s (real time, as the web's setTimeout) before
    /// giving up, so she is not sent back to the invitation. The last failure ends on boot's error screen.
    func accountOrNone() async throws -> MeResponse? {
        for raw: Double in [1000, 2000, 4000, 8000] {
            do {
                return try await readMe()
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try await wait(stage.clock.pace.stage(raw: raw))
            }
        }
        return try await readMe()
    }

    // js: main.js#boot 2b88b3c5
    // native: err-retry
    /// The only entry point and the only resume (design-script 3.8). Anything it throws but a cancel ends on the error
    /// screen, as main.js's `boot().catch(...)`.
    public func boot() async throws {
        do {
            try await run()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try await wentQuiet()
        }
    }

    /// main.js boot's body.
    func run() async throws {
        if flags.reset { s.phone.clear() }
        stage.fx.post(.dust(true))
        // native: disclosure. A launch that opens on a burning lamp is nightly's to raise it (a later night's first
        // screen); any other launch raises it on its first screen.
        if s.phone.get().lamp == nil { disclose() }

        // No account (the server's 401), and the door asks for the code.
        if try await accountOrNone() == nil {
            try await gate(flags.invite)
            try await readMe()
        }
        // native: reconcile
        if let me { reconcile(me) }

        let saved = s.phone.get()
        // A lamp still burning is tended. Once it closes (returned or tied), she can bring something else.
        if let lamp = saved.lamp { try await nightly(lamp) }
        // native: disclosure. A lamp that closed at launch (tied the night before, or closed by reconcile) is let go
        // with no screen of nightly's, so the doors are this night's first screen (C09).
        if stage.disclosureAt == nil { disclose() }

        var warm = saved.warm
        let chart: Chart
        if let c = saved.chart {
            chart = c
        } else {
            try await arrival()
            let b = try await breath()
            let t = try await take()
            let w = Warm(bucket: b.bucket, ms: b.ms, object: t.object, first: t.first, switched: t.switched)
            s.phone.set { $0.warm = w }
            warm = w
            try await warmClose()
            chart = try await birth()
            s.phone.set { $0.chart = chart }
            profile(chart)
        }
        // Left halfway through inviting the guardian? Then it is invited again, from the haze.
        if saved.invited != true {
            try await inviteGuardian(chart, warm)
            s.phone.set { $0.invited = true }
        }

        while true {
            switch try await askAndRead(chart, warm) {
            case .again:
                continue
            case .rested:
                // Interim (C, catch-up): the sanctuary is gone (lamp.js 51d7779), so a set-down goes back to the main
                // screen. B's port of the main.js loop replaces this.
                _ = try await home()
                continue
            case .done:
                return
            case .crisis(let local):
                // Counted once: here if this phone caught it, on the server if the server or the model did.
                if local { event(.crisis(where: "phone")) }
                try await crisis()
            }
        }
    }

    // native: outbox
    /// `api.profile(...).catch(() => {})`: her star and guardian, never her birth date. Sent in the background; a
    /// failure is queued and sent again (C's Outbox).
    func profile(_ chart: Chart) {
        let r = ProfileRequest(mansion: chart.natal, guardian: chart.guardian)
        let api = s.api, outbox = s.outbox, day = s.day
        background("profile") {
            do {
                try await api.setProfile(r)
            } catch {
                outbox.enqueue(.profile(r, at: day.now()))
            }
        }
    }

    // native: reconcile
    /// The phone made to agree with the account at launch (contract A.3, C's Reconcile): a lamp closed on the server is
    /// closed here, one lit there and missing here is adopted, one lit here without an id is registered, and the chart
    /// is sent again if the server has none. FlowHost does the same each time the app comes back.
    func reconcile(_ me: MeResponse) {
        let plan = Reconcile.plan(phone: s.phone.get(), me: me, today: Civil.night(of: s.day.now(), in: s.day.zone))
        guard !plan.isEmpty else { return }
        let outbox = s.outbox
        Reconcile.apply(plan, phone: s.phone, outbox: outbox, day: s.day)
        background("outbox") { await outbox.flush(force: true) }
    }
}
