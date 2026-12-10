import Foundation

/// Drives a script headlessly: virtual time, answers from a policy, a transcript.
/// It moves time only when every tracked task is parked (ledger quiet).
@MainActor
public final class ScriptedRun {
    public let stage: Stage
    public let clock: VirtualClock
    /// Values for choose() prompts, in order. Taps are answered once the hint shows (patient reader).
    public var choices: [String]
    /// Called just before a prompt is answered, at the moment of answering: snapshots hook in here.
    public var checkpoint: (@MainActor (Prompt) -> Void)?

    public enum Outcome: Equatable { case finished, parked, failed(String), stuck(String) }

    public init(choices: [String] = []) {
        let clock = VirtualClock()
        self.clock = clock
        self.stage = Stage(clock: clock)
        self.choices = choices
        stage.onPrompt = { [unowned self] p in self.plan(p) }
    }

    private func plan(_ p: Prompt) {
        let reply: Reply
        let at: Double
        switch p.ask {
        case .tap(_, let delay):
            if delay == .infinity { return }                       // park()
            reply = .tap; at = max(p.armAt, p.at + delay + 900)
        case .choose(_, let values):
            guard !choices.isEmpty else { return }
            let v = choices.removeFirst()
            precondition(values.contains(v), "policy chose \(v), offered \(values)")
            reply = .value(v); at = p.at + 1200
        }
        clock.schedule(at: at) { [unowned self] in
            self.checkpoint?(p)
            self.stage.answer(p.id, reply)
        }
    }

    private var main: Spawned<Void>?

    /// Kill the app mid-step: cancel the script and let it unwind.
    public func kill() async -> Outcome {
        main?.task?.cancel()
        while main?.result == nil { await Task.yield() }
        if case .failure(let e)? = main?.result, e is CancellationError { return .failed("cancelled") }
        return .finished
    }

    public func run(_ body: @escaping @MainActor () async throws -> Void) async -> Outcome {
        let main = stage.spawn(body)
        self.main = main
        var spins = 0
        while true {
            if let r = main.result {
                if case .failure(let e) = r { return .failed(String(describing: e)) }
                return .finished
            }
            if clock.ledger.quiet {
                spins = 0
                if clock.advance() { continue }
                if stage.prompts.contains(where: { if case .tap(_, let d) = $0.ask { return d == .infinity } else { return false } }) { return .parked }
                return .stuck("quiet with nothing to wake; prompts: \(stage.prompts.map(\.ask))")
            }
            spins += 1
            await Task.yield()
            if spins > 10_000 { try? await Task.sleep(for: .milliseconds(1)) }   // real I/O in flight
        }
    }
}
