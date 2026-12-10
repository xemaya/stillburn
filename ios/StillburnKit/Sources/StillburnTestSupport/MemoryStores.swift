// Stores in memory, for walks and tests (architecture.md 3.13).

import Foundation
import StillburnFlow

public final class MemoryPhoneStore: PhoneStore {
    private var state: PhoneState
    public init(_ s: PhoneState = .init()) { state = s }
    public func get() -> PhoneState { state }
    public func set(_ patch: (inout PhoneState) -> Void) { patch(&state) }
    public func clear() { state = PhoneState() }
}

public final class MemoryOutboxStore: OutboxStore {
    private var records: [OutboxRecord] = []
    public init() {}
    public func load() -> [OutboxRecord] { records }
    public func save(_ records: [OutboxRecord]) { self.records = records }
}

/// The walk runner's view of the phone store: every change is a `store <keys>` transcript line (5.4), the changed
/// top-level keys in PhoneState order; `clear()` is `store clear`. The web oracle logs its localStorage writes the
/// same way.
final class LoggedPhoneStore: PhoneStore {
    let inner: PhoneStore
    weak var stage: Stage?

    init(_ inner: PhoneStore) { self.inner = inner }

    func get() -> PhoneState { inner.get() }

    func set(_ patch: (inout PhoneState) -> Void) {
        let before = inner.get()
        inner.set(patch)
        let keys = Self.changed(before, inner.get())
        if !keys.isEmpty { stage?.log("store " + keys.joined(separator: " ")) }
    }

    func clear() {
        inner.clear()
        stage?.log("store clear")
    }

    static func changed(_ a: PhoneState, _ b: PhoneState) -> [String] {
        var keys: [String] = []
        if a.v != b.v { keys.append("v") }
        if a.warm != b.warm { keys.append("warm") }
        if a.chart != b.chart { keys.append("chart") }
        if a.invited != b.invited { keys.append("invited") }
        if a.lamp != b.lamp { keys.append("lamp") }
        if a.past != b.past { keys.append("past") }
        return keys
    }
}
