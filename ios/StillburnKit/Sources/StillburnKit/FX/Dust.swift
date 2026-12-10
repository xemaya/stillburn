// Dust in the dark (E; fx.js startDust, map-look 1.7): 46 motes of mother-of-pearl drifting up and wrapping, each
// breathing between .6 and 1 of its alpha. While dust is on: from the start, as the web starts it at boot, until a
// `.dust(false)` post.
//
// A pure function of time, so a frame at a stage time is the same every run: the motes move in straight lines at the
// web's speed (its per-frame step is v x dt x .96), wrap as the web wraps them, and take a new place across the
// screen from the seed each time they leave at the top. Under Reduce Motion they stand still (the brief; the web
// draws none).

import SwiftUI
import StillburnFlow

struct Dust: View {
    let stage: Stage
    let t: StageMS
    @Environment(\.access) private var access

    var body: some View {
        if DustField.on(stage) {
            Canvas { ctx, size in
                let raw = access.reduceMotion ? 0 : t * stage.clock.pace.factor
                for m in DustField.motes(in: size, at: raw) {
                    Embers.dot(&ctx, m.x, m.y, m.r, Palette.pearl, m.a)
                }
            }
        }
    }
}

enum DustField {
    static let count = 46
    static let seed: UInt64 = 0xD057_0046

    struct Mote: Equatable {
        var x: Double
        var y: Double
        var r: Double
        var a: Double
    }

    /// On unless the latest dust post turned it off.
    static func on(_ stage: Stage) -> Bool {
        for p in stage.fx.posted.reversed() { if case .dust(let on) = p.fx { return on } }
        return true
    }

    /// The motes `raw` ms after the dust began, in a field of `size`.
    static func motes(in size: CGSize, at raw: Double) -> [Mote] {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0 else { return [] }
        var rng = SeededRandom(seed: seed)
        return (0..<count).map { k in
            let x0 = rng.unit() * w
            let y0 = rng.unit() * h
            let r = 0.4 + rng.unit() * 1.2
            let vx = (rng.unit() - 0.5) * 0.06 * 0.96
            let vy = (-0.03 - rng.unit() * 0.08) * 0.96
            let a = 0.05 + rng.unit() * 0.22
            let p = rng.unit() * .pi * 2 + raw * 0.0012
            // Up the screen from y0; past -4 it comes back in at h + 4 with a new x.
            let span = h + 8
            let u = y0 + 4 + vy * raw
            var wraps = 0
            var y = u - 4
            if u < 0 {
                wraps = Int((-u / span).rounded(.up))
                y = u + Double(wraps) * span - 4
            }
            var x = x0
            var since = raw
            if wraps > 0 {
                var again = SeededRandom(seed: SeededRandom.mix(seed, k * 4096 + wraps))
                x = again.unit() * w
                since = raw - (y0 + 4 + Double(wraps - 1) * span) / -vy
            }
            x += vx * since
            let xs = w + 8
            x = (((x + 4).truncatingRemainder(dividingBy: xs)) + xs).truncatingRemainder(dividingBy: xs) - 4
            return Mote(x: x, y: y, r: r, a: a * (0.6 + 0.4 * sin(p)))
        }
    }
}
