// OrbView (E; architecture.md 3.12, map-look 3.7): the orb: the breath's light, the lamp, the lamp act's unlit orb.
// A 22 pt core with two glows outside it, all scaled by one number, in a hit area of 190 pt (150 in the lamp room).
//
// What it reads:
// - its state: the latest of the flags `gold`, `flicker` (or `lit`), `out`, `idle`, else the content's OrbState.
//   `held` is the breath's orb once pressed: opening.js takes `idle` off at the press (`update #n div.orb`), so it
//   no longer pulses;
// - its scale: the breath (content idle, then held) grows while held (1 + 3.4 (1 - e^(-t/3.4)), the progress being
//   1 - e^(-t/3.4)) and eases to 1.5 once answered; a lamp (the night screen, or a screen with the night dots) is 1.7
//   plus the hold's progress (x .8 for the vow, gold); any other orb is the lamp act's, 1.4;
// - `away` (the vow: up 46, to .6 of its size, gone, over 1.6 s);
// - the vow's seal in its content (`vowSeal`: lamp.js:195-197 returnVow puts div.vow-seal > seal(bija, small) in the
//   orb-hit): drawn over the hit's centre, where the orb stood, unseen until stamped (.4 s), and stamped at the
//   `stampVow` flare on the orb (SealLook.stamp).
// The idle orb pulses and the lit one flickers, unless Reduce Motion is on. Answers `breath` and `hold`.

import SwiftUI
import StillburnFlow

struct OrbView: View, GestureScene {
    static let gestures = ["breath", "hold"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.access) private var access
    @State private var press: (id: PromptID, at: Double)?
    @State private var ticker: Task<Void, Never>?

    var body: some View {
        let pose = OrbLook.pose(stage: stage, item: item, t: t, reduce: access.reduceMotion, pressing: press != nil)
        let side = OrbLook.canvasSide(pose.scale)
        ZStack {
            if pose.haloOpacity > 0 {
                Circle()
                    .strokeBorder(Palette.pearl.opacity(0.2), lineWidth: 1)
                    .frame(width: pose.hit, height: pose.hit)
                    .scaleEffect(pose.haloScale)
                    .opacity(pose.haloOpacity)
            }
        }
        .frame(width: pose.hit, height: pose.hit)
        .overlay {
            Canvas { ctx, size in
                OrbLook.draw(&ctx, at: CGPoint(x: size.width / 2, y: size.height / 2 + pose.lift), scale: pose.scale,
                             fill: pose.fill, opacity: pose.opacity)
            }
            .frame(width: side, height: side)
            .allowsHitTesting(false)
        }
        .overlay {
            if let seal = OrbLook.vowSeal(item) {
                let stamp = SealLook.stamp(seal, stage: stage, on: [item.id], made: item.at)
                SealFace(spec: seal, box: SealLook.smallBox, progress: 0, stamp: stamp, t: t)
                    .frame(width: SealLook.smallBox, height: SealLook.smallBox)
                    .opacity(SealLook.vowOpacity(stamp, t: t))
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Circle())
        .holdGesture(stage: stage, item: item)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in breathDown() }
                .onEnded { _ in breathUp() },
            including: breathPrompt == nil ? .subviews : .all)
        .gestureAccess(stage: stage, item: item, t: t)
    }

    private var breathPrompt: Prompt? {
        guard let p = stage.prompt(for: item), case .breath = p.ask, stage.clock.now >= p.armAt else { return nil }
        return p
    }

    /// opening.js: the press starts the breath; the orb grows each frame while held.
    private func breathDown() {
        guard press == nil, let p = breathPrompt else { return }
        press = (p.id, RawClock.ms)
        stage.press(p.id, .down)
        ticker?.cancel()
        ticker = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, let pr = press else { return }
                stage.press(pr.id, .progress(OrbLook.breathValue(heldMs: RawClock.ms - pr.at)))
            }
        }
    }

    /// The release answers with how long she held.
    private func breathUp() {
        guard let pr = press else { return }
        ticker?.cancel()
        press = nil
        let held = RawClock.ms - pr.at
        stage.press(pr.id, .progress(OrbLook.breathValue(heldMs: held)))
        stage.press(pr.id, .up)
        stage.answer(pr.id, .breath(ms: held))
    }
}

enum OrbLook {
    enum Fill { case lit, out, gold }
    enum Beat { case none, pulse, flicker }

    struct Pose: Equatable {
        var fill: Fill
        var scale: Double
        var opacity = 1.0
        var lift = 0.0
        var hit: Double
        var haloScale = 0.2
        var haloOpacity = 0.0
    }

    /// The core's radius.
    static let core = 11.0

    /// The breath's progress after `heldMs`: the share of the way to its full size.
    static func breathValue(heldMs: Double) -> Double { 1 - exp(-max(0, heldMs) / 3400) }

    /// The orb's fill and loop at `t`: the latest of its state flags, else its content.
    static func state(_ item: Item, t: StageMS) -> (Fill, Beat) {
        var best: (Flag, StageMS)?
        for f in [Flag.idle, .out, .lit, .flicker, .gold] {
            if let at = item.flags[f], at <= t, at >= (best?.1 ?? -.infinity) { best = (f, at) }
        }
        var s: OrbState = .idle
        if case .orb(let c, _) = item.content { s = c }
        switch best?.0 {
        case .gold?: s = .gold
        case .flicker?, .lit?: s = .flicker
        case .out?: s = .out
        case .idle?: s = .idle
        default: break
        }
        switch s {
        case .idle: return (.lit, .pulse)
        case .held: return (.lit, .none)
        case .flicker: return (.lit, .flicker)
        case .out: return (.out, .none)
        case .gold: return (.gold, .flicker)
        }
    }

    static func pose(stage: Stage, item: Item, t: StageMS, reduce: Bool, pressing: Bool) -> Pose {
        let (fill, beat) = state(item, t: t)
        let screen = SceneScreen.of(stage, item)
        let night = screen?.kind == .night
        let lamp = night || SceneScreen.other(stage, item) { if case .nights = $0 { return true } else { return false } } != nil
        let factor = stage.clock.pace.factor
        let prompt = stage.prompt(for: item)
        var p = Pose(fill: fill, scale: 1, hit: night ? 150 : 190)
        var loop = beat

        if let state = breathState(item), !lamp {
            // The breath (opening.js:70-112). `held`: the oracle's pressed orb, pressed while its prompt is open.
            var open = false
            if case .breath? = prompt?.ask { open = true }
            let down = pressing || (state == .held && open)
            let v = min(0.999999, max(0, item.progress?.value ?? 0))
            if v > 0 || down || state == .held {
                loop = .none
                let held = -3.4 * log(1 - v)
                let s = 1 + 3.4 * v
                let h = 0.18 + 0.82 * (1 - exp(-held / 2.8))
                let ho = min(0.8, held / 2)
                p.haloScale = h
                if open || down {
                    p.scale = s
                    p.haloOpacity = ho
                } else if let at = item.progress?.at {
                    p.scale = s + (1.5 - s) * Ease.bezier(0.2, 0.8, 0.2, 1, Since.k(t, from: at, ms: 1600))
                    p.haloOpacity = ho * (1 - Ease.css(Since.k(t, from: at, ms: 1400)))
                } else {
                    // Let go with no progress written (a walk): where the release leaves it.
                    p.scale = 1.5
                }
            }
        } else {
            p.scale = lamp ? 1.7 : LampAct.scale
            if lamp, let pr = item.progress, pr.at <= t {
                var vow = item.flags[.gold] != nil
                if case .hold(_, let ms, _)? = prompt?.ask { vow = ms >= 2000 }
                p.scale += (vow ? 0.8 : 1) * min(1, max(0, pr.value))
            }
        }

        if let away = item.flags[.away], away <= t {
            loop = .none
            let k = Ease.css(Since.k(t, from: away, ms: 1600))
            p.lift = -46 * k
            p.scale *= 1 - 0.4 * k
            p.opacity *= 1 - k
        }
        if !reduce {
            let since = (t - (stateSince(item) ?? item.at)) * factor
            switch loop {
            case .pulse:
                let beatNow = Loop.pulse(ms: since, period: 3200)
                p.scale *= beatNow.scale
                p.opacity *= beatNow.opacity
            case .flicker:
                p.scale *= Loop.flicker(ms: since)
            case .none:
                break
            }
        }
        return p
    }

    /// The breath's orb: idle until pressed, then held.
    static func breathState(_ item: Item) -> OrbState? {
        guard case .orb(let s, _) = item.content, s == .idle || s == .held else { return nil }
        return s
    }

    /// When the current loop began: the latest state flag, else when the orb was put up.
    private static func stateSince(_ item: Item) -> StageMS? {
        [Flag.idle, .out, .lit, .flicker, .gold].compactMap { item.flags[$0] }.max()
    }

    /// The vow's seal in the orb-hit (lamp.js:195-197), as the orb's content carries it.
    static func vowSeal(_ orb: Item) -> SealSpec? {
        if case .orb(_, let seal) = orb.content { return seal }
        return nil
    }

    /// A canvas large enough for the widest glow at `scale` (90 pt blur, 24 pt spread).
    static func canvasSide(_ scale: Double) -> Double { max(80, 2 * (125 * scale + 20)) }

    struct Glow {
        let blur: Double
        let spread: Double
        let color: Color
    }

    static let litGlows = [Glow(blur: 26, spread: 7, color: Palette.warm.opacity(0.34)),
                           Glow(blur: 90, spread: 24, color: Palette.mint.opacity(0.08))]
    static let goldGlows = [Glow(blur: 30, spread: 9, color: Palette.gold.opacity(0.45)),
                            Glow(blur: 100, spread: 30, color: Palette.gold.opacity(0.12))]

    /// Draws the orb about `c`: the glows (box-shadows: outside the core only), then the core's gradient, which CSS
    /// measures to the box's corner (radius 11 x sqrt 2).
    static func draw(_ ctx: inout GraphicsContext, at c: CGPoint, scale s: Double, fill: Fill, opacity o: Double) {
        guard o > 0, s > 0 else { return }
        var g = ctx
        g.opacity = o
        g.drawLayer { l in
            let glows = fill == .gold ? goldGlows : fill == .out ? [] : litGlows
            for glow in glows {
                l.drawLayer { b in
                    b.addFilter(.blur(radius: glow.blur / 2 * s))
                    b.fill(Path.circle(c, (core + glow.spread) * s), with: .color(glow.color))
                }
            }
            if !glows.isEmpty {
                var cut = l
                cut.blendMode = .destinationOut
                cut.fill(Path.circle(c, core * s), with: .color(.black))
            }
            let r = core * s
            let stops: [Gradient.Stop]
            switch fill {
            case .out:
                stops = [.init(color: Palette.pearl.opacity(0.35), location: 0), .init(color: Palette.pearl.opacity(0), location: 0.65)]
            case .gold:
                stops = [.init(color: Palette.goldCore, location: 0), .init(color: Palette.gold, location: 0.4),
                         .init(color: Palette.gold.opacity(0), location: 0.72)]
            case .lit:
                stops = [.init(color: Palette.orbCore, location: 0), .init(color: Palette.orbCoreEdge, location: 0.38),
                         .init(color: Palette.orbCoreEdge.opacity(0), location: 0.72)]
            }
            l.fill(Path.circle(c, r), with: .radialGradient(Gradient(stops: stops), center: c, startRadius: 0, endRadius: r * 2.squareRoot()))
        }
    }
}
