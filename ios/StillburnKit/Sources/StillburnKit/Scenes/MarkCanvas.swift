// MarkCanvas (E; architecture.md 3.12, map-look 3.18): the mark, min(60vw, 250) wide (mark.js drawMark through
// MarkLook, the same drawing as the picture she keeps). Faint until traced; she traces the stroke of light top to
// bottom with a finger (TraceModel), and it lights down to her finger, a soft point of light at the lit end. Traced,
// it is lit through, with a warm glow (1.2 s).
//
// What it reads: the content (the glyph, traced); the item's progress (how far it is lit, while tracing); `lit` or
// `done` for when the glow began. The star's name is Rules.mansionName (A's). Answers `trace` with `.done`.

import SwiftUI
import StillburnRules
import StillburnFlow

struct MarkCanvas: View, GestureScene {
    static let gestures = ["trace"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics
    @State private var trace: TraceModel?

    var body: some View {
        var glyph = MarkGlyph(bija: "", lines: [], moving: 0, natal: 0, label: "", day: nil, stamp: "")
        var traced = false
        if case .mark(let m, let done) = item.content { glyph = m; traced = done }
        let w = min(metrics.vw(60), 250)
        let s = w / MarkLook.W
        let tracing = !traced && open != nil
        let lit = traced ? 1 : (trace?.lit ?? item.progress?.value ?? 0)
        let glowFrom = item.flags[.lit] ?? item.flags[.done]
        let glow = traced ? (glowFrom.map { Ease.css(Since.k(t, from: $0, ms: 1200)) } ?? 1) : 0
        let point = tracing && (lit > 0 || trace?.down == true)
        return Canvas { ctx, size in
            let name = Rules.mansionName(glyph.natal)
            ctx.withCGContext { cg in
                MarkLook.draw(glyph, name: name, in: cg, s: s, ox: 0, oy: 0, lit: lit, clipWidth: size.width)
            }
            if point {
                let c = CGPoint(x: MarkLook.spineX * s, y: MarkLook.litY(lit) * s)
                let r = 16 * s
                ctx.fill(Path.circle(c, r), with: .radialGradient(Gradient(colors: [Palette.point, Palette.point.opacity(0)]),
                                                                center: c, startRadius: 0, endRadius: r))
            }
        }
        .frame(width: w, height: w * MarkLook.H / MarkLook.W)
        .shadow(color: Palette.warm.opacity(0.16 * glow), radius: 11)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in move(v, s: s) }
                .onEnded { _ in release() },
            including: tracing ? .all : .subviews)
        .gestureAccess(stage: stage, item: item, t: t)
    }

    private var open: Prompt? {
        guard let p = stage.prompt(for: item), case .trace = p.ask, stage.clock.now >= p.armAt else { return nil }
        return p
    }

    private func move(_ v: DragGesture.Value, s: Double) {
        guard let p = open, s > 0 else { return }
        var m = trace ?? TraceModel()
        guard !m.done else { return }
        let at = Point2(x: v.location.x / s, y: v.location.y / s)
        if !m.down {
            m.press(at: at)
            stage.press(p.id, .down)
        } else {
            m.move(to: at)
        }
        trace = m
        stage.press(p.id, .progress(m.lit))
        if m.done { stage.answer(p.id, .done) }
    }

    private func release() {
        guard var m = trace, m.down else { return }
        m.release()
        trace = m
        if let p = open { stage.press(p.id, .up) }
    }
}
