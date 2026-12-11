// The flow context the ported scripts run in (architecture.md 3.10). Each script file in Scripts/ is
// `extension Flow`, one per JS module, with the JS function names. `boot()` (main.js) is in Scripts/Boot.swift (a
// file named main.swift, in any letter case, makes SwiftPM build the target as an executable) and `openKeeping()`
// (keeping.js) in Scripts/Keeping.swift, both B's.

import Foundation
import StillburnRules
import StillburnWire

public final class Flow {
    public let stage: Stage
    public let s: Services
    /// The launch flags: `-reset`, `-invite`, `-fast` (S0 exposes them; main.js reads its URL the same way).
    public let flags: FlowFlags
    /// The api.js cache.
    public var me: MeResponse?
    /// The web's `location.replace` / reload: set by FlowHost. Erase everything and the error screen call it (R5, R6).
    public var requestRestart: () -> Void = {}

    public init(stage: Stage, services: Services, flags: FlowFlags) {
        self.stage = stage
        self.s = services
        self.flags = flags
    }

    // native: notice-version
    /// ai.on && consent granted && server notice version == AI_NOTICE.version && (DEBUG || provider non-empty).
    public var aiAllowed: Bool {
        guard let me, me.aiAllowed, me.ai.version == AI_NOTICE.version else { return false }
        #if DEBUG
        return true
        #else
        return !(me.ai.provider ?? "").isEmpty
        #endif
    }

    // native: notice-version
    /// Only when the versions match.
    public var noticeDue: Bool {
        guard let me, me.ai.version == AI_NOTICE.version else { return false }
        return me.noticeDue
    }

    /// Fire-and-forget (events, profile): ledger-tracked, logged at call time like the JS fetch.
    public func background(_ label: String, _ body: @escaping () async -> Void) {
        _ = stage.spawn { await body() }
    }

    /// Server-then-phone steps that must not be split by a restart: runs shielded from cancellation, tracked.
    /// The body runs as its own tracked task, so cancelling the caller does not cancel it; the caller waits for it
    /// (counted as parked on the stage) even when cancelled, and throws its error, if any, afterwards.
    public func commit<T: Sendable>(_ label: String, _ body: @escaping () async throws -> T) async throws -> T {
        let task = stage.spawn(body)
        let result: Result<T, Error> = await stage.outcome(of: task)
        return try result.get()
    }

    /// `background { await s.api.record(e) }` and its transcript line: `event <name> <k=v …>`, props sorted by key.
    public func event(_ e: FunnelEvent) {
        let r = e.request
        let props = (r.props ?? [:]).sorted { $0.key < $1.key }.map { $0.key + "=" + Self.word($0.value) }
        stage.log((["event", r.name] + props).joined(separator: " "))
        let api = s.api
        background("event " + r.name) { await api.record(e) }
    }

    static func word(_ v: EventValue) -> String {
        switch v {
        case .int(let i): return String(i)
        case .bool(let b): return b ? "true" : "false"
        case .word(let w): return w
        }
    }
}

// MARK: - Forwarding primitives, so ports read like the JS

extension Flow {
    public func screen(_ kind: ScreenKind = .centred, _ tags: ScreenTag...) async throws -> Screen {
        try await stage.screen(kind, tags: tags)
    }

    @discardableResult public func say(_ r: Region, _ text: String, style: Voice = .voice, stagger: StageMS = 1000,
                                       before: Item? = nil) -> Line {
        stage.say(r, text, style: style, stagger: stagger, before: before)
    }

    @discardableResult public func add(_ r: Region, _ c: Content, before: Item? = nil, fades: Bool = false) -> Item {
        stage.add(r, c, before: before, fades: fades)
    }
    @discardableResult public func replace(_ old: Item, with c: Content) -> Item { stage.replace(old, with: c) }
    public func update(_ i: Item, to c: Content) { stage.update(i, to: c) }
    public func set(_ i: Item?, _ f: Flag, logged: Bool = true) { stage.set(i, f, logged: logged) }
    public func unset(_ i: Item?, _ f: Flag) { stage.unset(i, f) }
    public func vanish(_ items: Item?..., ms: StageMS = 600) async throws { try await stage.vanish(items, ms: ms) }
    public func remove(_ items: Item?...) { stage.remove(items) }
    @discardableResult public func hint(_ r: Region, _ text: String, delay: StageMS = 2200) -> Item { stage.hint(r, text, delay: delay) }
    public func holdHint(_ r: Region, _ text: String, delay: StageMS) -> HoldHint { stage.holdHint(r, text, delay: delay) }
    public func wait(_ ms: StageMS) async throws { try await stage.wait(ms) }
    public func tap(_ r: Region, text: String = INLINE.tapToGoOn, delay: StageMS = 2400) async throws {
        try await stage.tap(r, text: text, delay: delay)
    }
    public func choose<V: Sendable>(_ options: [(ButtonRef, V)]) async throws -> V { try await stage.choose(options) }
    public func clicked(_ b: ButtonRef) async throws { try await stage.clicked(b) }
    public func hold(_ target: Item, ms: Double, accumulate: Bool = false, hint: HoldHint? = nil, onDown: (() -> Void)? = nil,
                     onUp: (() -> Void)? = nil, onProgress: ((Double) -> Void)? = nil) async throws {
        try await stage.hold(target, ms: ms, accumulate: accumulate, hint: hint, onDown: onDown, onUp: onUp, onProgress: onProgress)
    }
    public func ask(_ a: Ask, onEvent: ((GestureEvent) -> Void)? = nil) async throws -> Reply { try await stage.ask(a, onEvent: onEvent) }
    public func animate(_ i: Item, _ m: Motion, ms: StageMS) async throws { try await stage.animate(i, m, ms: ms) }
    public func park() async throws -> Never { try await stage.park() }
    public func spawn<T: Sendable>(_ body: @escaping () async throws -> T) -> Spawned<T> { stage.spawn(body) }
    public func value<T: Sendable>(of s: Spawned<T>, within d: Deadline) async throws -> T? { try await stage.value(of: s, within: d) }
    public func first(_ a: Spawned<Void>, _ b: Spawned<Void>) async throws { try await stage.first(a, b) }
}
