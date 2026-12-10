// Stage time (architecture.md 3.7), grown from proto-script/swift/Sources/Flow/Clock.swift.
// Times are stage milliseconds: the numbers the JS passes to wait(). Pace turns them into real time.

import Foundation

public typealias StageMS = Double

nonisolated public struct TimerID: Hashable, Sendable {
    public let raw: Int
    public init(raw: Int) { self.raw = raw }
}

public protocol StageClock: AnyObject {
    var now: StageMS { get }
    var pace: Pace { get }
    func sleep(until t: StageMS) async throws
    /// Run `fire` at stage time `t`. Used for timed answers and deadlines.
    @discardableResult func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> TimerID
    func cancel(_ id: TimerID)
    /// The tasks the stage knows about, for the headless runner. The live clock keeps it too but nothing reads it.
    var ledger: Ledger { get }
}

/// Counts tracked tasks and how many are parked on the stage (a sleep, a prompt, a race).
/// quiet == every tracked task is parked: only then may virtual time move. Every waker decrements `blocked` at the
/// moment it resumes a task, so a woken task counts as running before it has had a chance to run.
public final class Ledger {
    public internal(set) var live: Int = 0
    public internal(set) var blocked: Int = 0
    public var quiet: Bool { live == blocked }
    public init() {}
}

nonisolated public struct Pace: Sendable, Equatable {
    /// Real ms = stage ms x factor; waits AND fades (deviation fades-paced).
    public var factor: Double
    public var holdsAreTaps: Bool
    public init(factor: Double, holdsAreTaps: Bool) { self.factor = factor; self.holdsAreTaps = holdsAreTaps }
    public static let normal = Pace(factor: 1, holdsAreTaps: false)
    /// Reduce Motion.
    public static let reduced = Pace(factor: 0.5, holdsAreTaps: false)
    /// DEBUG -fast.
    public static let fast = Pace(factor: 0.12, holdsAreTaps: true)
    /// Raw (real) milliseconds expressed in stage time at this pace: holds, the 350 ms tap arming, unscaled deadlines.
    public func stage(raw ms: Double) -> StageMS { ms / factor }
}

nonisolated public enum Deadline: Sendable, Equatable {
    /// Scales with the pace, as the web's W().
    case stage(StageMS)
    /// Real ms, never shortened by the pace (deviation deadline-unscaled); still pauses with the stage.
    case unscaled(Double)

    /// The stage time at which the deadline falls, counted from `now`.
    func due(from now: StageMS, pace: Pace) -> StageMS {
        switch self {
        case .stage(let ms): return now + ms
        case .unscaled(let ms): return now + pace.stage(raw: ms)
        }
    }
}

/// What waits on a clock: a parked task, or a timer.
private enum Wake {
    case task(CheckedContinuation<Void, Error>)
    case timer(@MainActor () -> Void)
}

private struct Entry {
    let at: StageMS
    let seq: Int
    let wake: Wake
    func before(_ o: Entry) -> Bool { (at, seq) < (o.at, o.seq) }
}

/// The phone's clock (architecture.md 3.7, design-script 3.4): one timer map, one driver task that sleeps in real
/// time until the next wake, `(t - now) x factor`. `pause()` stops stage time while the app is inactive, so waits,
/// deadlines and every timestamped animation resume where they stopped.
public final class LiveClock: StageClock {
    public let ledger = Ledger()
    private var entries: [Int: Entry] = [:]
    private var seq = 0
    private var driver: Task<Void, Never>?
    /// Stage time accumulated up to `mark`, and the real instant it was taken (nil while paused).
    private var base: StageMS = 0
    private var mark: ContinuousClock.Instant? = ContinuousClock.now
    private var factor: Double

    public init(pace: Pace) {
        self.pace = pace
        self.factor = pace.factor
    }

    /// Changing the pace keeps stage time continuous: what has passed is kept, the rest runs at the new factor.
    public var pace: Pace {
        didSet { rebase(); factor = pace.factor; reschedule() }
    }

    public var now: StageMS {
        guard let mark else { return base }
        return base + Self.ms(ContinuousClock.now - mark) / factor
    }

    public var paused: Bool { mark == nil }

    public func pause() {
        guard mark != nil else { return }
        rebase()
        mark = nil
        driver?.cancel()
        driver = nil
    }

    public func resume() {
        guard mark == nil else { return }
        mark = ContinuousClock.now
        reschedule()
    }

    public func sleep(until t: StageMS) async throws {
        try Task.checkCancellation()
        seq += 1
        let id = seq
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                ledger.blocked += 1
                entries[id] = Entry(at: max(t, now), seq: id, wake: .task(c))
                reschedule()
            }
        } onCancel: {
            Task { @MainActor in self.cancelSleeper(id) }
        }
    }

    @discardableResult public func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> TimerID {
        seq += 1
        entries[seq] = Entry(at: max(t, now), seq: seq, wake: .timer(fire))
        reschedule()
        return TimerID(raw: seq)
    }

    public func cancel(_ id: TimerID) {
        if let e = entries[id.raw], case .timer = e.wake { entries[id.raw] = nil; reschedule() }
    }

    private func cancelSleeper(_ id: Int) {
        guard let e = entries.removeValue(forKey: id), case .task(let c) = e.wake else { return }
        ledger.blocked -= 1
        c.resume(throwing: CancellationError())
        reschedule()
    }

    private func rebase() {
        guard let m = mark else { return }
        let t = ContinuousClock.now
        base += Self.ms(t - m) / factor
        mark = t
    }

    private func reschedule() {
        driver?.cancel()
        driver = nil
        guard mark != nil, let next = entries.values.min(by: { $0.before($1) }) else { return }
        let real = max(0, (next.at - now) * factor)
        driver = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(real * 1_000_000))
            guard !Task.isCancelled else { return }
            self?.fireDue()
        }
    }

    private func fireDue() {
        driver = nil
        while mark != nil, let next = entries.values.min(by: { $0.before($1) }), next.at <= now {
            entries[next.seq] = nil
            switch next.wake {
            case .task(let c):
                ledger.blocked -= 1
                c.resume()
            case .timer(let fire):
                fire()
            }
        }
        reschedule()
    }

    private static func ms(_ d: Duration) -> Double {
        Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
    }
}

/// Virtual time for headless runs (the prototype's): nothing sleeps for real; the runner moves time forward to the
/// next sleeper or timer only when every tracked task is parked (`ledger.quiet`).
public final class VirtualClock: StageClock {
    public private(set) var now: StageMS = 0
    public let ledger = Ledger()
    public let pace: Pace
    private var entries: [Int: Entry] = [:]
    private var seq = 0

    public init(pace: Pace = .normal) { self.pace = pace }

    /// Sleepers and timers waiting on time.
    public var pending: Int { entries.count }

    public func sleep(until t: StageMS) async throws {
        try Task.checkCancellation()
        seq += 1
        let id = seq
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                ledger.blocked += 1
                entries[id] = Entry(at: max(t, now), seq: id, wake: .task(c))
            }
        } onCancel: {
            Task { @MainActor in self.cancelSleeper(id) }
        }
    }

    private func cancelSleeper(_ id: Int) {
        guard let e = entries.removeValue(forKey: id), case .task(let c) = e.wake else { return }
        ledger.blocked -= 1
        c.resume(throwing: CancellationError())
    }

    @discardableResult public func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> TimerID {
        seq += 1
        entries[seq] = Entry(at: max(t, now), seq: seq, wake: .timer(fire))
        return TimerID(raw: seq)
    }

    public func cancel(_ id: TimerID) {
        if let e = entries[id.raw], case .timer = e.wake { entries[id.raw] = nil }
    }

    /// Wake the earliest entry (ties in the order they were made). False when nothing waits on time.
    public func advance() -> Bool {
        guard let next = entries.values.min(by: { $0.before($1) }) else { return false }
        entries[next.seq] = nil
        now = next.at
        switch next.wake {
        case .task(let c):
            ledger.blocked -= 1
            c.resume()
        case .timer(let fire):
            fire()
        }
        return true
    }
}
