// What the scene views share to read an item (E): the screen it is on and its neighbours, how far a transition begun
// at a flag has run, the motions the flow ran on it, the web's keyframe loops, and a colour between two.

import SwiftUI
import StillburnFlow

enum SceneScreen {
    /// The screen an item is on, the sheet's included.
    static func of(_ stage: Stage, _ item: Item) -> Screen? {
        if let s = stage.screens.first(where: { $0.id == item.region.screen }) { return s }
        if let sheet = stage.sheet, sheet.screen.id == item.region.screen { return sheet.screen }
        return nil
    }

    static func items(_ stage: Stage, _ item: Item) -> [Item] { of(stage, item)?.items ?? [] }

    /// Another item on the same screen whose content passes `test`.
    static func other(_ stage: Stage, _ item: Item, _ test: (Content) -> Bool) -> Item? {
        items(stage, item).first { $0.id != item.id && test($0.content) }
    }

    /// The item drawn right after (+1) or before (-1) this one.
    static func neighbour(_ stage: Stage, _ item: Item, _ step: Int) -> Item? {
        let all = items(stage, item)
        guard let i = all.firstIndex(where: { $0.id == item.id }), all.indices.contains(i + step) else { return nil }
        return all[i + step]
    }
}

/// The times an item gained a flag, and how far a transition from then has run.
enum Since {
    /// 0 before `from`, rising linearly to 1 over `ms`.
    static func k(_ t: StageMS, from: StageMS?, ms: StageMS) -> Double {
        guard let from else { return 0 }
        return min(1, max(0, (t - from) / max(ms, 1)))
    }
}

enum MotionLook {
    /// The opacity the `fadeTo` motions run on the item have reached (CSS `transition: opacity`, `ease`).
    static func opacity(_ item: Item, t: StageMS) -> Double {
        var o = 1.0
        for run in item.motion where run.at <= t {
            if case .fadeTo(let v) = run.motion { o += (v - o) * Ease.css(Since.k(t, from: run.at, ms: run.ms)) }
        }
        return o
    }

    /// The latest motion begun by `t` that `match` picks.
    static func last(_ item: Item, t: StageMS, where match: (Motion) -> Bool) -> MotionRun? {
        item.motion.last { $0.at <= t && match($0.motion) }
    }
}

/// app.css keyframe loops, each segment on `ease-in-out`.
enum Loop {
    /// Keyframes (offset, value), `ms` into a loop of `period`.
    static func keyframes(_ keys: [(Double, Double)], ms: Double, period: Double) -> Double {
        guard period > 0, keys.count > 1 else { return keys.first?.1 ?? 1 }
        let x = (ms.truncatingRemainder(dividingBy: period) + period).truncatingRemainder(dividingBy: period) / period
        for k in 1..<keys.count where x <= keys[k].0 {
            let (a, va) = keys[k - 1]
            let (b, vb) = keys[k]
            return va + (vb - va) * Ease.bezier(0.42, 0, 0.58, 1, (x - a) / max(b - a, 1e-9))
        }
        return keys[keys.count - 1].1
    }

    /// `pulse` (the idle orb, 3.2 s; an eye, 1.9 s): x1.18 and opacity .82 halfway.
    static func pulse(ms: Double, period: Double) -> (scale: Double, opacity: Double) {
        (keyframes([(0, 1), (0.5, 1.18), (1, 1)], ms: ms, period: period),
         keyframes([(0, 1), (0.5, 0.82), (1, 1)], ms: ms, period: period))
    }

    /// `flicker` (the lit lamp, 2.6 s).
    static func flicker(ms: Double) -> Double {
        keyframes([(0, 1), (0.3, 1.07), (0.55, 0.96), (0.75, 1.04), (1, 1)], ms: ms, period: 2600)
    }
}

/// An sRGB colour `k` of the way from `a` to `b` (0xRRGGBB); Color.mix is iOS 18.
enum Mix {
    static func color(_ a: UInt32, _ b: UInt32, _ k: Double, opacity: Double = 1) -> Color {
        func c(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) / 255 }
        let k = min(1, max(0, k))
        return Color(.sRGB, red: c(a, 16) + (c(b, 16) - c(a, 16)) * k, green: c(a, 8) + (c(b, 8) - c(a, 8)) * k,
                     blue: c(a, 0) + (c(b, 0) - c(a, 0)) * k, opacity: opacity)
    }
}

extension Path {
    /// A circle of radius `r` about `c`.
    static func circle(_ c: CGPoint, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }
}
