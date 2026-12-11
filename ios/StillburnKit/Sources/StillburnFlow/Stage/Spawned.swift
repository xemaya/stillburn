// A tracked concurrent task (architecture.md 3.8): the request that runs while the sky turns.
// Made by `Stage.spawn`; read with `Stage.value(of:within:)` or `Stage.first(_:_:)`.

import Foundation

public final class Spawned<T: Sendable> {
    public private(set) var result: Result<T, Error>?
    var task: Task<Void, Never>?
    private var waiters: [(Result<T, Error>) -> Void] = []

    init() {}

    // Swift 6.3.3's optimizer crashes inlining this class's implicit deinit (EarlyPerfInliner) in a Release build;
    // an explicit one kept out of inlining builds.
    @inline(never) deinit {}

    public func cancel() { task?.cancel() }

    func finish(_ r: Result<T, Error>) {
        result = r
        let w = waiters
        waiters = []
        for f in w { f(r) }
    }

    func whenDone(_ f: @escaping (Result<T, Error>) -> Void) {
        if let result { f(result) } else { waiters.append(f) }
    }

    /// For drivers (FlowHost, the walk runner): waits until the task has finished. Scripts never call it.
    func finished() async {
        await task?.value
    }
}
