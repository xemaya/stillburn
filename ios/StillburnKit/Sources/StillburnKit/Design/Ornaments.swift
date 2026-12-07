import SwiftUI
import CoreText

/// A syllable set in the exact middle of its frame.
///
/// Devanagari hangs from a headline and sits high in its line box, so centring
/// the text box leaves the letters visibly off. This places the syllable by
/// the ink it actually draws.
struct CentredGlyph: View {
    let text: String
    let size: CGFloat
    /// The paper colour at this opacity.
    var opacity: Double = 0.94

    var body: some View {
        Canvas { ctx, area in
            let colour = CGColor(srgbRed: 0xF3 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0, alpha: opacity)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): SBFont.devaFont(size),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): colour,
            ]))
            // Ink bounds, measured from the start of the baseline with y upward.
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            ctx.withCGContext { cg in
                cg.saveGState()
                cg.translateBy(x: 0, y: area.height)
                cg.scaleBy(x: 1, y: -1)
                cg.textMatrix = .identity
                cg.textPosition = CGPoint(x: area.width / 2 - ink.midX, y: area.height / 2 - ink.midY)
                CTLineDraw(line, cg)
                cg.restoreGState()
            }
        }
        .accessibilityHidden(true)
    }
}

/// A gilt rim: a line of foil with a hairline inside it. Used wherever a
/// circle frames something, so no circle on a page is a bare stroke.
struct GiltRim: View {
    var weight: CGFloat = 1.2
    /// How far inside the foil line the hairline runs.
    var gap: CGFloat = 3.5

    var body: some View {
        ZStack {
            Circle().strokeBorder(Palette.foil, lineWidth: weight)
            Circle().strokeBorder(Palette.gilt.opacity(0.42), lineWidth: 0.5).padding(gap)
        }
    }
}

/// The Guardian's seed syllable on its moon disc: a faint glow, a gilt rim,
/// and a string of beads around it with a larger one at each quarter.
struct BijaMedallion: View {
    let syllable: String
    let diameter: CGFloat

    var body: some View {
        Medallion(diameter: diameter) { CentredGlyph(text: syllable, size: diameter * 0.4) }
    }
}

/// The reader's sign as a medallion: its own stars inside the same gilt rim
/// and beads the Guardian's syllable wears.
struct SignMedallion: View {
    let mansion: Mansion
    let diameter: CGFloat

    var body: some View {
        Medallion(diameter: diameter) {
            MansionStars(mansion: mansion).frame(width: diameter * 0.4, height: diameter * 0.4)
        }
    }
}

/// The gilt rim and ring of beads a medallion is set in.
struct Medallion<Centre: View>: View {
    let diameter: CGFloat
    @ViewBuilder var centre: () -> Centre

    private let beads = 32

    var body: some View {
        let bead = max(1.6, diameter * 0.028)
        ZStack {
            Circle().fill(RadialGradient(colors: [Palette.pearl.opacity(0.13), Palette.pearl.opacity(0.02)],
                                         center: .center, startRadius: 0, endRadius: diameter * 0.42))
                .padding(diameter * 0.09)
            GiltRim(weight: max(1, diameter * 0.018), gap: diameter * 0.05)
                .padding(diameter * 0.09)
            ForEach(0..<beads, id: \.self) { i in
                let marker = i % (beads / 4) == 0
                Circle().fill(marker ? Palette.giltLight : Palette.gilt.opacity(0.8))
                    .frame(width: marker ? bead * 1.9 : bead, height: marker ? bead * 1.9 : bead)
                    .offset(y: -diameter / 2 + bead)
                    .rotationEffect(.degrees(Double(i) * 360 / Double(beads)))
            }
            centre()
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

/// The page's one quiet line: where things stand, or what the next touch does.
/// Every page speaks it in the same voice, at a weight that can be read.
struct QuietLine: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(SBFont.display(16, italic: true)).foregroundStyle(Palette.paper.opacity(0.84))
            .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.8)
            .frame(minHeight: 26)
    }
}

/// Words that can be touched. Pearl, where a line that only speaks is paper.
struct TextLink: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).font(SBFont.display(16, italic: true))
                .foregroundStyle(Palette.pearl.opacity(0.9))
                .frame(minHeight: 26).padding(.horizontal, 12).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
