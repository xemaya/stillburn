// A flare, for when light arrives (E; fx.js flare): a soft disc that grows from .6 to 1.6 of its radius while it fades
// from .9 to nothing, over the use's duration (FlareUse: radius, colour, ms, from map-look 4.5). Its colour, and the
// colour words turn to as they dissolve, are the Palette's names for the web's strings (FlareUse.color,
// DissolveStyle.color); ParticlesTests holds the two to each other.

import SwiftUI
import StillburnFlow

enum Flare {
    /// Draws the flare `k` of the way through (0...1) at `p`.
    static func draw(_ ctx: inout GraphicsContext, at p: CGPoint, r: Double, color: Color, k: Double) {
        guard k >= 0, k < 1 else { return }
        let radius = r * (0.6 + k)
        var layer = ctx
        layer.opacity = (1 - k) * 0.9
        layer.fill(Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)),
                   with: .radialGradient(Gradient(colors: [color, Palette.flare.opacity(0)]), center: p, startRadius: 0,
                                         endRadius: radius))
    }

    /// A flare's colour (FlareUse.color, `#RRGGBB` as the web writes it), by its Palette name.
    static func color(_ use: FlareUse) -> Color {
        switch use {
        case .star, .theirStar, .birth, .lamp, .callBack, .dust, .dustDrift: return Palette.flare
        case .eye: return Palette.flareEye
        case .stampSeal, .stampMatter, .stampVow: return Palette.cinnabar
        case .gift, .mark: return Palette.flareGift
        case .gold: return Palette.gold
        }
    }

    /// The colour words turn to as they dissolve (DissolveStyle.color), by its Palette name.
    static func color(_ style: DissolveStyle) -> Color { style == .vow ? Palette.vowLight : Palette.light }
}
