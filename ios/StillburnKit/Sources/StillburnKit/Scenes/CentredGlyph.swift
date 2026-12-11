// A seed syllable set in the exact middle of its frame (E; map-look 3.9, from the old Design/Ornaments.swift).
// Devanagari hangs from a headline and sits high in its line box, so centring the text box leaves the letters visibly
// off; the web nudges it down 4 pt. This places the syllable by the ink it actually draws.

import SwiftUI
import CoreText

struct CentredGlyph: View {
    let text: String
    let size: CGFloat
    /// CSS weight: 600 in the seal.
    var weight: Double = 600
    var color: Color = Palette.cinnabar

    var body: some View {
        Canvas { ctx, area in
            let ink = color.resolve(in: ctx.environment).cgColor
            ctx.withCGContext { cg in
                CentredGlyph.draw(text, size: size, weight: weight, color: ink, in: cg, rect: CGRect(origin: .zero, size: area))
            }
        }
        .accessibilityHidden(true)
    }

    /// Draws the syllable with its ink centred in `rect`, in a context whose y grows downwards.
    static func draw(_ text: String, size: CGFloat, weight: Double, color: CGColor, in cg: CGContext, rect: CGRect) {
        let line = SetLine(text, font: Typeface.deva.font(size, weight: weight), color: color).line
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        cg.saveGState()
        cg.translateBy(x: rect.minX, y: rect.maxY)
        cg.scaleBy(x: 1, y: -1)
        cg.textMatrix = .identity
        cg.textPosition = CGPoint(x: rect.width / 2 - ink.midX, y: rect.height / 2 - ink.midY)
        CTLineDraw(line, cg)
        cg.restoreGState()
    }
}
