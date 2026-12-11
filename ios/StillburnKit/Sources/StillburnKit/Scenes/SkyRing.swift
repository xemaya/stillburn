// SkyRing (E; architecture.md 3.12, map-look 3.14): the 27 mansions on a ring (fx.js ring). Her star in cinnabar, a
// fixed marker at the top; she turns it with a finger (RingDrag), it spins on, slowing, and comes to rest with
// tonight's mansion at the top (RingSpin, the same numbers as the flow). Only two names are written on it: her own
// star, and tonight's once the sky stops.
//
// What it reads:
// - the content: natal, labels, and tonight, which is nil until the turn (reading.js puts the ring up with only her
//   star and lights tonight's after the spin: `update #n svg.ring natal=15 tonight=19`); while it is nil, or while a
//   spin is still turning, only her star is drawn;
// - the latest spin, from the item's motions (`Motion.spin`, kept) or the fx queue (`FXRequest.spin`, dropped once its
//   time is up), its `ms` in stage time. Live, the view remembers the last spin it saw, so the ring cannot jump back
//   for a frame between the queue dropping it and the flow lighting tonight. With no spin known the ring rests with
//   tonight's mansion at the top, or her own before the turn;
// - when tonight's name fades in (1 s, `text.tonight`): from the `tonight` flag if set, else from the end of the spin
//   (where reading.js lights it); with neither (a ring put up lit) it is there at once;
// - `quiet` (her own name goes quiet) with its time.
// Answers `ring` with `.velocity(degPerMs:releaseDeg:)`.

import SwiftUI
import StillburnRules
import StillburnFlow

struct SkyRing: View, GestureScene {
    static let gestures = ["ring"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics
    @State private var drag: RingDrag?
    @State private var answered: PromptID?
    /// The last spin seen, kept after the fx queue drops it.
    @State private var spun: RingLook.Spin?

    var body: some View {
        let w = RingLook.width(metrics)
        let spec = RingLook.spec(item)
        let seen = RingLook.latestSpin(stage: stage, item: item, t: t)
        let spin = seen ?? spun
        let rot = drag?.rotation ?? RingLook.rotation(stage: stage, item: item, t: t, remembered: spun)
        Canvas { ctx, size in
            RingLook.draw(&ctx, size: size, spec: spec, rotation: rot, spin: spin, item: item, t: t)
        }
        .frame(width: w, height: w)
        .onChange(of: seen, initial: true) { _, s in if let s { spun = s } }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in move(v.location, w: w) }
                .onEnded { _ in release() },
            including: open == nil ? .subviews : .all)
        .gestureAccess(stage: stage, item: item, t: t, releaseDeg: rot)
        .padding(.bottom, RingLook.baseline)
    }

    private var open: Prompt? {
        guard let p = stage.prompt(for: item), case .ring = p.ask, t >= p.armAt, answered != p.id else { return nil }
        return p
    }

    private func move(_ at: CGPoint, w: Double) {
        guard let p = open else { return }
        let a = atan2(at.y - w / 2, at.x - w / 2) * 180 / .pi
        var d = drag ?? RingDrag(rotation: RingLook.rotation(stage: stage, item: item, t: t, remembered: spun))
        if !d.pressed {
            d.press(angleDeg: a, at: RawClock.ms)
            stage.press(p.id, .down)
        } else {
            d.sample(angleDeg: a, at: RawClock.ms)
        }
        drag = d
    }

    private func release() {
        guard let p = open, var d = drag, d.pressed else { return }
        let v = d.release(at: RawClock.ms)
        drag = d
        answered = p.id
        stage.answer(p.id, .velocity(degPerMs: v, releaseDeg: d.rotation))
        // The spin takes over from here: the flow animates the ring from this rotation.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            drag = nil
        }
    }
}

/// The ring's geometry and drawing, shared with the particle layer (a star's flare sits on the star).
enum RingLook {
    static let C = 200.0
    static let R = 148.0

    /// .ring-wrap: min(86vw, 380).
    static func width(_ m: Metrics) -> Double { min(m.vw(86), 380) }

    /// The inline svg sits on the line's baseline, so .ring-wrap is 4 pt taller than the ring, below it (the web's
    /// boxes, D's Placeholder). The item's frame includes it; the ring is the square at its top.
    static let baseline = 4.0

    static func spec(_ item: Item) -> RingSpec {
        if case .ring(let r) = item.content { return r }
        return RingSpec(natal: 0, tonight: nil, labels: [])
    }

    /// A spin of the ring: from its rotation at release to the rotation with tonight's mansion at the top.
    struct Spin: Equatable {
        var at: StageMS
        var ms: StageMS
        var from: Double
        var to: Double

        var end: StageMS { at + ms }
    }

    /// Every spin known for the ring: its motions (kept) and the fx queue's posts (dropped once their time is up).
    static func spins(stage: Stage, item: Item) -> [Spin] {
        var all: [Spin] = item.motion.compactMap { run in
            if case .spin(let f, let to) = run.motion { return Spin(at: run.at, ms: run.ms, from: f, to: to) }
            return nil
        }
        for post in stage.fx.posted {
            if case .spin(let id, let f, let to, let ms) = post.fx, id == item.id { all.append(Spin(at: post.at, ms: ms, from: f, to: to)) }
        }
        return all
    }

    /// The latest spin begun by `t`, if one is known.
    static func latestSpin(stage: Stage, item: Item, t: StageMS) -> Spin? {
        spins(stage: stage, item: item).filter { $0.at <= t }.max { $0.at < $1.at }
    }

    /// The ring's rotation at `t`: the latest spin, ease-out quart; else where it rests: her star at the top before
    /// the turn (a spin still to come, or tonight not lit yet), tonight's after it. `remembered`: a spin the view saw
    /// that the queue has since dropped.
    static func rotation(stage: Stage, item: Item, t: StageMS, remembered: Spin? = nil) -> Double {
        let spec = spec(item)
        let known = spins(stage: stage, item: item)
        guard let s = known.filter({ $0.at <= t }).max(by: { $0.at < $1.at }) ?? remembered.flatMap({ $0.at <= t ? $0 : nil }) else {
            let turned = known.isEmpty ? spec.tonight : nil
            return RingSpin.angle(for: turned ?? spec.natal)
        }
        let k = Since.k(t, from: s.at, ms: s.ms)
        return s.from + (s.to - s.from) * (1 - pow(1 - k, 4))
    }

    /// Tonight's mansion, if it is lit at `t`: the content names it and no spin is still turning.
    static func lit(_ spec: RingSpec, spin: Spin?, t: StageMS) -> Int? {
        guard let tonight = spec.tonight else { return nil }
        if let spin, t < spin.end { return nil }
        return tonight
    }

    /// How far tonight's name has faded in (app.css: `transition: opacity 1s ease`): from the `tonight` flag, else from
    /// the end of the spin; at once with neither.
    static func nameIn(item: Item, spin: Spin?, t: StageMS) -> Double {
        guard let from = item.flags[.tonight] ?? spin?.end else { return 1 }
        return Ease.css(Since.k(t, from: from, ms: 1000))
    }

    /// fx.js pointOf(i): where mansion i is on screen, in a ring drawn in `frame`.
    static func point(of i: Int, in frame: CGRect, rotation: Double) -> CGPoint {
        let a = (Double(i) * RingSpin.step + rotation - 90) * .pi / 180
        let s = frame.width / 400
        return CGPoint(x: frame.midX + cos(a) * R * s, y: frame.minY + frame.width / 2 + sin(a) * R * s)
    }

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, spec: RingSpec, rotation: Double, spin: Spin?, item: Item,
                     t: StageMS) {
        let s = size.width / 400
        var g = ctx
        g.scaleBy(x: s, y: s)
        let rim = GraphicsContext.Shading.color(Palette.pearl.opacity(0.13))
        for r in [186.0, 128] { g.stroke(circle(r), with: rim, lineWidth: 0.8) }
        let tonight = lit(spec, spin: spin, t: t)
        let nameIn = nameIn(item: item, spin: spin, t: t)
        let quiet = 1 - Ease.css(Since.k(t, from: item.flags[.quiet], ms: 1000))
        var turn = g
        turn.translateBy(x: C, y: C)
        turn.rotate(by: .degrees(rotation))
        turn.translateBy(x: -C, y: -C)
        turn.stroke(circle(R), with: rim, lineWidth: 0.8)
        for i in 0..<27 {
            var m = turn
            m.translateBy(x: C, y: C)
            m.rotate(by: .degrees(Double(i) * RingSpin.step))
            m.translateBy(x: -C, y: -C)
            var tick = Path()
            tick.move(to: CGPoint(x: C, y: C - 128))
            tick.addLine(to: CGPoint(x: C, y: C - 136))
            m.stroke(tick, with: .color(Palette.pearl.opacity(0.22)), lineWidth: 0.8)
            let isNatal = i == spec.natal
            let isTonight = i == tonight
            // `.star.tonight` comes after `.star.natal` in app.css: tonight's look wins when they are the same star.
            let r = isTonight ? 4.2 : isNatal ? 3.6 : 2.1
            let star = CGRect(x: C - r, y: C - R - r, width: r * 2, height: r * 2)
            if isTonight {
                var glow = m
                glow.addFilter(.blur(radius: 3))
                glow.fill(Path(ellipseIn: star.insetBy(dx: -2, dy: -2)), with: .color(Palette.starGlow.opacity(0.9)))
                m.fill(Path(ellipseIn: star), with: .color(Palette.star))
            } else {
                m.fill(Path(ellipseIn: star), with: .color(isNatal ? Palette.cinnabar : Palette.pearl.opacity(0.55)))
            }
            guard spec.labels.indices.contains(i) else { continue }
            // `text.natal` keeps its cinnabar and its opacity when it is also tonight's; `quiet` takes it away.
            let opacity = isNatal ? quiet : isTonight ? nameIn : 0
            guard opacity > 0 else { continue }
            let color = isNatal ? Palette.cinnabar.opacity(0.95) : Palette.pearl.opacity(0.8)
            let text = Text(verbatim: spec.labels[i].uppercased()).font(Faces.mono(9)).tracking(9 * 0.16).foregroundColor(color)
            var label = m
            label.opacity = opacity
            label.draw(text, at: CGPoint(x: C, y: C - R - 14 - 3.3), anchor: .center)   // baseline 14 above the star
        }
        var marker = Path()
        marker.move(to: CGPoint(x: C, y: C - 196))
        marker.addLine(to: CGPoint(x: C - 4.5, y: C - 204))
        marker.addLine(to: CGPoint(x: C + 4.5, y: C - 204))
        marker.closeSubpath()
        g.fill(marker, with: .color(Palette.pearl))
    }

    private static func circle(_ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: C - r, y: C - r, width: r * 2, height: r * 2))
    }
}
