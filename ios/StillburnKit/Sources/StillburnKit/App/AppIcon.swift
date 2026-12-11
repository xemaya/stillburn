// The app icon candidate (D; Q24 option (a), "a lit lamp in the night"): the web's own lamp line drawing in pearl on
// the night ground, its flame warm, no gold. `swift run StillburnSnapshots --icon` renders it to app-icon.png and
// `ios/make-icon.sh --install` copies it into the asset catalogue; until the product owner chooses (Q24's default
// keeps icon-1024.png), nothing installs it.

import SwiftUI
import StillburnRules

public struct AppIconView: View {
    public init() {}

    public var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                RadialGradient(colors: [Palette.groundCentre, Palette.groundMiddle, Palette.groundEdge], center: UnitPoint(x: 0.5, y: 0.42),
                               startRadius: 0, endRadius: s * 0.72)
                // The light the flame throws, mineral and low: ember fading to nothing.
                RadialGradient(colors: [Palette.ember.opacity(0.30), Palette.ember.opacity(0)], center: UnitPoint(x: 0.5, y: 0.30),
                               startRadius: 0, endRadius: s * 0.34)
                GlyphShape(glyph: OBJECT_SVG[.lamp], colour: Palette.pearl, scale: 1.6)
                    .frame(width: s * 0.62, height: s * 0.62)
                    .shadow(color: Palette.ember.opacity(0.35), radius: s * 0.02)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}
