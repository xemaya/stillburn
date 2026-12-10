import Foundation

/// Where stage time comes from. Times are script milliseconds: the numbers the JS passes to wait().
@MainActor
public protocol StageClock: AnyObject {
    var now: Double { get }
    func sleep(until t: Double) async throws
    /// Run `fire` at stage time `t`. Used for timed answers and deadlines.
    @discardableResult func schedule(at t: Double, _ fire: @escaping @MainActor () -> Void) -> Int
    func cancelTimer(_ id: Int)
    /// The tasks the stage knows about, for the headless runner. The live clock ignores it.
    var ledger: Ledger { get }
}

/// Counts tracked tasks, and how many of them are parked on something the stage controls
/// (a clock sleep, a prompt, a race). live == blocked means nothing can move until time passes
/// or someone answers. Every waker decrements `blocked` at the moment it resumes a task.
@MainActor
public final class Ledger {
    public var live = 0
    public var blocked = 0
    public var quiet: Bool { live == blocked }
    public init() {}
}

/// The phone's clock, scaled by the pace (1, 0.5 with Reduce Motion, 0.12 for fast walks).
@MainActor
public final class LiveClock: StageClock {
    private let start = ContinuousClock.now
    public let speed: Double
    public let ledger = Ledger()
    private var timers: [Int: Task<Void, Never>] = [:]
    private var seq = 0
    public init(speed: Double = 1) { self.speed = speed }
    public var now: Double {
        let d = ContinuousClock.now - start
        let ms = Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
        return ms / speed
    }
    public func sleep(until t: Double) async throws {
        let ms = max(0, (t - now) * speed)
        try await Task.sleep(for: .milliseconds(ms))
    }
    @discardableResult public func schedule(at t: Double, _ fire: @escaping @MainActor () -> Void) -> Int {
        seq += 1
        let id = seq
        let ms = max(0, (t - now) * speed)
        timers[id] = Task { @MainActor in
            guard (try? await Task.sleep(for: .milliseconds(ms))) != nil else { return }
            self.timers[id] = nil
            fire()
        }
        return id
    }
    public func cancelTimer(_ id: Int) { timers.removeValue(forKey: id)?.cancel() }
}

/// Virtual time for headless runs: nothing sleeps for real; the runner moves time forward to
/// the next sleeper or timer only when every tracked task is parked.
@MainActor
public final class VirtualClock: StageClock {
    public private(set) var now: Double = 0
    public let ledger = Ledger()
    private enum Wake { case task(CheckedContinuation<Void, Error>), timer(@MainActor () -> Void) }
    private struct Entry { let at: Double; let seq: Int; let wake: Wake }
    private var entries: [Int: Entry] = [:]
    private var seq = 0
    public init() {}

    public var pending: Int { entries.count }

    public func sleep(until t: Double) async throws {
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

    @discardableResult public func schedule(at t: Double, _ fire: @escaping @MainActor () -> Void) -> Int {
        seq += 1
        entries[seq] = Entry(at: max(t, now), seq: seq, wake: .timer(fire))
        return seq
    }

    public func cancelTimer(_ id: Int) {
        if let e = entries[id], case .timer = e.wake { entries[id] = nil }
    }

    /// Wake the earliest entry. False when nothing waits on time.
    public func advance() -> Bool {
        guard let next = entries.values.min(by: { ($0.at, $0.seq) < ($1.at, $1.seq) }) else { return false }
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
