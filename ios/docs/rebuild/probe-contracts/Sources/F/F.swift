import Foundation
import Observation
import R
import W
public typealias StageMS = Double
public protocol Haptics: AnyObject { func play(_ k: Int) }
public final class SilentHaptics: Haptics { public init() {}; public func play(_ k: Int) {} }
public protocol Purchases: AnyObject {
    var canMakePayments: Bool { get }
    func offers() async throws -> [String]
    func updates() -> AsyncStream<Int>
}
public protocol StageClock: AnyObject {
    var now: StageMS { get }
    @discardableResult func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> Int
}
public final class VirtualClock: StageClock {
    public private(set) var now: StageMS = 0
    private var timers: [(StageMS, () -> Void)] = []
    public init() {}
    public func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> Int { timers.append((t, fire)); return timers.count }
    public func advance() -> Bool { guard let i = timers.indices.min(by: { timers[$0].0 < timers[$1].0 }) else { return false }
        let (t, f) = timers.remove(at: i); now = t; f(); return true }
}
@Observable public final class Stage {
    @ObservationIgnored public let clock: StageClock
    public private(set) var lines: [String] = []
    public internal(set) var sheet: SheetState?
    public init(clock: StageClock) { self.clock = clock }
    public func log(_ s: String) { lines.append(s) }
}
@Observable public final class SheetState { public let kind: String; public init(kind: String) { self.kind = kind } }
public enum LifecyclePhase: Sendable { case active, inactive, background }
public final class Flow {
    public let stage: Stage; public let api: StillburnAPI
    public var requestRestart: (() -> Void)?
    public init(stage: Stage, api: StillburnAPI) { self.stage = stage; self.api = api }
    public func background(_ label: String, _ body: @escaping () async -> Void) { Task { await body() } }
    /// Shielded from the run task's cancellation.
    public func commit<T: Sendable>(_ label: String, _ body: @escaping @Sendable () async throws -> T) async throws -> T {
        try await Task { try await body() }.value
    }
    public func boot() async throws { stage.log("boot"); _ = try await api.me() }
}
public final class FlowHost {
    public private(set) var stage: Stage
    public private(set) var covered = false
    private var run: Task<Void, Never>?
    private let api: StillburnAPI
    public init(api: StillburnAPI, clock: StageClock) { self.api = api; stage = Stage(clock: clock) }
    public func start() { let flow = Flow(stage: stage, api: api); flow.requestRestart = { [weak self] in Task { await self?.restart() } }
        run = Task { do { try await flow.boot() } catch { } } }
    public func restart() async { run?.cancel(); await run?.value; start() }
    public func scene(_ p: LifecyclePhase) { covered = (p != .active) }
}
#if DEBUG
public struct TimeTravel: Sendable, Equatable { public var days: Int; public init(days: Int) { self.days = days } }
#endif
public func probeDebugFlag() -> String {
    #if DEBUG
    return "DEBUG \(TimeTravel(days: 1).days)"
    #else
    return "RELEASE"
    #endif
}
// Names the architecture uses that Foundation or StoreKit also export.
public struct Progress: Equatable, Sendable { public var value: Double; public var at: StageMS; public init(value: Double, at: StageMS) { self.value = value; self.at = at } }
public protocol Storefront: AnyObject { func country() async -> String? }
public struct NeverReferencedProbe: Sendable { public var n = 0; public init() {}; public func twice() -> Int { n * 2 } }
