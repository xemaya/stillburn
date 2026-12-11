// Embers rising from a burning edge (E; fx.js embers): ember colour fading to ash, the only place ember is used.
// Each ember drifts and sways up for .9 to 2.2 s, shrinking to 40 %, with a halo while it is young.

import SwiftUI

struct Ember: Equatable {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var r: Double
    var life = 0.0
    var max: Double
    var sway: Double
}

enum Embers {
    /// fx.js embers(x0, x1, y, n): `n` embers along the edge from x0 to x1 at height y, drawn in the web's order.
    static func spawn(_ n: Int, x0: Double, x1: Double, y: Double, rng: inout SeededRandom) -> [Ember] {
        (0..<max(0, n)).map { _ in
            let x = x0 + (x1 - x0) * rng.unit()
            let yy = y + (rng.unit() - 0.5) * 4
            let vx = (rng.unit() - 0.5) * 0.03
            let vy = -0.03 - rng.unit() * 0.07
            let r = 0.8 + rng.unit() * 1.8
            let max = 900 + rng.unit() * 1300
            let sway = rng.unit() * 6
            return Ember(x: x, y: yy, vx: vx, vy: vy, r: r, max: max, sway: sway)
        }
    }

    /// One step of `dt` raw ms; false once the ember has burned out.
    static func step(_ e: inout Ember, dt: Double) -> Bool {
        e.life += dt
        guard e.life < e.max else { return false }
        e.x += (e.vx + sin(e.life * 0.004 + e.sway) * 0.012) * dt
        e.y += e.vy * dt
        return true
    }

    static func draw(_ e: Ember, in ctx: inout GraphicsContext) {
        let t = e.life / e.max
        guard t < 1 else { return }
        dot(&ctx, e.x, e.y, e.r * (1 - t * 0.6), t < 0.55 ? Palette.ember : Palette.ash, (1 - t) * 0.9)
        if t < 0.35 { dot(&ctx, e.x, e.y, e.r * 3, Palette.ember, (0.35 - t) * 0.35) }
    }

    /// fx.js dot(): a filled circle at an alpha clamped to 0...1.
    static func dot(_ ctx: inout GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ color: Color, _ a: Double) {
        let alpha = min(1, max(0, a))
        guard alpha > 0, r > 0 else { return }
        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(alpha)))
    }
}
