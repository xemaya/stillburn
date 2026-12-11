// Petals (fx.js flowers): flowers falling from the sky, as in the sutras when a teaching is given. They do not stay
// on the guardian: those that drift over the card are turned aside and slide off. Over words they start turning
// aside above the line, and past it they drift back to where they were falling, like water closing behind a stone.
//
// Posts: the latest `.flowers(avoid:count:)` starts a fall; `.flowersAvoid(item:)` after it adds an item to part
// around; `.flowersStop` lets the falling ones fade (700 ms) and starts no more. A new screen settles them too
// (fx.js settleFlowers), with or without a `.flowersStop`.
//
// Time as the particle layer (Particles.swift): live it steps by each frame's raw time, capped at 48 ms; under a
// fixed stage time it replays from the fall's start at 60 steps a second, from a seed, so a snapshot is the same
// every run. Drawn with normal blending, over everything, as the web's fx canvas. Reduce Motion: a third as many.

import SwiftUI
import StillburnRules
import StillburnFlow

struct Petals: View {
    let stage: Stage
    let t: StageMS
    let frames: [Int: CGRect]
    @Environment(\.stageTime) private var source
    @Environment(\.access) private var access
    @State private var fall = PetalFall()

    var body: some View {
        if let plan = PetalPlan(stage: stage, t: t) {
            Canvas { ctx, size in
                let boxes = PetalFall.boxes(plan, stage: stage, frames: frames)
                if case .live = source {
                    fall.advance(plan: plan, t: t, factor: stage.clock.pace.factor, size: size, boxes: boxes, few: access.reduceMotion)
                    fall.draw(&ctx)
                } else {
                    let replay = PetalFall()
                    replay.replay(plan: plan, t: t, factor: stage.clock.pace.factor, size: size, boxes: boxes, few: access.reduceMotion)
                    replay.draw(&ctx)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// What the posts say about the fall now: when it began, how many, what it parts around, when it was stopped.
struct PetalPlan: Equatable {
    let serial: Int
    let at: StageMS
    let count: Int
    var avoid: [Int]
    var stopAt: StageMS?

    init?(stage: Stage, t: StageMS) {
        let posts = stage.fx.posted.filter { $0.at <= t }.sorted { $0.serial < $1.serial }
        guard let start = posts.lastIndex(where: { if case .flowers = $0.fx { return true }; return false }),
              case .flowers(let avoid, let count) = posts[start].fx else { return nil }
        serial = posts[start].serial
        at = posts[start].at
        self.count = count
        self.avoid = avoid
        for p in posts[(start + 1)...] {
            switch p.fx {
            case .flowersAvoid(let i): self.avoid.append(i)
            case .flowersStop: if stopAt == nil { stopAt = p.at }
            default: break
            }
        }
        // Flowers belong to the screen they fell on: a screen entered since settles them (ui.js screen() ->
        // fx.js settleFlowers), whether or not the flow said so.
        if let next = stage.screens.map(\.enteredAt).filter({ $0 > at && $0 <= t }).min() {
            stopAt = min(stopAt ?? next, next)
        }
        // Long gone: 9 s of starts, then at most ~25 s to fall the screen; stopped ones fade in 0.7 s.
        if let s = stopAt, t - s > 1000 { return nil }
    }
}

/// The petals in flight; a class so a live fall keeps its state across frames without redrawing the view.
final class PetalFall {
    struct Box { let r: CGRect; let lead: Double }
    struct Petal {
        var x, y, delay, vy, sway, sw, rot, vr, size, a: Double
        var c: Int
        var push = 0.0, off = 0.0, words = false, below = 0.0, life = 0.0, dying = 0.0, over = false
    }

    private(set) var petals: [Petal] = []
    private var serial = -1
    private var lastT: StageMS?
    private var stopped = false

    /// A card is its frame; words part from above, by up to 140 pt (half their width).
    static func boxes(_ plan: PetalPlan, stage: Stage, frames: [Int: CGRect]) -> [Box] {
        var ids = plan.avoid
        if ids.isEmpty {
            // Whichever card is on screen now.
            ids = frames.keys.filter { id in
                guard let item = stage.item(id) else { return false }
                switch item.content { case .plate, .homeCard: return true; default: return false }
            }
        }
        return ids.compactMap { id -> Box? in
            guard let r = frames[id], r.width > 0, r.height > 0 else { return nil }
            var card = false
            if let item = stage.item(id) {
                switch item.content { case .plate, .homeCard: card = true; default: break }
            }
            return Box(r: r, lead: card ? 0 : min(140, r.width * 0.5))
        }
    }

    func advance(plan: PetalPlan, t: StageMS, factor: Double, size: CGSize, boxes: [Box], few: Bool) {
        if plan.serial != serial { start(plan, size: size, few: few); lastT = plan.at }
        if let s = plan.stopAt, s <= t, !stopped { stop() }
        let dt = min(48, max(0, (t - (lastT ?? t)) * factor))
        lastT = t
        step(dt, size: size, boxes: boxes)
    }

    func replay(plan: PetalPlan, t: StageMS, factor: Double, size: CGSize, boxes: [Box], few: Bool) {
        start(plan, size: size, few: few)
        var now = plan.at
        let h = 1000.0 / 60
        while now < t {
            let next = min(t, now + h / factor)
            if let s = plan.stopAt, s <= next, !stopped { stop() }
            step((next - now) * factor, size: size, boxes: boxes)
            now = next
        }
    }

    private func start(_ plan: PetalPlan, size: CGSize, few: Bool) {
        serial = plan.serial
        stopped = false
        var rng = SeededRandom(seed: SeededRandom.mix(0x9E7A_1500_F10E_2026, plan.serial))
        let n = few ? Int((Double(plan.count) / 3).rounded()) : plan.count
        let ms = 9000.0
        petals = (0..<n).map { i in
            Petal(x: rng.unit() * size.width, y: -12 - rng.unit() * 60, delay: rng.unit() * ms * 0.3,
                  vy: 0.045 + rng.unit() * 0.035, sway: rng.unit() * 6.28, sw: 0.6 + rng.unit() * 0.9,
                  rot: rng.unit() * 6.28, vr: (rng.unit() - 0.5) * 0.004, size: 2.6 + rng.unit() * 3,
                  a: 0.5 + rng.unit() * 0.4, c: i % Palette.petals.count)
        }
    }

    private func stop() {
        stopped = true
        for i in petals.indices where petals[i].dying == 0 { petals[i].dying = 700 }
    }

    private func step(_ dt: Double, size: CGSize, boxes: [Box]) {
        guard dt > 0 else { return }
        var kept: [Petal] = []
        kept.reserveCapacity(petals.count)
        for var p in petals {
            p.life += dt
            if p.dying > 0 {
                p.dying -= dt
                if p.dying <= 0 || p.life < p.delay { continue }
            }
            if p.life < p.delay { kept.append(p); continue }
            p.sway += dt * 0.0015 * p.sw
            var turning = false
            p.over = false
            for b in boxes {
                let r = b.r
                if p.x > r.minX - 6 && p.x < r.maxX + 6 && p.y > r.minY - 10 - b.lead && p.y < r.maxY {
                    turning = true
                    p.over = p.y > r.minY - 10
                    if b.lead > 0 { p.words = true; p.below = r.maxY }
                    let side: Double = p.x < r.midX ? -1 : 1
                    p.push += side * dt * 0.00012
                    break
                }
            }
            if !turning && p.words && p.y > p.below {
                p.push = 0
                let back = p.off * min(1, dt * 0.0016)
                p.x -= back
                p.off -= back
                if abs(p.off) < 1 { p.words = false; p.off = 0 }
            } else {
                p.push *= turning ? 1 : 0.992
            }
            p.off += p.push * dt
            p.x += (sin(p.sway) * 0.028 + p.push) * dt
            p.y += p.vy * dt
            p.rot += p.vr * dt
            if p.y > size.height + 16 || p.x < -30 || p.x > size.width + 30 { continue }
            kept.append(p)
        }
        petals = kept
    }

    func draw(_ ctx: inout GraphicsContext) {
        for p in petals where p.life >= p.delay {
            let s = p.size
            let fade = p.dying > 0 ? max(0, p.dying / 700) : 1
            var c = ctx
            c.translateBy(x: p.x, y: p.y)
            c.rotate(by: .radians(p.rot))
            c.scaleBy(x: 1, y: 0.45 + 0.55 * abs(sin(p.rot * 1.7)))
            c.opacity = p.a * (p.over ? 0.5 : 1) * fade
            var path = Path()
            path.move(to: CGPoint(x: 0, y: -s))
            path.addQuadCurve(to: CGPoint(x: 0, y: s), control: CGPoint(x: s * 0.95, y: 0))
            path.addQuadCurve(to: CGPoint(x: 0, y: -s), control: CGPoint(x: -s * 0.95, y: 0))
            c.fill(path, with: .color(Palette.petals[p.c]))
        }
    }
}
