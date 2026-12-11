// LightsView (E; architecture.md 3.12, map-look 3.15): the call-back: a 220 pt area with a small orb, and the lights
// scattered across the screen (fx.js scattered, posted as `.scattered(item:)`). She holds, adding up; the lights drift
// in while held; the orb grows with the share of them home. Drawn here, not in the particle layer: only this view
// knows when her finger is down.
//
// What it reads: the latest `.scattered` post on it (when and from what seed the lights scatter); the item's progress
// (the share home: live it is sent from here; a snapshot pulls the lights in until that share is home); the `callBack`
// flare posted on it, or `done` (the orb grows to 2.8, and stays there once the queue lets the flare go). Answers
// `gather` with `.done` once the hold is complete or every light is home.

import SwiftUI
import StillburnFlow

struct LightsView: View, GestureScene {
    static let gestures = ["gather"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics
    @Environment(\.stageTime) private var source
    @State private var field = LightField()
    /// When the orb went to 2.8, once seen.
    @State private var end = EndMemory()
    @State private var hold: HoldTracker?
    @State private var prompt: PromptID?
    @State private var ticker: Task<Void, Never>?

    var body: some View {
        let reach = CallbackAct.reach(metrics)
        let side = 2 * (90 + reach + 20)
        var n = 70
        if case .lights(let count) = item.content { n = count }
        let post = CallbackAct.scattered(stage: stage, item: item, t: t)
        let factor = stage.clock.pace.factor
        let pulling = hold?.down == true || stage.clock.pace.holdsAreTaps || (hold != nil && open == nil)
        let live: Bool = { if case .live = source { return true } else { return false } }()
        if let e = CallbackAct.ended(stage: stage, item: item) { end.at = e }
        let remembered = end.at
        return ZStack {}
            .frame(width: CallbackAct.side, height: CallbackAct.side)
            .overlay {
                Canvas { ctx, size in
                    let c = CGPoint(x: size.width / 2, y: size.height / 2)
                    let lights: LightField
                    if live {
                        field.advance(post: post, n: n, reach: reach, t: t, factor: factor, pulling: pulling)
                        lights = field
                    } else if let post {
                        lights = LightField.replay(post: post, n: n, reach: reach, t: t, factor: factor,
                                                   share: item.progress?.value ?? 0)
                    } else {
                        lights = LightField()
                    }
                    var glow = ctx
                    glow.blendMode = .plusLighter
                    lights.draw(&glow, centre: c)
                    let share = live ? lights.share : (item.progress?.value ?? 0)
                    OrbLook.draw(&ctx, at: c, scale: CallbackAct.coreScale(stage: stage, item: item, t: t, share: share,
                                                                           remembered: remembered),
                                 fill: .lit, opacity: 1)
                }
                .frame(width: side, height: side)
                .allowsHitTesting(false)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in down() }
                    .onEnded { _ in up() },
                including: open == nil ? .subviews : .all)
            .gestureAccess(stage: stage, item: item, t: t)
    }

    private var open: Prompt? {
        guard let p = stage.prompt(for: item), case .gather = p.ask, stage.clock.now >= p.armAt else { return nil }
        return p
    }

    private func down() {
        guard let p = open, case .gather(_, let ms) = p.ask else { return }
        if prompt != p.id {
            hold = HoldTracker(ms: ms, accumulate: true)
            prompt = p.id
        }
        guard var h = hold, !h.complete, !h.down else { return }
        stage.press(p.id, .down)
        if stage.clock.pace.holdsAreTaps {
            h.finishOnPress(at: RawClock.ms)
            hold = h
            stage.answer(p.id, .done)
            return
        }
        h.press(at: RawClock.ms)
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
        guard var h = hold, let id = prompt else { return }
        h.tick(at: RawClock.ms)
        hold = h
        stage.press(id, .progress(field.share))
        if h.complete || field.share >= 1 {
            ticker?.cancel()
            stage.answer(id, .done)
        }
    }

    private func up() {
        guard var h = hold, h.down, let id = prompt else { return }
        ticker?.cancel()
        h.release(at: RawClock.ms)
        hold = h
        stage.press(id, .up)
    }
}

/// A time once seen (a class: written while drawing, never observed).
final class EndMemory {
    var at: StageMS?
}
