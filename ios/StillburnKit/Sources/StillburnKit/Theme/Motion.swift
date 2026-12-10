// The web's motion, in stage ms (D; map-look 4). Stage time already runs at the pace (Pace: reduced halves every wait,
// and fades are stage ms too, deviation fades-paced), so nothing here reads the pace; under Reduce Motion the loops
// stop (map-look 4.4) and the one-off fades keep their stage length. No type here is named Motion: Flow has one.

import Foundation

/// Durations and loop periods, in stage ms (app.css).
enum Tempo {
    /// `.screen`: out, then in, each .55 s (ScreenFade).
    static let screen: Double = 550
    /// `.fade` -> `.fade.on`: 1.1 s.
    static let fadeOn: Double = 1100
    /// `.voice .s` -> `.on`: opacity and blur(7px) over 1.2 s.
    static let sentence: Double = 1200
    static let sentenceBlur: Double = 7
    /// `.voice.dim`: .6 s to .28.
    static let dim: Double = 600
    /// `.hint` -> `.on`: 1 s, then `breathe` 3.4 s (50 % at .35), ease-in-out.
    static let hintOn: Double = 1000
    static let breathe: Double = 3400
    /// The sheet: .4 s.
    static let sheet: Double = 400
    /// `.reading > *` and `.plan-row`: 1 s, opacity and 6 pt up; plan rows one every 1.56 s (60 + 1500).
    static let part: Double = 1000
    static let partRise: Double = 6
    static let planRowFirst: Double = 60
    static let planRowEvery: Double = 1560
    /// `.door`: .7 s (the others to .12 when one opens); its frame .6 s, its spill .8 s and 3.6 s loop.
    static let door: Double = 700
    static let doorFrame: Double = 600
    static let spill: Double = 3600
    /// `.card`: opacity .6 s, border .5 s, glow .6 s.
    static let card: Double = 600
    /// `.btn`: opacity .5 s (disabled .22), border and fill .3 s.
    static let button: Double = 500
    /// `.obj`: bob 6 s (6 pt), lift .5 s, the others' fade .6 s.
    static let bob: Double = 6000
    static let lift: Double = 500
    /// `.tick`: .3 s (box .2 s).
    static let tick: Double = 300
}

enum Ease {
    /// CSS `ease`, cubic-bezier(.25, .1, .25, 1), on 0...1: the web's default transition timing.
    static func css(_ x: Double) -> Double { bezier(0.25, 0.1, 0.25, 1, x) }

    /// CSS `ease-in-out`, cubic-bezier(.42, 0, .58, 1): the loops (breathe, bob, spill, pulse).
    static func inOut(_ x: Double) -> Double { bezier(0.42, 0, 0.58, 1, x) }

    /// The objects' lift: cubic-bezier(.2, .8, .2, 1).
    static func lift(_ x: Double) -> Double { bezier(0.2, 0.8, 0.2, 1, x) }

    /// A CSS cubic-bezier(x1, y1, x2, y2) timing function at progress x (clamped to 0...1).
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double) -> Double {
        let p = min(1, max(0, x))
        if p == 0 || p == 1 { return p }
        func curve(_ a: Double, _ b: Double, _ s: Double) -> Double {
            let u = 1 - s
            return 3 * u * u * s * a + 3 * u * s * s * b + s * s * s
        }
        // x(s) rises from 0 to 1 when x1 and x2 lie in 0...1, so halving finds s to well below a pixel.
        var lo = 0.0, hi = 1.0
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            if curve(x1, x2, mid) < p { lo = mid } else { hi = mid }
        }
        return curve(y1, y2, (lo + hi) / 2)
    }
}

/// Transitions as functions of stage time: a CSS transition that starts at `from` and runs `ms`.
enum Transition {
    /// 0 before `from`, rising to 1 over `ms` on the curve (CSS `ease` by default). nil `from`: not started.
    static func rise(from: Double?, t: Double, ms: Double, curve: (Double) -> Double = Ease.css) -> Double {
        guard let from else { return 0 }
        return curve((t - from) / max(ms, 1))
    }

    /// Between `a` and `b`, by `rise`.
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    /// A CSS keyframe loop of `period` with one keyframe at 50 % (`breathe`, `bob`, `spill`, `pulse`): the value goes
    /// from `rest` to `peak` and back on `ease-in-out`, counted from `start`.
    static func loop(start: Double, t: Double, period: Double, rest: Double, peak: Double) -> Double {
        guard t > start, period > 0 else { return rest }
        let phase = ((t - start) / period).truncatingRemainder(dividingBy: 1)
        let half = phase < 0.5 ? phase / 0.5 : (1 - phase) / 0.5
        return mix(rest, peak, Ease.inOut(half))
    }
}

/// A screen's opacity at `t` (map-look 4.2, deviation fades-paced): it fades in over 550 stage ms from `enteredAt`
/// and out over 550 from `leftAt`, on the CSS `ease` curve, as app.css's `.screen` transition does.
enum ScreenFade {
    static let ms: Double = Tempo.screen

    static func opacity(enteredAt: Double, leftAt: Double?, t: Double) -> Double {
        if let left = leftAt { return 1 - Ease.css((t - left) / ms) }
        return Ease.css((t - enteredAt) / ms)
    }
}
