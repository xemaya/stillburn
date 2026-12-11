// PlateView (E; architecture.md 3.12, map-look 3.17): the guardian's plate, min(70vw, 330) wide (min(62vw, 270) on a
// short screen), 896:1200, dimmed until it wakes. Over it, the haze she wipes away; then the eyes she touches open.
//
// What it reads: the content (guardian, eyes in % of the plate, haze); the item's progress (the share of haze wiped,
// or of eyes opened); `awake` (the filter lifts over 2.4 s, a warm glow over 2 s), `small` (min(42vw, 190), 1.2 s),
// `closeup` (the image scales x2.8 about the point between the eyes, 1.5 s) and `zoom` motions or posts (to any
// scale, the way back included), `glint` (both eyes flash and go, 1.6 s), `done` (every eye open). The eyes show while
// the close-up is on. Answers `wipe` and `eyes` with `.done`.

import SwiftUI
import ImageIO
import StillburnRules
import StillburnFlow

struct PlateView: View, GestureScene {
    static let gestures = ["wipe", "eyes"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics
    @Environment(\.access) private var access
    @State private var haze: HazeGrid?
    @State private var eyes: EyesModel?

    var body: some View {
        let spec = PlateLook.spec(item)
        let size = PlateLook.size(metrics: metrics, item: item, t: t)
        let zoom = PlateLook.zoom(stage: stage, item: item, t: t)
        let face = EyesModel.face(of: spec.eyes)
        let look = PlateLook.appearing(spec: spec, item: item, t: t)
        let glow = Ease.css(Since.k(t, from: item.flags[.awake], ms: 2000))
        return ZStack {
            // Its glow (css .plate img.glow): the engraving itself, blurred and warmed, so the light follows the lines.
            PlateLook.image(spec.guardian)
                .frame(width: size.width, height: size.height)
                .colorMultiply(Palette.glowTint)
                .blur(radius: 14)
                .opacity(0.3 * glow)
            PlateLook.image(spec.guardian)
                .grayscale(look.gray)
                .colorMultiply(Color(white: look.bright))
                .frame(width: size.width, height: size.height)
                .scaleEffect(zoom, anchor: UnitPoint(x: face.x / 100, y: face.y / 100))
            if spec.haze {
                let grid = haze ?? PlateLook.replay(width: size.width, height: size.height, cleared: item.progress?.value ?? 0)
                Canvas { ctx, _ in PlateLook.drawHaze(&ctx, grid: grid) }
                    .frame(width: size.width, height: size.height)
                    .opacity(1 - PlateLook.hazeLifted(item, t: t))
                    .allowsHitTesting(false)
            }
            if PlateLook.eyesShown(stage: stage, item: item, spec: spec, t: t) {
                eyesLayer(spec: spec, size: size, zoom: zoom)
            }
        }
        .frame(width: size.width, height: size.height)
        .opacity(look.opacity)
        // The light goes out past the card into the dark, so it is drawn over the card, unclipped.
        .overlay(alignment: .topLeading) { AppearLight(stage: stage, item: item, t: t, guardian: spec.guardian, card: size) }
        // A card not yet seen will appear with its light: open the light's video now (fx.js preloadLight).
        .onAppear { if item.flags[.appearing] == nil && item.flags[.awake] == nil { _ = LightRecord.of(spec.guardian) } }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in touch(v, size: size) }
                .onEnded { _ in lift() },
            including: open == nil ? .subviews : .all)
        .gestureAccess(stage: stage, item: item, t: t)
    }

    private func eyesLayer(spec: PlateSpec, size: CGSize, zoom: Double) -> some View {
        let opened = PlateLook.opened(item: item, live: eyes, count: spec.eyes.count)
        let glint = item.flags[.glint].map { t >= $0 ? Since.k(t, from: $0, ms: 1600) : -1 } ?? -1
        let beat = access.reduceMotion ? (scale: 1.0, opacity: 1.0) : Loop.pulse(ms: (t - item.at) * stage.clock.pace.factor, period: 1900)
        return ZStack {
            ForEach(spec.eyes.indices, id: \.self) { i in
                let p = PlateLook.eyePoint(spec.eyes, i, zoom: zoom, size: size)
                PlateLook.eye(open: opened.contains(i), beat: beat, glint: access.reduceMotion ? -1 : glint)
                    .position(x: p.x, y: p.y)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    private var open: Prompt? {
        guard let p = stage.prompt(for: item), stage.clock.now >= p.armAt else { return nil }
        switch p.ask {
        case .wipe, .eyes: return p
        default: return nil
        }
    }

    private func touch(_ v: DragGesture.Value, size: CGSize) {
        guard let p = open else { return }
        let at = Point2(x: v.location.x, y: v.location.y)
        switch p.ask {
        case .wipe:
            var g = haze ?? HazeGrid(width: size.width, height: size.height)
            guard !g.finished else { return }
            if !g.pressed { stage.press(p.id, .down) }
            let measured: Bool
            if g.pressed { measured = g.move(to: at) } else { g.press(at: at); measured = false }
            haze = g
            if measured { report(p, g) }
        case .eyes(_, let count):
            guard v.translation == .zero else { return }   // a touch, not a drag
            let spec = PlateLook.spec(item)
            var m = eyes ?? EyesModel(points: spec.eyes.indices.map {
                PlateLook.eyePoint(spec.eyes, $0, zoom: EyesModel.zoom, size: size)
            }.map { Point2(x: $0.x, y: $0.y) })
            if let i = m.tap(at) {
                eyes = m
                stage.press(p.id, .pick(i))
                stage.press(p.id, .progress(Double(m.opened.count) / Double(max(1, count))))
                if m.done { stage.answer(p.id, .done) }
            } else {
                eyes = m
            }
        default:
            break
        }
    }

    private func lift() {
        guard let p = open, case .wipe = p.ask, var g = haze, g.pressed else { return }
        _ = g.lift()
        haze = g
        stage.press(p.id, .up)
        report(p, g)
    }

    /// The share wiped goes to the stage; at 55 % the wipe is done.
    private func report(_ p: Prompt, _ g: HazeGrid) {
        stage.press(p.id, .progress(g.cleared))
        if g.finished { stage.answer(p.id, .done) }
    }
}

enum PlateLook {
    static func spec(_ item: Item) -> PlateSpec {
        if case .plate(let p) = item.content { return p }
        return PlateSpec(guardian: .amitabha, eyes: [], haze: false)
    }

    /// The plate's size; `small` shrinks it over 1.2 s (`ease`).
    /// The card coming up out of the dark as its light goes out (css .plate.unseen / .appearing): unseen it is not
    /// there; from `appearing` it comes up over 3.6 s, and its engraving goes from grey and dim (grayscale .5,
    /// brightness .3) to itself over 4.2 s, starting .4 s later. A plate woken without appearing is simply there.
    static func appearing(spec: PlateSpec, item: Item, t: StageMS) -> (opacity: Double, gray: Double, bright: Double) {
        guard let at = item.flags[.appearing] else {
            return item.flags[.awake] == nil ? (0, 0.5, 0.3) : (1, 0, 1)
        }
        let show = Ease.css(Since.k(t, from: at, ms: 3600))
        let clear = Ease.css(Since.k(t, from: at + 400, ms: 4200))
        return (show, 0.5 * (1 - clear), 0.3 + 0.7 * clear)
    }

    static func size(metrics m: Metrics, item: Item, t: StageMS) -> CGSize {
        let full = m.compact ? min(m.vw(62), 270) : min(m.vw(70), 330)
        let small = min(m.vw(42), 190)
        let w = full + (small - full) * Ease.css(Since.k(t, from: item.flags[.small], ms: 1200))
        return CGSize(width: w, height: w * 1200 / 896)
    }

    /// The image's scale: the close-up (`closeup`, 1.5 s) or the latest zoom, on cubic-bezier(.4, 0, .2, 1).
    static func zoom(stage: Stage, item: Item, t: StageMS) -> Double {
        var events: [(at: StageMS, ms: StageMS, scale: Double)] = []
        if let at = item.flags[.closeup] { events.append((at, 1500, EyesModel.zoom)) }
        for run in item.motion { if case .zoom(_, let s) = run.motion { events.append((run.at, run.ms, s)) } }
        for post in stage.fx.posted { if case .zoom(let i, _, let s, let ms) = post.fx, i == item.id { events.append((post.at, ms, s)) } }
        let past = events.filter { $0.at <= t }.sorted { $0.at < $1.at }
        guard let last = past.last else { return 1 }
        let from = past.count > 1 ? past[past.count - 2].scale : 1
        return from + (last.scale - from) * Ease.bezier(0.4, 0, 0.2, 1, Since.k(t, from: last.at, ms: last.ms))
    }

    /// An eye's place in points, moved apart by the zoom about the point between the eyes.
    static func eyePoint(_ eyes: [Point2], _ i: Int, zoom: Double, size: CGSize) -> CGPoint {
        let p = EyesModel.zoomed(eyes, zoom: zoom)[i]
        return CGPoint(x: p.x / 100 * size.width, y: p.y / 100 * size.height)
    }

    static func eyesShown(stage: Stage, item: Item, spec: PlateSpec, t: StageMS) -> Bool {
        guard !spec.eyes.isEmpty, !spec.haze else { return false }
        if let at = item.flags[.closeup], at <= t { return true }
        if let p = stage.prompt(for: item), case .eyes = p.ask { return true }
        return false
    }

    /// The eyes open: live, the ones she touched; else as many as the progress says, in order; all once `done`.
    static func opened(item: Item, live: EyesModel?, count: Int) -> Set<Int> {
        if item.flags[.done] != nil { return Set(0..<count) }
        if let live { return Set(live.opened) }
        let n = Int(((item.progress?.value ?? 0) * Double(count)).rounded())
        return Set(0..<min(count, max(0, n)))
    }

    /// app.css .eye: a 13 pt ring pulsing every 1.9 s; open, an 8 pt cinnabar dot; the glint: x2.2 and white-hot at
    /// 30 %, then x.4 and gone (1.6 s, `ease`).
    @ViewBuilder
    static func eye(open: Bool, beat: (scale: Double, opacity: Double), glint: Double) -> some View {
        if glint >= 1 {
            EmptyView()
        } else if open {
            let g = glint < 0 ? 0 : glint
            let up = g < 0.3 ? Ease.css(g / 0.3) : 1 - Ease.css((g - 0.3) / 0.7)
            let scale = g < 0.3 ? 1 + 1.2 * Ease.css(g / 0.3) : 2.2 - 1.8 * Ease.css((g - 0.3) / 0.7)
            let fade = g < 0.3 ? 1 : 1 - Ease.css((g - 0.3) / 0.7)
            Circle()
                .fill(Palette.mix(Palette.cinnabar, Palette.glint, up))
                .frame(width: 8, height: 8)
                .shadow(color: Palette.mix(Palette.cinnabar, Palette.glintRing, up, opacity: 0.55 + 0.25 * up), radius: 8 + 4 * up)
                .scaleEffect(scale)
                .opacity(fade)
        } else {
            Circle()
                .strokeBorder(Palette.pearl.opacity(0.6), lineWidth: 1)
                .frame(width: 13, height: 13)
                .shadow(color: Palette.warm.opacity(0.16), radius: 5)
                .scaleEffect(beat.scale)
                .opacity(beat.opacity)
        }
    }

    /// The haze goes (1 s, `ease`) once the wipe is done: the progress reaching 55 %.
    static func hazeLifted(_ item: Item, t: StageMS) -> Double {
        guard let p = item.progress, p.value >= HazeGrid.need, p.at <= t else { return 0 }
        return Ease.css(Since.k(t, from: p.at, ms: 1000))
    }

    /// For a fixed stage time: a stroke back and forth from the top until as much is clear as the progress says.
    static func replay(width: Double, height: Double, cleared target: Double) -> HazeGrid {
        var g = HazeGrid(width: width, height: height)
        guard target > 0, width > 0, height > 0 else { return g }
        let row = g.brush * 1.2
        var y = row / 2
        var forward = true
        g.press(at: Point2(x: row / 2, y: y))
        stroke: while y < height + row {
            let xs = Array(stride(from: row / 2, through: width - row / 2, by: g.brush * HazeGrid.step))
            for x in forward ? xs : xs.reversed() {
                _ = g.move(to: Point2(x: x, y: y))
                if g.cleared >= target { break stroke }
            }
            y += row
            forward.toggle()
        }
        _ = g.lift()
        return g
    }

    /// fx.js haze: the veil, its 140 soft clouds, then her strokes cut out with a soft round brush.
    static func drawHaze(_ ctx: inout GraphicsContext, grid g: HazeGrid) {
        ctx.drawLayer { l in
            l.fill(Path(CGRect(x: 0, y: 0, width: g.width, height: g.height)), with: .color(Palette.haze))
            for c in g.clouds {
                let p = CGPoint(x: c.x, y: c.y)
                l.fill(Path.circle(p, c.r), with: .radialGradient(Gradient(colors: [c.light ? Palette.hazeLight : Palette.hazeDark, Palette.hazeClear]),
                                                                center: p, startRadius: 0, endRadius: c.r))
            }
            var cut = l
            cut.blendMode = .destinationOut
            for s in g.stamps {
                let p = CGPoint(x: s.x, y: s.y)
                cut.fill(Path.circle(p, g.brush), with: .radialGradient(Gradient(colors: [Color.black.opacity(HazeGrid.centre), Color.black.opacity(0)]),
                                                                      center: p, startRadius: 0, endRadius: g.brush))
            }
        }
    }

    private static var plates: [GuardianKey: CGImage] = [:]

    /// The guardian's plate (Resources/Plates), filling its frame.
    static func image(_ g: GuardianKey) -> some View {
        Group {
            if let cg = cgImage(g) {
                Image(decorative: cg, scale: 1).resizable().aspectRatio(contentMode: .fill)
            } else {
                Palette.night
            }
        }
    }

    static func cgImage(_ g: GuardianKey) -> CGImage? {
        if let c = plates[g] { return c }
        // The web's cards (web/img/plates): the engraving on a transparent ground, so the night shows between its lines.
        guard let url = Bundle.module.url(forResource: g.rawValue, withExtension: "png", subdirectory: "Plates")
                ?? Bundle.module.url(forResource: g.rawValue, withExtension: "png"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        plates[g] = img
        return img
    }
}
