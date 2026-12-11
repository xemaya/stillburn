// The call-back (E; clearing.js callback, fx.js scattered, map-look 3.15 and 4.5): 70 lights scattered 90 pt to
// 90 pt + 45 % of the screen's longer side from a small orb (.6). She holds, adding up, 4.2 s (half on a later
// night), or until every light is home: while held each light moves toward the centre at min(d, .05 dt + .0028 d dt)
// and is home within 6 pt; the orb grows to .6 + 2.2 x the share home; at the end the rest are pulled in (up to 1.5 s),
// the orb goes to 2.8 and a flare (r 70) marks it.
//
// LightField is the web's scattered() as a model: placed from a seed, stepped by raw ms (capped at 48 live).

import SwiftUI
import StillburnFlow

enum CallbackAct {
    static let hold = 4200.0
    static let side = 220.0
    static let count = 70
    static let seed: UInt64 = 0xCA11_BAC4

    /// How far past 90 pt the lights may scatter: 45 % of the screen's longer side.
    static func reach(_ m: Metrics) -> Double { max(m.width, m.height) * 0.45 }

    /// The latest scattered post on the item, by `t`.
    static func scattered(stage: Stage, item: Item, t: StageMS) -> FXPost? {
        stage.fx.posted.last { post in
            if case .scattered(let i) = post.fx { return i == item.id && post.at <= t }
            return false
        }
    }

    /// When the orb went to 2.8: the `callBack` flare posted on it, which the web lights as it sets the orb to 2.8 (a
    /// style, so the oracle writes no class for it), or `done`; the earlier of the two.
    static func ended(stage: Stage, item: Item) -> StageMS? {
        var end = item.flags[.done]
        for post in stage.fx.posted {
            if case .flare(let i, .callBack, _, _) = post.fx, i == item.id { end = min(end ?? post.at, post.at) }
        }
        return end
    }

    /// The orb's scale: .6 + 2.2 x the share home (clearing.js, every 120 ms, .3 s ease), 2.8 once it has ended.
    /// `remembered`: when the view saw it end, for once the queue has let the flare go (it lives 1.1 s; the act runs
    /// 1.2 s after it).
    static func coreScale(stage: Stage, item: Item, t: StageMS, share: Double, remembered: StageMS? = nil) -> Double {
        let s = 0.6 + 2.2 * min(1, max(0, share))
        guard let end = ended(stage: stage, item: item) ?? remembered, end <= t else { return s }
        return s + (2.8 - s) * Ease.css(Since.k(t, from: end, ms: 300))
    }
}

/// fx.js scattered(): the lights, about the centre (0, 0).
final class LightField {
    struct Light: Equatable {
        var x: Double
        var y: Double
        var vx: Double
        var vy: Double
        var r: Double
        var a: Double
        var ph: Double
        var home = false
    }

    private(set) var lights: [Light] = []
    private(set) var serial = 0
    var pulling = false
    private var lastT: StageMS?

    var home: Int { lights.reduce(0) { $0 + ($1.home ? 1 : 0) } }
    var share: Double { lights.isEmpty ? 0 : Double(home) / Double(lights.count) }

    /// `n` lights, drawn from the generator in the web's order.
    static func scatter(_ n: Int, reach: Double, rng: inout SeededRandom) -> [Light] {
        (0..<max(0, n)).map { _ in
            let a = rng.unit() * .pi * 2
            let d = 90 + rng.unit() * reach
            let vx = (rng.unit() - 0.5) * 0.03
            let vy = (rng.unit() - 0.5) * 0.03
            let r = 0.7 + rng.unit() * 1.3
            let alpha = 0.25 + rng.unit() * 0.5
            let ph = rng.unit() * 6
            return Light(x: cos(a) * d, y: sin(a) * d, vx: vx, vy: vy, r: r, a: alpha, ph: ph)
        }
    }

    /// One step of `dt` raw ms.
    func step(_ dt: Double) {
        guard dt > 0 else { return }
        for k in lights.indices where !lights[k].home {
            lights[k].ph += dt * 0.003
            if pulling {
                let dx = -lights[k].x, dy = -lights[k].y
                let dist = (dx * dx + dy * dy).squareRoot()
                if dist < 6 {
                    lights[k].home = true
                    continue
                }
                let sp = min(dist, 0.05 * dt + dist * 0.0028 * dt)
                lights[k].x += dx / dist * sp
                lights[k].y += dy / dist * sp
            } else {
                lights[k].x += lights[k].vx * dt
                lights[k].y += lights[k].vy * dt
            }
        }
    }

    func draw(_ ctx: inout GraphicsContext, centre c: CGPoint) {
        for l in lights where !l.home {
            Embers.dot(&ctx, c.x + l.x, c.y + l.y, l.r, Palette.light, l.a * (0.7 + 0.3 * sin(l.ph)))
        }
    }

    private func start(_ post: FXPost, n: Int, reach: Double) {
        var rng = SeededRandom(seed: SeededRandom.mix(CallbackAct.seed, post.serial))
        lights = Self.scatter(n, reach: reach, rng: &rng)
        serial = post.serial
    }

    /// Live: from the latest scattered post, stepped by this frame's raw time, capped at 48 ms.
    func advance(post: FXPost?, n: Int, reach: Double, t: StageMS, factor: Double, pulling: Bool) {
        guard let post else {
            lights = []
            serial = 0
            lastT = nil
            return
        }
        if post.serial != serial {
            start(post, n: n, reach: reach)
            lastT = max(post.at, t)
        }
        self.pulling = pulling
        step(ParticleField.liveStep(from: lastT, to: t, factor: factor))
        lastT = t
    }

    /// A fixed stage time: the lights drift from the post to `t` at 60 steps a second, then are pulled in until
    /// `share` of them are home.
    static func replay(post: FXPost, n: Int, reach: Double, t: StageMS, factor: Double, share: Double) -> LightField {
        let f = LightField()
        f.start(post, n: n, reach: reach)
        var raw = max(0, (t - post.at) * factor)
        while raw > 0 {
            let dt = min(ParticleField.step, raw)
            f.step(dt)
            raw -= dt
        }
        let want = Int((min(1, max(0, share)) * Double(f.lights.count)).rounded())
        if want > 0 {
            f.pulling = true
            var steps = 0
            while f.home < want && steps < 6000 {
                f.step(ParticleField.step)
                steps += 1
            }
        }
        return f
    }
}
