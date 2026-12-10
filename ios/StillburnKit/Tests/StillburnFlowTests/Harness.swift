// A small driver for Stage and clock tests: virtual time, replies by rule, the rendered transcript (S0).
// WalkTests and KillTests use WalkRunner instead.

import Foundation
@testable import StillburnFlow
import StillburnTestSupport
import StillburnWire

final class Harness {
    let clock: VirtualClock
    let stage: Stage
    /// The reply to each prompt and when it is given; nil leaves the prompt open.
    var replies: (Prompt) -> (Reply, StageMS)? = { _ in nil }
    /// A gesture's events before its reply, and when each is pressed (Stage.press).
    var events: (Prompt) -> [(GestureEvent, StageMS)] = { _ in [] }
    private(set) var posted: [Prompt] = []

    init(pace: Pace = .normal) {
        clock = VirtualClock(pace: pace)
        stage = Stage(clock: clock, record: true)
        stage.onPrompt = { [unowned self] p in
            posted.append(p)
            for (e, at) in events(p) {
                clock.schedule(at: at) { [unowned self] in stage.press(p.id, e) }
            }
            guard let (r, at) = replies(p) else { return }
            clock.schedule(at: at) { [unowned self] in stage.answer(p.id, r) }
        }
    }

    /// Runs `body` as the tracked main task until it ends, or until nothing can move (then the result is nil).
    @discardableResult func run<T: Sendable>(_ body: @escaping () async throws -> T) async -> Result<T, Error>? {
        let task = stage.spawn(body)
        await settle(until: { task.result != nil })
        return task.result
    }

    /// Moves virtual time only when every tracked task is parked, until `done` or nothing is left to wake.
    /// A quiet stage with nothing to wake is given a few turns first: a cancellation reaches a parked task through
    /// a main-actor hop.
    func settle(until done: () -> Bool = { false }) async {
        var spins = 0
        var idle = 0
        while !done() && spins < 1_000_000 {
            spins += 1
            if clock.ledger.quiet {
                if clock.advance() { idle = 0; continue }
                idle += 1
                if idle > 50 { return }
            } else {
                idle = 0
            }
            await Task.yield()
        }
    }

    var lines: [String] {
        (stage.transcript?.render() ?? "").split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
    }

    /// A Flow on this stage with services that do nothing (events are kept by the NullAPI).
    func flow(api: NullAPI = NullAPI()) -> Flow {
        let day = WalkDayClock(start: Date(timeIntervalSince1970: 1_765_420_200), zone: TimeZone(identifier: "UTC")!, clock: clock)
        let services = Services(api: api, tokens: MemoryTokenStore(), phone: MemoryPhoneStore(),
                                outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day), day: day, purchases: NoPurchases(),
                                haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                                languages: ["en-US"], session: .invite)
        return Flow(stage: stage, services: services, flags: FlowFlags())
    }
}
