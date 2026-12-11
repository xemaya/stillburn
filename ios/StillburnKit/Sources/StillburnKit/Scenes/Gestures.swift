// What every gesture view shares (E; architecture.md 3.12): the raw clock gestures run on, the hold, and the
// accessibility action that answers a gesture without making it (hold-a11y, A11yReplies).
//
// Views call only `stage.press` (the gesture's events: down, up, progress, a pick) and `stage.answer` (its reply).
// Holds, the ring, the breath and the wipe run on raw time (performance.now() on the web), never stage time.

import SwiftUI
import StillburnRules
import StillburnFlow

/// Raw milliseconds, as performance.now() counts them.
enum RawClock {
    private static let origin = ContinuousClock.now

    static var ms: Double {
        let d = ContinuousClock.now - origin
        return Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
    }
}

/// A view that answers gestures; A11yTests checks every gesture kind has one (hold-a11y).
protocol GestureScene {
    /// The `Ask.kind`s it answers.
    static var gestures: [String] { get }
}

/// The accessibility action of a gesture view: the reply the gesture would send (A11yReplies), sent at once.
enum A11yAction {
    /// Answers the open prompt on `item`; false when none is open or the prompt has its own controls.
    @discardableResult
    static func perform(stage: Stage, item: Item, t: StageMS, releaseDeg: Double = 0) -> Bool {
        guard let p = stage.prompt(for: item), t >= p.armAt,
              let reply = A11yReplies.reply(for: p.ask, at: t, releaseDeg: releaseDeg) else { return false }
        stage.answer(p.id, reply)
        return true
    }

    /// The name of the action open on `item` now, if any.
    static func name(stage: Stage, item: Item) -> String? {
        guard let p = stage.prompt(for: item) else { return nil }
        return A11yReplies.actionName(for: p.ask, on: item.content)
    }
}

struct GestureAccess: ViewModifier {
    let stage: Stage
    let item: Item
    let t: StageMS
    var releaseDeg: Double = 0

    func body(content: Self.Content) -> some View {
        let prompt = stage.prompt(for: item)
        let label = A11yReplies.label(for: item.content, ask: prompt?.ask) ?? ""
        if let name = A11yAction.name(stage: stage, item: item) {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(named: Text(verbatim: name)) {
                    A11yAction.perform(stage: stage, item: item, t: stage.clock.now, releaseDeg: releaseDeg)
                }
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
        }
    }
}

extension View {
    /// The thing's label, and while a gesture waits on it, the action that answers it.
    func gestureAccess(stage: Stage, item: Item, t: StageMS, releaseDeg: Double = 0) -> some View {
        modifier(GestureAccess(stage: stage, item: item, t: t, releaseDeg: releaseDeg))
    }

    /// Press and hold for an open `hold` prompt on `item` (ui.js hold).
    func holdGesture(stage: Stage, item: Item) -> some View {
        modifier(HoldGesture(stage: stage, item: item))
    }
}

/// ui.js hold(): press, frames every 16 ms while held, release. The progress goes to the stage as `.progress` events
/// (the item's progress, unlogged); a plain hold let go early starts again (the stage's handler puts it back to 0).
/// The reply is the press lengths, at the frame where the hold is done. With the pace's holdsAreTaps (?fast) the press
/// is the whole hold.
struct HoldGesture: ViewModifier {
    let stage: Stage
    let item: Item
    @State private var hold: HoldTracker?
    @State private var prompt: PromptID?
    @State private var ticker: Task<Void, Never>?

    func body(content: Self.Content) -> some View {
        var open = false
        if let p = stage.prompt(for: item), case .hold = p.ask { open = true }
        return content
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in if hold?.down != true { press() } }
                    .onEnded { _ in release() },
                including: open ? .all : .subviews)
    }

    private func press() {
        guard let p = stage.prompt(for: item), case .hold(_, let ms, let accumulate) = p.ask, stage.clock.now >= p.armAt
        else { return }
        if prompt != p.id {
            hold = HoldTracker(ms: ms, accumulate: accumulate)
            prompt = p.id
        }
        guard var h = hold, !h.complete else { return }
        let now = RawClock.ms
        stage.press(p.id, .down)
        if stage.clock.pace.holdsAreTaps {
            h.finishOnPress(at: now)
            hold = h
            stage.answer(p.id, .held(h.presses))
            return
        }
        h.press(at: now)
        hold = h
        ticker?.cancel()
        ticker = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
                tick()
            }
        }
    }

    private func tick() {
        guard var h = hold, h.down, let id = prompt else {
            ticker?.cancel()
            return
        }
        let p = h.tick(at: RawClock.ms)
        hold = h
        if h.complete {
            ticker?.cancel()
            stage.answer(id, .held(h.presses))
        } else {
            stage.press(id, .progress(p))
        }
    }

    private func release() {
        guard var h = hold, h.down, let id = prompt else { return }
        ticker?.cancel()
        h.release(at: RawClock.ms)
        hold = h
        stage.press(id, .up)
    }
}
