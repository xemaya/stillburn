// A flare, for when light arrives (E; fx.js flare): a soft disc that grows from .6 to 1.6 of its radius while it fades
// from .9 to nothing, over the use's duration (FlareUse: radius, colour, ms, from map-look 4.5).

import SwiftUI

enum Flare {
    /// Draws the flare `k` of the way through (0...1) at `p`.
    static func draw(_ ctx: inout GraphicsContext, at p: CGPoint, r: Double, color: Color, k: Double) {
        guard k >= 0, k < 1 else { return }
        let radius = r * (0.6 + k)
        var layer = ctx
        layer.opacity = (1 - k) * 0.9
        let fade = Color(.sRGB, red: 1, green: 244 / 255.0, blue: 222 / 255.0, opacity: 0)
        layer.fill(Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)),
                   with: .radialGradient(Gradient(colors: [color, fade]), center: p, startRadius: 0, endRadius: radius))
    }

    /// A colour as the web writes it, `#RRGGBB`.
    static func color(_ hex: String) -> Color {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0xFFF4DE
        return Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255,
                     blue: Double(v & 0xFF) / 255, opacity: 1)
    }
}
