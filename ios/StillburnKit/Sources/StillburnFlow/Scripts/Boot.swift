// main.js (B): the first run (the door, the warm-up, the birth night, the guardian appearing), then the main screen.
// Everything after starts and ends at the main screen: tending the lamp, and, when no lamp is burning, the asking (door,
// shadow, words, the plan, the lot, the reading, the clearing, a mark, a lamp). Not Main.swift: SwiftPM takes a file
// named main.swift, in any letter case, as an executable's entry point.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    /// How one asking ends, for boot's loop: main.js askAndRead's `{}` (back to the main screen), `{again: true}` (back
    /// to the doors) and `{crisis: true, local}`.
    enum Asked: Equatable {
        case done, again
        case crisis(local: Bool)
    }

    // js: main.js#turnAway e02fb49d
    /// Turned away (doc 12 §10): say so, and go back to the doors. Where it was noticed is all that is kept.
    func turnAway(_ kind: DeclineKind, local: Bool) async throws -> Asked {
        if local { event(.decline(where: "phone")) }
        try await declined(kind)
        return .again
    }

    // js: main.js#askAndRead 0f351f2b
    /// Something on her mind, from the main screen when no lamp is burning. Every step before her words are given has a
    /// way back to the main screen (`.done`); `.again`: turned away, back to the doors.
    func askAndRead(_ chart: Chart, _ warm: Warm?) async throws -> Asked {
        let left = await lampsLeft()
        guard let door = try await doors(Rules.guessDoor(s.day.now(), in: s.day.zone),
                                         note: (left?.balance ?? 1) < 1 ? PAYWALL.doors : nil) else { return .done }
        guard let shadow = try await shadows(door) else { return .done }
        // The first time her words would go to the model, she is told where they go, and asked (doc 04 §6).
        let ai = try await beforeTelling()
        let text: String
        switch try await tell(door, shadow, ai: ai) {
        case nil: return .done
        case .text(let t)?: text = t
        case .crisis(let local)?: return .crisis(local: local)
        case .decline(let kind, let local)?: return try await turnAway(kind, local: local)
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
        // heard and before the lot (doc 07 §9.1). Set down for now, back to the main screen.
        guard try await lampFor() else { return .done }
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
        // native: paywall-402. A lamp the server would not light, set down at the next lamp, goes back to the main
        // screen as lampFor's set-down does; so does a lamp lit and kept.
        try await firstLamp(reading: lit, warm: warm)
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

    // js: main.js#boot 9344ad94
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
        // native: disclosure. Every launch raises it on its first screen: the arrival, the guardian appearing again, or
        // the main screen.
        disclose()

        // No account (the server's 401), and the door asks for the code.
        if try await accountOrNone() == nil {
            try await gate(flags.invite)
            try await readMe()
        }
        // native: reconcile
        if let me { reconcile(me) }
        // main.js's ?away pretends she was last here days ago, to see the dust: the app has no address bar, and a walk
        // sets `seen` on its phone instead.

        // A phone can lose what it keeps (the web's page storage, which iOS clears after a week unused; the app's file,
        // with a reinstall, while its session stays in the Keychain). The server remembers her guardian and star, never
        // the birth date, so she meets her guardian again instead of starting over. ?reset starts over on purpose:
        // remembered until the new run has its own guardian, so a launch halfway does not bring the old one back.
        if flags.reset { s.phone.set { $0.fresh = true } }
        let kept = s.phone.get()
        if kept.fresh != true, kept.chart == nil, let guardian = me?.user.guardian, let natal = me?.user.mansion {
            s.phone.set { $0.chart = Chart(birth: nil, natal: natal, guardian: guardian); $0.invited = true }
        }

        let saved = s.phone.get()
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
            s.phone.set {
                $0.chart = chart
                $0.fresh = nil
            }
        }
        // Left halfway through inviting the guardian? Then it appears again.
        if saved.invited != true {
            try await inviteGuardian(chart, warm)
            profile(chart)
            // The first meeting leaves no dust: she has been here today.
            let today = Civil.night(of: s.day.now(), in: s.day.zone)
            s.phone.set {
                $0.invited = true
                $0.seen = today
                $0.dust = 0
            }
        }

        // From here on, everything starts and ends at the main screen.
        while true {
            var pick = try await home()
            // After the vow is returned she may bring something else at once.
            if pick == .tend, let lamp = s.phone.get().lamp, try await nightly(lamp) == .bring { pick = .ask }
            guard pick == .ask else { continue }
            event(.ask)
            // The web's fetches answer in the order they were made: the event's goes out before the doors read her
            // lamps, as its background task gets the turn the asking's first request would otherwise take.
            await Task.yield()
            asking: while true {
                switch try await askAndRead(chart, warm) {
                case .again:
                    continue asking
                case .done:
                    break
                case .crisis(let local):
                    // Counted once: here if this phone caught it, on the server if the server or the model did.
                    if local { event(.crisis(where: "phone")) }
                    try await crisis()
                }
                break asking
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
