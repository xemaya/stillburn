// PlateView (E; architecture.md 3.12, map-look 3.17): the guardian's card, min(70vw, 330) wide (min(62vw, 270) on a
// short screen), 896:1200. It comes up out of its own light (opening.js 51d7779): not there until `appearing`, then
// up over 3.6 s as the light seeps from its engraving (AppearLight); `awake` warms its glow over 2 s; `small`
// shrinks it to min(42vw, 190) over 1.2 s. Nothing on it takes a touch.

import SwiftUI
import ImageIO
import StillburnRules
import StillburnFlow

struct PlateView: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics

    var body: some View {
        let spec = PlateLook.spec(item)
        let size = PlateLook.size(metrics: metrics, item: item, t: t)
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
        }
        .frame(width: size.width, height: size.height)
        .opacity(look.opacity)
        // The light goes out past the card into the dark, so it is drawn over the card, unclipped.
        .overlay(alignment: .topLeading) { AppearLight(stage: stage, item: item, t: t, guardian: spec.guardian, card: size) }
        // A card not yet seen will appear with its light: open the light's video now (fx.js preloadLight).
        .onAppear { if item.flags[.appearing] == nil && item.flags[.awake] == nil { _ = LightRecord.of(spec.guardian) } }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: spec.guardian.rawValue))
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
