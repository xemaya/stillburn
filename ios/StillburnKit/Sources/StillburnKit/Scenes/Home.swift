// The main screen's own parts (home.js, app.css "the main screen"): her guardian's card with its resting glow, the
// dust on it and the sheen once it is cleared; the guardian's name under it; the lamp row; and, when no lamp burns,
// the quiet way in at the foot of the screen.
//
// The card is as large as the screen allows: min(86vw, 370, (100svh - 356) * 896 / 1200, and what the safe area leaves
// once the rows under it are placed). Its glow is the engraving
// itself, blurred, breathing between .24 and .38 over 7 s (Reduce Motion: still at .24).
//
// Dust (dust.js): specks on the frame, the corners, the base and the ground in front, never on the face or body; at
// level 3 a thin film at the edges too. They are drawn from HomeCard.dust as soon as the card is there. While the
// card's `.dust` ask is open (thick dust, level 2 and up), a tap anywhere but a control knocks a share off (the loosest,
// highest first); each fall is reported as the share fallen, the flow posts that tap's flare (drawn where she touched),
// and the ask is answered once all have fallen out of sight. A few specks (level 1) are asked for by nothing: a tap
// knocks them with a small flare of its own, and 5.7 s after the card is up (home.js's 700 ms, then dust.js's drift
// 5000) they fall by themselves.

import SwiftUI
import ImageIO
import StillburnRules
import StillburnFlow

enum HomeLook {
    /// What the rows under the card need beyond the plain main screen's (home.js `--more`): the lamp row stands
    /// where the ask would, 4 taller, with room for a first-time note under tonight's line; the mark's button is
    /// 48 and a 12 gap.
    static func more(_ s: Screen?) -> Double {
        guard let s else { return 0 }
        let lamp = s.items.contains { if case .homeLamp = $0.content { return true }; return false }
        let mark = s.items.contains {
            if case .buttons(let g) = $0.content { return g.buttons.contains { $0.opens == .mark } }
            return false
        }
        return (lamp ? 10 : 0) + (mark ? 60 : 0)
    }

    /// The second limit keeps the whole screen inside the safe area: the plain main screen's rows take 315 besides
    /// the card, the padding included.
    static func cardWidth(_ m: Metrics, more: Double = 0) -> Double {
        max(120, min(m.vw(86), 370, (m.height - 356) * 896 / 1200,
                     (m.height - m.top - m.bottom - 315 - more) * 896 / 1200))
    }
}

// MARK: - The card

struct HomeCardView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.access) private var access
    @Environment(\.renderMode) private var mode
    @State private var dust = CardDust()

    var body: some View {
        guard case .homeCard(let card) = item.content else { return AnyView(EmptyView()) }
        let w = HomeLook.cardWidth(m, more: HomeLook.more(stage.screens.first { $0.items.contains { $0.id == item.id } }))
        let size = CGSize(width: w, height: w * 1200 / 896)
        let shown = t >= (item.showAt ?? item.at)
        let breath = access.reduceMotion ? 0.24 : 0.24 + 0.14 * (0.5 - 0.5 * cos(2 * .pi * (t - item.at) / 7000))
        return AnyView(
            ZStack {
                PlateLook.image(card.guardian)
                    .frame(width: size.width, height: size.height)
                    .colorMultiply(Palette.glowTint)
                    .blur(radius: 14)
                    .opacity(breath)
                PlateLook.image(card.guardian)
                    .frame(width: size.width, height: size.height)
                Sheen(stage: stage, item: item, t: t, guardian: card.guardian, size: size)
            }
            .frame(width: size.width, height: size.height)
            // The dust's canvas runs past the card, so what falls is seen falling away (the web's is the whole screen).
            .overlay(alignment: .top) {
                Canvas { ctx, _ in
                    if mode == .live { dust.advance(t: t, factor: stage.clock.pace.factor) }
                    ctx.translateBy(x: 20, y: 0)
                    dust.draw(&ctx, size: size, art: PlateLook.cgImage(card.guardian))
                }
                .frame(width: size.width + 40, height: size.height + 260)
                .allowsHitTesting(false)
            }
            .opacity(shown ? 1 : 0)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .global) { p in DustTaps.knock(stage, global: p) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { DustTaps.frames[item.id] = $0 }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: card.guardian.rawValue))
            .accessibilityAction(named: Text(verbatim: "Clear")) { DustTaps.knock(stage, card: item.id, at: nil, all: true) }
            .onAppear {
                dust.reduce = access.reduceMotion
                dust.lay(level: card.dust, seed: item.id)
                DustTaps.fields[item.id] = dust
            }
            .onDisappear { DustTaps.fields[item.id] = nil; DustTaps.frames[item.id] = nil }
            .onChange(of: card.dust) { _, lv in dust.lay(level: lv, seed: item.id) }
            // A few specks drift off by themselves: home.js waits 700 ms, then dust.js's drift 5000 (real time).
            .task(id: card.dust) {
                guard mode == .live, card.dust == 1 else { return }
                try? await Task.sleep(for: .milliseconds(5700))
                DustTaps.knock(stage, card: item.id, at: nil, all: true)
            }
        )
    }
}

/// fx.js sheen with the card's art: a warm band passes over the engraving only (1.5 s, ease-in-out).
private struct Sheen: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    let guardian: GuardianKey
    let size: CGSize

    var body: some View {
        if let at = stage.fx.posted.last(where: { if case .sheen(let i) = $0.fx { return i == item.id && $0.at <= t }; return false })?.at {
            let k = (t - at) / 1500
            if k >= 0 && k < 1 {
                let e = k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2
                let x = -size.width * 0.4 + size.width * 1.8 * e
                let a = 0.22 * sin(.pi * k)
                LinearGradient(stops: [.init(color: Palette.warm.opacity(0), location: 0),
                                       .init(color: Palette.warm.opacity(min(1, 2 * a)), location: 0.5),
                                       .init(color: Palette.warm.opacity(0), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 120, height: size.height)
                    .position(x: x, y: size.height / 2)
                    .frame(width: size.width, height: size.height)
                    .mask(PlateLook.image(guardian).frame(width: size.width, height: size.height))
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Dust

/// The dust's taps: the cards on screen and their fields, and the open `.dust` ask they answer.
@MainActor enum DustTaps {
    static var fields: [Int: CardDust] = [:]
    static var frames: [Int: CGRect] = [:]
    /// Where she last touched each card's thick dust, in card units: the flow's flare for that tap is drawn there.
    static var lastTouch: [Int: Point2] = [:]

    static func prompt(_ stage: Stage, card: Int) -> Prompt? {
        guard let item = stage.item(card), let p = stage.prompt(for: item), case .dust = p.ask,
              stage.clock.now >= p.armAt else { return nil }
        return p
    }

    /// A tap at a point on the screen (global): it knocks the dust of whichever card has its ask open.
    static func knock(_ stage: Stage, global: CGPoint) {
        for (id, f) in frames {
            let at = Point2(x: (global.x - f.minX) / max(1, f.width), y: (global.y - f.minY) / max(1, f.height))
            knock(stage, card: id, at: at)
        }
    }

    /// dust.js knock: a share falls. Thick dust only while its ask is open: the share fallen is reported (the flow posts
    /// the tap's flare), and once all is down and out of sight (its fade, 1.4 s; .4 s with Reduce Motion) the ask is
    /// answered. A few specks: the tap's own small flare (r 12, 500 ms), nothing reported.
    static func knock(_ stage: Stage, card: Int, at: Point2?, all: Bool = false) {
        guard let field = fields[card] else { return }
        if field.level >= 2 {
            guard let p = prompt(stage, card: card), field.knock(all: all) else { return }
            if let at { lastTouch[card] = at } else { lastTouch[card] = nil }
            stage.press(p.id, .progress(field.fallen))
            guard field.resting == 0 else { return }
            let id = p.id
            let fade = field.reduce ? 450 : 1450
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(fade))
                guard stage.prompts.contains(where: { $0.id == id }) else { return }
                stage.answer(id, .done)
            }
        } else if field.level == 1, field.knock(all: all), let at {
            stage.fx.post(.flare(item: card, use: .dustDrift, at: at))
        }
    }
}

/// dust.js: the specks in card units (0..1 across, 0..1 down, a little below 1 is the ground in front).
final class CardDust {
    struct Speck {
        var u, v, r, a, tone: Double
        var fluff: Bool
        var falling = false, gone = false
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, fade = 1.0
    }

    private(set) var specks: [Speck] = []
    private(set) var level = -1
    private var film0 = 0.0
    private(set) var film = 0.0
    private(set) var resting = 0
    private var tapsLeft = 1
    private var lastT: StageMS?
    private var rng = SeededRandom(seed: 1)
    var reduce = false

    var total: Int { specks.count }
    /// How much has fallen, 0..1.
    var fallen: Double { total == 0 ? 1 : 1 - Double(resting) / Double(total) }
    /// All fallen and out of sight.
    var clear: Bool { resting == 0 && specks.allSatisfy { $0.gone } }

    private static let COUNT = [0, 22, 120, 340]
    private static let DEPTH = [0, 0.09, 0.16, 0.26]

    func lay(level lv: Int, seed: Int) {
        let lv = max(0, min(3, lv))
        guard lv != level else { return }
        level = lv
        rng = SeededRandom(seed: SeededRandom.mix(0xD057_0F_CA4D, seed))
        let big = lv >= 3 ? 2.6 : 1.9
        specks = (0..<Self.COUNT[lv]).map { _ in
            let (u, v) = place(lv)
            let fluff = rng.unit() < 0.12
            return Speck(u: u, v: v, r: fluff ? 1.6 + rng.unit() * 2.4 : 0.45 + rng.unit() * big,
                         a: fluff ? 0.12 + rng.unit() * 0.1 : 0.3 + rng.unit() * 0.45,
                         tone: Double(136 + Int(rng.unit() * 40)), fluff: fluff)
        }
        film0 = lv >= 3 ? 1 : 0
        film = film0
        resting = specks.count
        tapsLeft = max(1, lv)
    }

    private func place(_ lv: Int) -> (Double, Double) {
        let D = Self.DEPTH[lv]
        for _ in 0..<60 {
            let u = -0.015 + rng.unit() * 1.03
            let v = -0.015 + rng.unit() * 1.075
            if pow((u - 0.5) / 0.34, 2) + pow((v - 0.47) / 0.4, 2) < 1 { continue }
            let edge = min(u, 1 - u, v, 1 - v)
            let cu = min(u, 1 - u), cv = min(v, 1 - v)
            let corner = max(0, 1 - cu / 0.3) * max(0, 1 - cv / 0.3)
            let base = v > 0.86 ? 0.6 : 0
            let p = max(0, 1 - edge / D) * 0.8 + corner * 0.6 + base
            if rng.unit() < p * (lv == 1 ? 0.5 : 1) { return (u, v) }
        }
        return (rng.unit() < 0.5 ? 0.02 : 0.98, 0.9 + rng.unit() * 0.1)
    }

    /// A tap (or the drift): a share of what still rests falls, the highest first. Returns whether any fell.
    @discardableResult func knock(all: Bool = false) -> Bool {
        guard resting > 0 else { return false }
        if all { tapsLeft = 1 }
        var free = specks.indices.filter { !specks[$0].falling }
        let n = tapsLeft <= 1 ? free.count : Int(ceil(Double(free.count) / Double(tapsLeft)))
        free.sort { specks[$0].v + (rng.unit() - 0.5) * 0.5 < specks[$1].v }
        for i in free.prefix(n) {
            specks[i].falling = true
            specks[i].fade = 1
            specks[i].vx = (rng.unit() - 0.5) * 0.05
            specks[i].vy = -0.02 - rng.unit() * 0.06
        }
        resting -= n
        tapsLeft = max(1, tapsLeft - 1)
        film = film0 * Double(resting) / Double(max(1, total))
        return n > 0
    }

    /// Falling specks move on by the frame's raw time, at most 40 ms.
    func advance(t: StageMS, factor: Double) {
        let dt = min(40, max(0, (t - (lastT ?? t)) * factor))
        lastT = t
        guard dt > 0 else { return }
        for i in specks.indices where specks[i].falling && !specks[i].gone {
            specks[i].vy += 0.0011 * dt
            specks[i].x += specks[i].vx * dt
            specks[i].y += specks[i].vy * dt
            specks[i].fade = max(0, specks[i].fade - dt / (reduce ? 400 : 1400))
            if specks[i].fade <= 0 || specks[i].y > 900 { specks[i].gone = true }
        }
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize, art: CGImage?) {
        if film > 0.01 {
            // A thin film at the edges, the figure clear, on the engraving only (the card has no ground).
            ctx.drawLayer { l in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                l.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(stops: [.init(color: Palette.dustFilm.opacity(0), location: 0),
                                     .init(color: Palette.dustFilm.opacity(0.42 * film), location: 1)]),
                    center: c, startRadius: size.width * 0.3, endRadius: size.height * 0.72))
                l.blendMode = .destinationOut
                var k = l
                k.translateBy(x: c.x, y: size.height * 0.47)
                k.scaleBy(x: 1, y: (size.height * 0.4) / (size.width * 0.34))
                let r = size.width * 0.36
                k.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)), with: .radialGradient(
                    Gradient(stops: [.init(color: Palette.shade, location: 0), .init(color: Palette.shade, location: 0.26 / 0.36),
                                     .init(color: Palette.shade.opacity(0), location: 1)]),
                    center: .zero, startRadius: 0, endRadius: r))
                if let art {
                    l.blendMode = .destinationIn
                    l.draw(Image(decorative: art, scale: 1), in: CGRect(origin: .zero, size: size))
                }
            }
        }
        for s in specks where !s.gone {
            let x = s.falling ? s.u * size.width + s.x : s.u * size.width
            let y = s.falling ? s.v * size.height + s.y : s.v * size.height
            var c = ctx
            c.opacity = s.a * (s.falling ? s.fade : 1)
            c.fill(Path(ellipseIn: CGRect(x: x - s.r, y: y - s.r, width: 2 * s.r, height: 2 * s.r)),
                   with: .color(Palette.dustSpeck(s.tone)))
        }
    }
}

// MARK: - The name, the lamp row, the way in

/// `.card-name`: Cormorant 19, pearl-dim, .02em apart.
struct CardNameView: View {
    let item: Item
    let t: StageMS

    var body: some View {
        if case .cardName(let name) = item.content {
            Text(verbatim: name)
                .font(Faces.cormorant(19))
                .tracking(19 * 0.02)
                .foregroundStyle(Palette.pearlDim)
                .opacity(t >= (item.showAt ?? item.at) ? 1 : 0)
        }
    }
}

/// `.lamp-row`: the lamp's orb at .8, its state in meta, and while it is not due, the matter it is lit for (italic, one
/// line). Due, the row is a button with a hairline round it, and a tap goes to tend the lamp.
struct HomeLampView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access

    var body: some View {
        if case .homeLamp(let lamp) = item.content {
            let row = HStack(spacing: 12) {
                // `.lamp-orb` is 30 x 30; the orb's glow goes past it, as the web's box-shadow does.
                Color.clear
                    .frame(width: 30, height: 30)
                    .overlay {
                        Canvas { ctx, size in
                            let beat = lamp.orb == .flicker && !access.reduceMotion ? Loop.flicker(ms: t - item.at) : 1
                            OrbLook.draw(&ctx, at: CGPoint(x: size.width / 2, y: size.height / 2), scale: 0.8 * beat,
                                         fill: lamp.orb == .out ? .out : .lit, opacity: 1)
                        }
                        .frame(width: OrbLook.canvasSide(0.8 * 1.07), height: OrbLook.canvasSide(0.8 * 1.07))
                        .allowsHitTesting(false)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    RoleText(text: lamp.label, role: .meta, color: Palette.pearlFaint, align: .leading)
                    if !lamp.due, let line = lamp.forLine {
                        Text(verbatim: line)
                            .font(Faces.cormorant(15, italic: true))
                            .foregroundStyle(Palette.pearlDim)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            // `max-width: 16em`: as wide as it is, cut with an ellipsis past 240.
                            .frame(maxWidth: 15 * 16, alignment: .leading)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
            .padding(.vertical, 6)
            .padding(.leading, 8)
            .padding(.trailing, 18)
            Group {
                // `button.lamp-row` (due) has its hairline from the start; it answers once her choice is open.
                if lamp.due {
                    let c = HomeChoice.of(stage, item)
                    Button { if let c { stage.answer(c.prompt, c.reply) } } label: {
                        row.overlay(Capsule().strokeBorder(Palette.hairline(access), lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressFill())
                    .allowsHitTesting(c != nil)
                } else {
                    row
                }
            }
            .opacity(t >= (item.showAt ?? item.at) ? 1 : 0)
        }
    }
}

/// `.ask`: the quiet way in, italic, a hairline under it, at the foot of the screen.
struct AskEntryView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access

    var body: some View {
        if case .ask(let label) = item.content {
            // It fades in as any `.fade` does (ItemLook); until it is on it takes no taps (`.fade:not(.on)`).
            let on = item.flags[.on].map { $0 <= t } ?? false
            Button {
                if let c = HomeChoice.of(stage, item) { stage.answer(c.prompt, c.reply) }
            } label: {
                Text(verbatim: label)
                    .font(Faces.cormorant(19, italic: true))
                    .foregroundStyle(Palette.pearlDim)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 6)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline(access)).frame(height: 1) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(on)
        }
    }
}

/// The prompt a tap on a main-screen control answers: `clicked` with done, a `choose` with the control's place.
enum HomeChoice {
    static func of(_ stage: Stage, _ item: Item) -> (prompt: PromptID, reply: Reply)? {
        guard let p = stage.prompt(for: item) else { return nil }
        for (k, ref) in p.buttons.enumerated() where ref.item == item.id {
            if case .clicked = p.ask { return (p.id, .done) }
            return (p.id, .index(k))
        }
        if case .clicked(let i, _) = p.ask, i == item.id { return (p.id, .done) }
        return nil
    }
}

/// `button.lamp-row:active { background: rgba(234, 230, 221, .06) }`.
private struct PressFill: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Capsule().fill(Palette.pressed.opacity(configuration.isPressed ? 1 : 0)))
    }
}
