// The stage's frame (D; architecture.md 3.12, map-look 1.7, 2, 4.2): the layers, the screens and their fades, the
// sheet. S0 moved it out of the dispatcher (S0 review D1) and wired E's layers in map-look 1.7's order (S0 review E1):
// Ground, Dust, the screens, Particles (drawn additively, given every item's frame), Grain at .06, then the sheet.
// D rewrites the layout (slots, the 26 pt column, the safe areas) and keeps the layers and their order; E writes the
// layer views in FX/. The fades are the web's: 550 stage ms both ways on the CSS `ease` curve (S0 review SF2).

import SwiftUI
import StillburnRules
import StillburnFlow

/// One frame of the stage at stage time `t`, bottom to top as map-look 1.7 stacks it.
struct StageFrame: View {
    let stage: Stage
    let t: StageMS

    var body: some View {
        ZStack {
            Ground(stage: stage, t: t)                 // E: FX/Ground.swift
                .allowsHitTesting(false)
            Dust(stage: stage, t: t)                   // E: FX/Dust.swift, while dust is on
                .allowsHitTesting(false)
            ForEach(stage.screens) { s in
                ScreenView(stage: stage, screen: s, t: t)
                    .opacity(ScreenFade.opacity(enteredAt: s.enteredAt, leftAt: s.leftAt, t: t))
            }
        }
        .overlayPreferenceValue(ItemBoundsKey.self) { bounds in
            GeometryReader { proxy in
                ZStack {
                    Particles(stage: stage, t: t, frames: bounds.mapValues { proxy[$0] })   // E: FX/Particles.swift
                        .blendMode(.plusLighter)
                    Grain(stage: stage, t: t)          // E: FX/Grain.swift
                        .opacity(0.06)
                }
                .allowsHitTesting(false)
            }
        }
        .overlay {
            if let sheet = stage.sheet {
                ScreenView(stage: stage, screen: sheet.screen, t: t)
                    .background(Palette.sheetGround)
            }
        }
    }
}

struct ScreenView: View {
    let stage: Stage
    let screen: Screen
    let t: StageMS

    var body: some View {
        VStack(spacing: 18) {
            ForEach(screen.items) { item in
                ItemView(stage: stage, item: item, t: t)
                    .opacity(item.fade.map { 1 - Ease.css((t - $0.at) / max($0.ms, 1)) } ?? 1)
            }
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: screen.kind == .centred ? .center : .top)
        .contentShape(Rectangle())
        .onTapGesture { tap() }
    }

    /// ui.js tap(): a tap anywhere but on a control, once the prompt has armed.
    private func tap() {
        guard let p = stage.prompts.last(where: { if case .tap = $0.ask { return true } else { return false } }), t >= p.armAt else { return }
        stage.answer(p.id, .tap)
    }
}

/// A screen's opacity at `t` (map-look 4.2, deviation fades-paced): it fades in over 550 stage ms from `enteredAt`
/// and out over 550 from `leftAt`, on the CSS `ease` curve, as app.css's `.screen` transition does.
enum ScreenFade {
    static let ms: Double = 550

    static func opacity(enteredAt: StageMS, leftAt: StageMS?, t: StageMS) -> Double {
        if let left = leftAt { return 1 - Ease.css((t - left) / ms) }
        return Ease.css((t - enteredAt) / ms)
    }
}

enum Ease {
    /// CSS `ease`, cubic-bezier(.25, .1, .25, 1), on 0...1: the web's default transition timing.
    static func css(_ x: Double) -> Double { bezier(0.25, 0.1, 0.25, 1, x) }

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

/// S0's stand-in for every content: its transcript signature, and a plain button per choice so Desk can be driven.
/// Every view stub draws it until its owner writes the view.
struct Placeholder: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: item.content.signature)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.8))
                .multilineTextAlignment(.center)
            ForEach(choices, id: \.index) { c in
                Button { stage.answer(c.prompt, c.reply) } label: {
                    Text(verbatim: c.label).font(.system(size: 13))
                }
                .buttonStyle(.plain)
            }
        }
        .opacity(visible ? 1 : 0)
    }

    /// Hints show at their time; everything else from when it was put on stage.
    private var visible: Bool { t >= (item.showAt ?? item.at) }

    /// A `clicked` prompt is answered `.done`, a `choose` with the button's place among the prompt's buttons.
    private var choices: [(index: Int, label: String, prompt: PromptID, reply: Reply)] {
        guard let p = stage.prompt(for: item) else { return [] }
        return p.buttons.enumerated().compactMap { k, ref in
            guard ref.item == item.id, !item.hidden.contains(ref.index), let label = item.content.buttonLabel(ref.index) else { return nil }
            let reply: Reply
            if case .clicked = p.ask { reply = .done } else { reply = .index(k) }
            return (index: ref.index, label: label, prompt: p.id, reply: reply)
        }
    }
}
