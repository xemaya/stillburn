// The answer rules of the walks (architecture.md 5.1, 3.13), the same as ios/tools/walk/policy/*.mjs.
// S0: the dispatch, and tap, choose, clicked and text. B: every gesture, in WalkPolicy+Gestures.swift.
// An answer is a list of timed steps (S0 review SF1, B5): the gesture's events (press, release, progress, a pick),
// then the reply. The runner schedules each one, so the script's handlers run at the web's times. `buy` is not here:
// the runner answers it through the purchases service (S0 review C2).

import Foundation
import StillburnRules
import StillburnFlow

nonisolated public enum WalkPolicyError: Error, Equatable, CustomStringConvertible {
    /// The walk's next answer is not for this kind of prompt.
    case mismatch(expected: String, prompt: String)
    /// A `choose` value no button offers.
    case notOffered(String, offered: [String])
    /// A `clicked` answer naming another button.
    case otherButton(String, button: String)
    /// A gesture whose policy is not written yet (B).
    case notPorted(String)
    /// A gesture's steps that do not end in exactly one reply, or go back in time.
    case badSteps(String)

    public var description: String {
        switch self {
        case .mismatch(let e, let p): return "expected \(e), prompt was \(p)"
        case .notOffered(let v, let offered): return "choose \(v): offered \(offered.joined(separator: ", "))"
        case .otherButton(let v, let b): return "clicked \(v): the button is \(b)"
        case .notPorted(let k): return "no walk policy for \(k) yet (WalkPolicy+Gestures.swift, stream B)"
        case .badSteps(let k): return "the \(k) policy's steps must be in time order and end in one reply"
        }
    }
}

/// One timed step of an answer: an event during the gesture (`Stage.press`), or the reply that ends the prompt.
nonisolated public struct WalkStep: Equatable, Sendable {
    nonisolated public enum What: Equatable, Sendable {
        case event(GestureEvent)
        case reply(Reply)
    }
    public let at: StageMS
    public let what: What
    public init(at: StageMS, _ what: What) { self.at = at; self.what = what }
    public static func event(_ e: GestureEvent, at t: StageMS) -> WalkStep { WalkStep(at: t, .event(e)) }
    public static func reply(_ r: Reply, at t: StageMS) -> WalkStep { WalkStep(at: t, .reply(r)) }
}

public enum WalkPolicy {
    /// The steps that answer `p` (the dwell rules of 5.1): zero or more events, then exactly one reply, in time order.
    public static func steps(_ p: Prompt, answer: WalkAnswer, stage: Stage) throws -> [WalkStep] {
        guard answer.kind == p.ask.kind else { throw WalkPolicyError.mismatch(expected: answer.kind, prompt: p.ask.kind) }
        let steps: [WalkStep]
        switch (p.ask, answer) {
        case (.tap(_, let delay), .tap):
            // max(arm time, posted + delay + 900): she waits for the hint, then reads it.
            steps = [.reply(.tap, at: max(p.armAt, p.at + delay + 900))]
        case (.choose, .choose(let v)):
            steps = [.reply(.index(try index(of: v, in: p)), at: p.at + 1200)]
        case (.clicked(_, let label), .clicked(let v)):
            guard v.isEmpty || v == label else { throw WalkPolicyError.otherButton(v, button: label) }
            steps = [.reply(.done, at: p.at + 1200)]
        case (.field, .text(let s)):
            steps = [.reply(.text(s), at: p.at + 1500)]
        default:
            steps = try gesture(p, answer: answer, stage: stage)
        }
        try check(steps, kind: p.ask.kind)
        return steps
    }

    /// The reply alone and when it is given: the last of `steps` (kept for callers that need only the reply).
    public static func plan(_ p: Prompt, answer: WalkAnswer, stage: Stage) throws -> (Reply, at: StageMS) {
        let all = try steps(p, answer: answer, stage: stage)
        guard let last = all.last, case .reply(let r) = last.what else { throw WalkPolicyError.badSteps(p.ask.kind) }
        return (r, last.at)
    }

    /// A `choose` answer names the value the script passes to `choose()` (a JS key such as `love`), or `#<index>`.
    static func index(of v: String, in p: Prompt) throws -> Int {
        let count = max(p.values.count, p.buttons.count)
        if v.hasPrefix("#"), let i = Int(v.dropFirst()), (0..<count).contains(i) { return i }
        if let i = p.values.firstIndex(of: v) { return i }
        throw WalkPolicyError.notOffered(v, offered: p.values)
    }

    private static func check(_ steps: [WalkStep], kind: String) throws {
        let replies = steps.filter { if case .reply = $0.what { return true } else { return false } }
        guard replies.count == 1, case .reply = steps.last?.what,
              zip(steps, steps.dropFirst()).allSatisfy({ $0.at <= $1.at }) else { throw WalkPolicyError.badSteps(kind) }
    }
}
