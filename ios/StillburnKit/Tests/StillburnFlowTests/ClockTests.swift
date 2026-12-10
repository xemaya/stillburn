// The clocks (architecture.md 3.7): virtual determinism, Deadline, pause. S0.

import Foundation
import Testing
@testable import StillburnFlow

@Test func virtualClockWakesInTimeOrderTiesInCreationOrder() {
    let clock = VirtualClock()
    var order: [String] = []
    clock.schedule(at: 300) { order.append("c") }
    clock.schedule(at: 100) { order.append("a") }
    clock.schedule(at: 300) { order.append("d") }
    clock.schedule(at: 200) { order.append("b") }
    var times: [StageMS] = []
    while clock.advance() { times.append(clock.now) }
    #expect(order == ["a", "b", "c", "d"])
    #expect(times == [100, 200, 300, 300])
    #expect(clock.pending == 0)
}

@Test func virtualClockNeverGoesBack() {
    let clock = VirtualClock()
    clock.schedule(at: 500) {}
    #expect(clock.advance())
    var fired: StageMS?
    clock.schedule(at: 100) { fired = clock.now }
    #expect(clock.advance())
    #expect(fired == 500)
}

@Test func cancelledTimersDoNotFire() {
    let clock = VirtualClock()
    var fired = false
    let id = clock.schedule(at: 50) { fired = true }
    clock.cancel(id)
    #expect(!clock.advance())
    #expect(!fired)
    #expect(clock.now == 0)
}

@Test func sleepersParkInTheLedger() async throws {
    let h = Harness()
    let r = await h.run { () async throws -> StageMS in
        try await h.stage.wait(1200)
        try await h.stage.wait(300)
        return h.clock.now
    }
    #expect(try r?.get() == 1500)
    #expect(h.clock.ledger.live == 0)
    #expect(h.clock.ledger.blocked == 0)
}

@Test func twoRunsAreIdentical() async throws {
    func once() async -> [String] {
        let h = Harness()
        await h.run {
            let a = h.stage.spawn { try await h.stage.wait(700); h.stage.log("a") }
            let b = h.stage.spawn { try await h.stage.wait(300); h.stage.log("b") }
            try await h.stage.first(a, b)
            h.stage.log("first")
            try await h.stage.wait(1000)
        }
        return h.lines
    }
    let one = await once()
    #expect(one == ["300  b", "300  first", "700  a"])
    #expect(await once() == one)
}

@Test func paceTurnsRawTimeIntoStageTime() {
    #expect(Pace.normal.stage(raw: 350) == 350)
    #expect(Pace.reduced.stage(raw: 350) == 700)
    #expect(abs(Pace.fast.stage(raw: 350) - 350 / 0.12) < 1e-9)
    #expect(Pace.fast.holdsAreTaps && !Pace.normal.holdsAreTaps)
}

@Test func deadlinesScaleOrNot() {
    #expect(Deadline.stage(16000).due(from: 100, pace: .fast) == 16100)
    #expect(Deadline.unscaled(16000).due(from: 100, pace: .normal) == 16100)
    #expect(abs(Deadline.unscaled(16000).due(from: 100, pace: .fast) - (100 + 16000 / 0.12)) < 1e-6)
    #expect(Deadline.unscaled(16000).due(from: 0, pace: .reduced) == 32000)
}

/// reading.js turnAndRead's race: the request runs while the sky turns, then the answer or the 16 s deadline.
@Test func readingRaceIsDeterministic() async throws {
    for (latency, expected) in [(1200.0, "5200  reading slots"), (21000, "21000  reading slots"), (30000, "21200  reading offline")] {
        let h = Harness()
        await h.run {
            let asked = h.stage.spawn { () async throws -> String in
                try await h.stage.wait(latency)
                return "slots"
            }
            try await h.stage.wait(5200)
            let r = try await h.stage.value(of: asked, within: .stage(16000)) ?? "offline"
            h.stage.log("reading \(r)")
        }
        #expect(h.lines.last == expected)
    }
}

@Test func anUnscaledDeadlineIsRealTimeAtAnyPace() async throws {
    let h = Harness(pace: .fast)
    await h.run {
        let asked = h.stage.spawn { () async throws -> String in
            try await h.stage.wait(100_000)
            return "slots"
        }
        let r = try await h.stage.value(of: asked, within: .unscaled(1200)) ?? "offline"
        h.stage.log("reading \(r)")
    }
    #expect(h.lines.last == "10000  reading offline")
}

@Test func liveClockPausesStageTime() async throws {
    let clock = LiveClock(pace: .normal)
    clock.pause()
    #expect(clock.paused)
    let t0 = clock.now
    var fired = false
    clock.schedule(at: t0 + 5) { fired = true }
    try await Task.sleep(for: .milliseconds(60))
    #expect(clock.now == t0)
    #expect(!fired)
    clock.resume()
    // 5 ms of stage time once resumed; polled, so a busy machine only makes the test slower.
    for _ in 0..<200 where !fired { try await Task.sleep(for: .milliseconds(10)) }
    #expect(fired)
    #expect(clock.now > t0)
}

@Test func liveClockSleepsAtThePace() async throws {
    let clock = LiveClock(pace: .fast)
    let start = ContinuousClock.now
    try await clock.sleep(until: clock.now + 500)
    let real = ContinuousClock.now - start
    #expect(real >= .milliseconds(50))
    #expect(clock.now >= 500)
}

@Test func liveClockKeepsTimeAcrossAPaceChange() async throws {
    let clock = LiveClock(pace: .normal)
    try await Task.sleep(for: .milliseconds(30))
    let before = clock.now
    clock.pace = .fast
    #expect(clock.now >= before)
    #expect(clock.now < before + 50)
}
