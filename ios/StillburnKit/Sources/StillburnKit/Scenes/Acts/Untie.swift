// The untie (E; clearing.js untie, fx.js knot, map-look 3.15 and Appendix C): a trefoil of light (radius 13 % of the
// box) with a glowing heart. She holds it 2.4 s (accumulating; half on a later night) and it loosens into a gently
// waving line from 4 % to 96 % of the width; the heart fades with it and the line dims to 40 % over the last 15 %.
// Then the knot fades (1.2 s) and is gone.
//
// What the views read: the `.knot` item alone (the oracle writes nothing for the knot, so the flow posts no fx for
// it): its progress (the hold's), and its fade, the web's 1.2 s opacity transition, from a `fadeTo` motion the flow
// ran on it, else from the moment the hold let go (progress 1, the prompt closed), when clearing.js starts it.

import SwiftUI
import StillburnFlow

enum UntieAct {
    static let hold = 2400.0
    static let side = 240.0
    static let fadeMs = 1200.0
    static let points = 260

    static func loosened(_ item: Item, t: StageMS) -> Double {
        guard let p = item.progress, p.at <= t else { return 0 }
        return min(1, max(0, p.value))
    }

    static func opacity(stage: Stage, item: Item, t: StageMS) -> Double {
        if item.motion.contains(where: { if case .fadeTo = $0.motion { return true } else { return false } }) {
            return MotionLook.opacity(item, t: t)
        }
        guard let at = untied(item, stage: stage, t: t) else { return 1 }
        return 1 - Ease.css(Since.k(t, from: at, ms: fadeMs))
    }

    /// When the knot came loose: its hold done (progress 1) and the prompt closed.
    static func untied(_ item: Item, stage: Stage, t: StageMS) -> StageMS? {
        guard let p = item.progress, p.value >= 1, p.at <= t, stage.prompt(for: item) == nil else { return nil }
        return p.at
    }

    /// The knot's line `t` of the way loose (fx.js knot draw).
    static func path(size: CGSize, t: Double) -> Path {
        let w = Double(size.width), h = Double(size.height)
        let r = min(w, h) * 0.13
        let cx = w / 2, cy = h / 2
        let e = Mote.easeInOut(t)
        var path = Path()
        for i in 0...points {
            let u = Double(i) / Double(points)
            let a = u * .pi * 2
            let kx = cx + r * (sin(a) + 2 * sin(2 * a))
            let ky = cy + r * (cos(a) - 2 * cos(2 * a)) + r * 0.3
            let lx = w * 0.04 + (w * 0.96 - w * 0.04) * u
            let ly = cy + sin(u * .pi * 3) * 3
            let p = CGPoint(x: kx + (lx - kx) * e, y: ky + (ly - ky) * e)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let e = Mote.easeInOut(t)
        var line = ctx
        line.opacity = 1 - max(0, t - 0.85) / 0.15 * 0.6
        line.addFilter(.shadow(color: Palette.warm.opacity(0.7), radius: 4))
        line.stroke(path(size: size, t: t), with: .color(Palette.knotLine), lineWidth: 1.6)
        var heart = ctx
        heart.opacity = 1 - e
        let r = min(size.width, size.height) * 0.13
        let c = CGPoint(x: size.width / 2, y: size.height / 2 + r * 0.3)
        heart.fill(Path.circle(c, 18), with: .radialGradient(Gradient(colors: [Palette.point, Palette.point.opacity(0)]),
                                                             center: c, startRadius: 0, endRadius: 18))
    }
}
