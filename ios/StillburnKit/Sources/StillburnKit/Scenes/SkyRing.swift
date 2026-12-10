// SkyRing (E; architecture.md 3.12, map-look 3.14): the 27 mansions on a ring (fx.js ring). Her star in cinnabar, a
// fixed marker at the top; she turns it with a finger (RingDrag), it spins on, slowing, and comes to rest with
// tonight's mansion at the top (RingSpin, the same numbers as the flow). Only two names are written on it: her own
// star, and tonight's once the sky stops.
//
// What it reads: the content (natal, tonight, labels); the latest spin, from the item's motions (`Motion.spin`, kept)
// or the fx queue (`FXRequest.spin`, dropped once its time is up), its `ms` in stage time; the `tonight` flag (light
// tonight's star and name) and `quiet` (her own name goes quiet) with their times. Answers `ring` with
// `.velocity(degPerMs:releaseDeg:)`.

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

    var body: some View {
        let w = RingLook.width(metrics)
        let spec = RingLook.spec(item)
        let rot = drag?.rotation ?? RingLook.rotation(stage: stage, item: item, t: t)
        Canvas { ctx, size in
            RingLook.draw(&ctx, size: size, spec: spec, rotation: rot, item: item, t: t)
        }
        .frame(width: w, height: w)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in move(v.location, w: w) }
                .onEnded { _ in release() },
            including: open == nil ? .subviews : .all)
        .gestureAccess(stage: stage, item: item, t: t, releaseDeg: rot)
    }

    private var open: Prompt? {
        guard let p = stage.prompt(for: item), case .ring = p.ask, t >= p.armAt, answered != p.id else { return nil }
        return p
    }

    private func move(_ at: CGPoint, w: Double) {
        guard let p = open else { return }
        let a = atan2(at.y - w / 2, at.x - w / 2) * 180 / .pi
        var d = drag ?? RingDrag(rotation: RingLook.rotation(stage: stage, item: item, t: t))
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

    static func spec(_ item: Item) -> RingSpec {
        if case .ring(let r) = item.content { return r }
        return RingSpec(natal: 0, tonight: 0, labels: [])
    }

    /// The ring's rotation at `t`: where it was put (her star at the top), or the latest spin, ease-out quart.
    static func rotation(stage: Stage, item: Item, t: StageMS) -> Double {
        let spec = spec(item)
        var spins: [(at: StageMS, ms: StageMS, from: Double, to: Double)] = item.motion.compactMap { run in
            if case .spin(let f, let to) = run.motion { return (run.at, run.ms, f, to) }
            return nil
        }
        for post in stage.fx.posted {
            if case .spin(let id, let f, let to, let ms) = post.fx, id == item.id { spins.append((post.at, ms, f, to)) }
        }
        guard let s = spins.filter({ $0.at <= t }).max(by: { $0.at < $1.at }) else {
            // Before any spin her star is at the top; once the queue has let a finished spin go, tonight's is.
            return RingSpin.angle(for: item.flags[.tonight] == nil ? spec.natal : spec.tonight)
        }
        let k = Since.k(t, from: s.at, ms: s.ms)
        return s.from + (s.to - s.from) * (1 - pow(1 - k, 4))
    }

    /// fx.js pointOf(i): where mansion i is on screen, in a ring drawn in `frame`.
    static func point(of i: Int, in frame: CGRect, rotation: Double) -> CGPoint {
        let a = (Double(i) * RingSpin.step + rotation - 90) * .pi / 180
        let s = frame.width / 400
        return CGPoint(x: frame.midX + cos(a) * R * s, y: frame.midY + sin(a) * R * s)
    }

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, spec: RingSpec, rotation: Double, item: Item, t: StageMS) {
        let s = size.width / 400
        var g = ctx
        g.scaleBy(x: s, y: s)
        let rim = GraphicsContext.Shading.color(Palette.pearl.opacity(0.13))
        for r in [186.0, 128] { g.stroke(circle(r), with: rim, lineWidth: 0.8) }
        let tonight = item.flags[.tonight]
        let lit = Since.k(t, from: tonight, ms: 1000)
        let quiet = 1 - Since.k(t, from: item.flags[.quiet], ms: 1000)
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
            let isTonight = i == spec.tonight && tonight != nil && t >= (tonight ?? 0)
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
            let opacity = isTonight ? lit : isNatal ? quiet : 0
            guard opacity > 0 else { continue }
            let color = isNatal && !isTonight ? Palette.cinnabar.opacity(0.95) : Palette.pearl.opacity(0.8)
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
