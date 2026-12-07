import SwiftUI
import CoreText
import ImageIO

/// The rubbings the chart is laid on: the stone ring and the star disc inside
/// it. Each is paper-coloured with the rubbing's brightness as its alpha, so
/// it lies on lacquer like chalk on stone.
enum CompassArt {
    private static func load(_ name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    static let disc = load("star-disc")
    static let band = load("wheel-band")
}

public extension EnvironmentValues {
    /// True when motion should be shown at rest in its end state (headless snapshots).
    @Entry var stillburnAtRest = false
}

/// Each mansion's own stars, as the old charts draw them: dots joined by
/// lines. Coordinates run from -1 to 1 with y downward; every stroke is a run
/// of joined stars, and a stroke of one point is a star standing alone.
/// Simplified from the traditional figures (the Wings have twenty-two stars
/// in full), but each keeps its recognisable shape.
enum MansionFigure {
    static func strokes(_ mansion: Mansion) -> [[CGPoint]] {
        all[mansion.rawValue].map { $0.map { CGPoint(x: $0.0, y: $0.1) } }
    }

    private static let all: [[[(Double, Double)]]] = [
        // the Cluster: seven stars, a small dipper
        [[(-0.6, 0.3), (-0.2, 0.5), (0.2, 0.3), (0.1, -0.1), (-0.3, -0.2), (-0.6, 0.3)], [(0.1, -0.1), (0.6, -0.5), (0.8, -0.15)]],
        // the Net: a fork
        [[(-0.7, -0.7), (-0.35, -0.25), (0, 0.15), (0, 0.75)], [(0.7, -0.7), (0.4, -0.3), (0, 0.15)], [(0.4, -0.3), (0.8, -0.1)]],
        // the Beak
        [[(-0.4, 0.3), (0, -0.4), (0.4, 0.3), (-0.4, 0.3)]],
        // the Three: the belt between shoulders and knees
        [[(-0.6, -0.8), (-0.3, 0), (-0.7, 0.8)], [(0.6, -0.8), (0.3, 0), (0.7, 0.8)], [(-0.3, 0), (0, 0), (0.3, 0)]],
        // the Well: the character itself
        [[(-0.35, -0.8), (-0.35, -0.25), (-0.35, 0.25), (-0.35, 0.8)], [(0.35, -0.8), (0.35, -0.25), (0.35, 0.25), (0.35, 0.8)],
         [(-0.35, -0.25), (0.35, -0.25)], [(-0.35, 0.25), (0.35, 0.25)]],
        // the Ghost: four stars round a cloud
        [[(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5), (-0.5, -0.5)], [(0, 0)]],
        // the Willow
        [[(-0.7, -0.5), (-0.4, -0.75), (0, -0.7), (0.35, -0.45), (0.5, -0.05), (0.45, 0.35), (0.25, 0.65), (0, 0.85)]],
        // the Star
        [[(-0.2, -0.85), (0, -0.45), (0.1, 0), (0, 0.4), (-0.3, 0.7)], [(0.1, 0), (0.5, -0.15)], [(0.1, 0), (-0.4, 0.1)]],
        // the Bow
        [[(-0.85, 0), (-0.4, 0), (0, -0.5), (0.4, 0), (0.85, 0)], [(-0.4, 0), (0, 0.5), (0.4, 0)]],
        // the Wings
        [[(-0.85, -0.3), (-0.5, 0.1), (-0.2, -0.2), (0, 0.3), (0.2, -0.2), (0.5, 0.1), (0.85, -0.3)], [(0, 0.3), (0, 0.75)],
         [(-0.2, -0.2), (0, -0.6), (0.2, -0.2)]],
        // the Chariot
        [[(-0.55, -0.4), (0.5, -0.6), (0.65, 0.45), (-0.4, 0.55), (-0.55, -0.4)]],
        // the Horn
        [[(-0.1, -0.7), (0.1, 0.7)]],
        // the Neck
        [[(-0.6, 0.4), (-0.25, -0.2), (0.25, -0.3), (0.65, 0.25)]],
        // the Root
        [[(0, -0.75), (0.5, 0), (0, 0.75), (-0.5, 0), (0, -0.75)]],
        // the Chamber
        [[(-0.15, -0.8), (0.05, -0.3), (0, 0.25), (0.2, 0.8)]],
        // the Heart
        [[(-0.45, -0.55), (0.1, 0), (-0.25, 0.65)]],
        // the Tail
        [[(-0.5, -0.85), (-0.45, -0.45), (-0.35, -0.05), (-0.15, 0.35), (0.15, 0.6), (0.5, 0.6), (0.7, 0.3), (0.65, -0.05), (0.4, -0.15)]],
        // the Basket
        [[(-0.6, -0.5), (0.6, -0.5), (0.35, 0.5), (-0.35, 0.5), (-0.6, -0.5)]],
        // the Ladle
        [[(-0.8, -0.5), (-0.4, -0.2), (0, 0), (0.1, 0.5), (0.6, 0.55), (0.65, 0.05), (0, 0)]],
        // the Maiden
        [[(-0.4, -0.6), (0.3, -0.35), (-0.2, 0.15), (0.4, 0.65)]],
        // the Void
        [[(0, -0.7), (0, 0.7)]],
        // the Rooftop
        [[(-0.65, 0.4), (0, -0.5), (0.65, 0.4)]],
        // the Hall, with its outbuildings
        [[(-0.3, -0.75), (-0.3, 0.75)], [(0.2, -0.35), (0.5, -0.15)], [(0.2, 0.3), (0.5, 0.5)]],
        // the Wall
        [[(0.25, -0.75), (0.25, 0.75)], [(-0.35, 0)]],
        // the Stride
        [[(0, -0.85), (0.45, -0.5), (0.6, 0), (0.4, 0.5), (0, 0.85), (-0.4, 0.5), (-0.6, 0), (-0.45, -0.5), (0, -0.85)]],
        // the Tether
        [[(-0.5, 0.35), (0, -0.1), (0.55, -0.45)]],
        // the Granary
        [[(-0.45, -0.35), (0.45, -0.35), (0, 0.5), (-0.45, -0.35)]],
    ]
}

/// One mansion's stars on their own: the reader's sign as an emblem.
struct MansionStars: View {
    let mansion: Mansion
    var opacity: Double = 0.94

    var body: some View {
        Canvas { ctx, area in
            let ink = CGColor(srgbRed: 0xF3 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0, alpha: opacity)
            let line = CGColor(srgbRed: 0xF3 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0, alpha: opacity * 0.55)
            let strokes = MansionFigure.strokes(mansion)
            // The figure is fitted to the frame by its own extent, so a mansion
            // of two stars sits as large as one of nine.
            let all = strokes.flatMap { $0 }
            let xs = all.map(\.x), ys = all.map(\.y)
            let midX = ((xs.min() ?? 0) + (xs.max() ?? 0)) / 2, midY = ((ys.min() ?? 0) + (ys.max() ?? 0)) / 2
            let spanX = max(0.6, (xs.max() ?? 0) - (xs.min() ?? 0)), spanY = max(0.6, (ys.max() ?? 0) - (ys.min() ?? 0))
            let dot = max(1.4, min(area.width, area.height) * 0.05)
            let k = min((area.width - dot * 2) / spanX, (area.height - dot * 2) / spanY)
            func place(_ p: CGPoint) -> CGPoint {
                CGPoint(x: area.width / 2 + (p.x - midX) * k, y: area.height / 2 + (p.y - midY) * k)
            }
            ctx.withCGContext { cg in
                cg.setStrokeColor(line)
                cg.setLineWidth(max(0.7, dot * 0.36))
                cg.setLineJoin(.round)
                for stroke in strokes where stroke.count > 1 {
                    cg.move(to: place(stroke[0]))
                    for p in stroke.dropFirst() { cg.addLine(to: place(p)) }
                }
                cg.strokePath()
                cg.setFillColor(ink)
                for p in all {
                    let q = place(p)
                    cg.fillEllipse(in: CGRect(x: q.x - dot, y: q.y - dot, width: dot * 2, height: dot * 2))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The ring of the twenty-seven mansions: each one's stars, and its Sanskrit
/// mark outside them, set round the circle like the rings of a geomancer's compass.
/// `head` is at the top and the rest follow clockwise, as the moon goes.
struct MansionRing: View {
    let head: Mansion
    /// The mansion the moon is in. Nil draws every mansion alike (the cover).
    var day: Mansion?

    // As fractions of the ring's radius. The stone band runs from 0.579 to 0.965.
    static let figures: CGFloat = 0.70
    static let glyphs: CGFloat = 0.885
    static let step = 2 * Double.pi / 27

    var body: some View {
        Canvas { ctx, area in
            let r = min(area.width, area.height) / 2
            let centre = CGPoint(x: area.width / 2, y: area.height / 2)
            ctx.withCGContext { cg in
                draw(in: cg, centre: centre, r: r)
            }
        }
        .accessibilityHidden(true)
    }

    private func ink(_ alpha: Double) -> CGColor {
        CGColor(srgbRed: 0xF3 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0, alpha: alpha)
    }

    private func draw(in cg: CGContext, centre: CGPoint, r: CGFloat) {
        // The ring between the stars and their names, and the walls between mansions.
        cg.setStrokeColor(ink(0.16))
        cg.setLineWidth(max(0.5, r * 0.003))
        cg.strokeEllipse(in: CGRect(x: centre.x - r * 0.835, y: centre.y - r * 0.835, width: r * 1.67, height: r * 1.67))
        for i in 0..<27 {
            let a = (Double(i) + 0.5) * Self.step - .pi / 2
            cg.move(to: CGPoint(x: centre.x + r * 0.835 * cos(a), y: centre.y + r * 0.835 * sin(a)))
            cg.addLine(to: CGPoint(x: centre.x + r * 0.94 * cos(a), y: centre.y + r * 0.94 * sin(a)))
        }
        cg.strokePath()

        for i in 0..<27 {
            let mansion = head.advanced(by: i)
            let own = day != nil && i == 0
            let todays = mansion == day
            let strength = day == nil ? 0.92 : (own ? 1 : (todays ? 0.95 : 0.5))
            let a = Double(i) * Self.step - .pi / 2
            let out = CGPoint(x: cos(a), y: sin(a)), along = CGPoint(x: -sin(a), y: cos(a))
            let scale: CGFloat = own ? 1.28 : (todays ? 1.12 : 1)
            let halfW = r * 0.062 * scale, halfH = r * 0.082 * scale
            func place(_ p: CGPoint) -> CGPoint {
                let d = r * Self.figures - p.y * halfH
                return CGPoint(x: centre.x + out.x * d + along.x * p.x * halfW,
                               y: centre.y + out.y * d + along.y * p.x * halfW)
            }

            if todays, !own {
                // The moon's light on the mansion it stands in.
                let at = place(.zero)
                let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [
                    CGColor(srgbRed: 0xC9 / 255.0, green: 0xE7 / 255.0, blue: 0xE2 / 255.0, alpha: 0.34),
                    CGColor(srgbRed: 0xC9 / 255.0, green: 0xE7 / 255.0, blue: 0xE2 / 255.0, alpha: 0),
                ] as CFArray, locations: [0, 1])
                if let glow {
                    cg.drawRadialGradient(glow, startCenter: at, startRadius: 0, endCenter: at, endRadius: r * 0.15, options: [])
                }
            }

            let strokes = MansionFigure.strokes(mansion)
            cg.setStrokeColor(ink(0.5 * strength))
            cg.setLineWidth(max(0.5, r * 0.004) * scale)
            cg.setLineJoin(.round)
            for stroke in strokes where stroke.count > 1 {
                cg.move(to: place(stroke[0]))
                for p in stroke.dropFirst() { cg.addLine(to: place(p)) }
            }
            cg.strokePath()
            cg.setFillColor(ink(strength))
            let dot = max(0.9, r * 0.0095) * scale
            for p in strokes.flatMap({ $0 }) {
                let q = place(p)
                cg.fillEllipse(in: CGRect(x: q.x - dot, y: q.y - dot, width: dot * 2, height: dot * 2))
            }

            glyph(mansion.mark, in: cg, at: CGPoint(x: centre.x + out.x * r * Self.glyphs, y: centre.y + out.y * r * Self.glyphs),
                  angle: a + .pi / 2, size: r * 0.054 * (own ? 1.15 : 1), alpha: day == nil ? 0.9 : (own || todays ? 0.96 : 0.46))
        }
    }

    /// One mark, its head turned outward, placed by the ink it draws.
    private func glyph(_ text: String, in cg: CGContext, at point: CGPoint, angle: Double, size: CGFloat, alpha: Double) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): SBFont.devaFont(size),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink(alpha),
        ]))
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        cg.saveGState()
        cg.translateBy(x: point.x, y: point.y)
        cg.rotate(by: angle)
        cg.scaleBy(x: 1, y: -1)
        cg.textMatrix = .identity
        cg.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
        CTLineDraw(line, cg)
        cg.restoreGState()
    }
}

/// The sky as the old East drew it: the turning stars in the middle, and
/// round them the twenty-seven mansions of the moon. The reader's own mansion
/// is at the top under a cinnabar mark; a pearl on the rim shows where the
/// moon is, and the arc between them is the day's reading.
struct SkyChart: View {
    let natal: Mansion
    let day: Mansion
    let diameter: CGFloat

    @State private var spin: Double = 0
    @State private var settled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.stillburnAtRest) private var atRest

    // Measured from the band image, as fractions of the chart's radius.
    static let innerRim: CGFloat = 0.579

    private var steps: Int { Sukuyo.steps(from: natal, to: day) }
    /// Where the pearl rests. On the reader's own day it sits just beside
    /// the cinnabar mark instead of covering it.
    private var pearlAngle: Double { steps == 0 ? 5 : Double(steps) * 360 / 27 }

    var body: some View {
        let r = diameter / 2
        let arrived = settled || atRest
        ZStack {
            if let disc = CompassArt.disc {
                Image(decorative: disc, scale: 1).resizable()
                    .frame(width: diameter * Self.innerRim * 1.02, height: diameter * Self.innerRim * 1.02)
                    .rotationEffect(.degrees(spin))
            }
            if let band = CompassArt.band {
                Image(decorative: band, scale: 1).resizable()
                    .frame(width: diameter, height: diameter)
            }
            // Lacquer over the band's grain, so the stars read against it.
            Circle().strokeBorder(Palette.urushi.opacity(0.62), lineWidth: r * 0.345).padding(r * 0.052)   // checker: a wash over the band, not a frame

            MansionRing(head: natal, day: day)
                .frame(width: diameter, height: diameter)

            // How far the moon has gone on from the reader's mansion.
            Circle().trim(from: 0, to: arrived ? CGFloat(steps) / 27 : 0)
                .stroke(Palette.pearl.opacity(0.9), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-2)

            // The reader's mark: a dot of cinnabar on the rim above their mansion.
            Circle().fill(Palette.cinnabar)
                .frame(width: max(7, r * 0.045), height: max(7, r * 0.045))
                .offset(y: -r - 2)

            // The moon. It travels round the rim to where it stands today.
            pearl(max(11, r * 0.07))
                .offset(y: -r - 2)
                .rotationEffect(.degrees(arrived ? pearlAngle : 0))
                .opacity(arrived ? 1 : 0)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(steps == 0
            ? "The twenty-seven mansions of the moon. Yours, \(natal.plainName), is at the top, and the moon is in it today."
            : "The twenty-seven mansions of the moon. Yours, \(natal.plainName), is at the top. The moon is in \(day.plainName), \(steps) on from yours.")
        .onAppear {
            if reduceMotion {
                settled = true
            } else {
                withAnimation(.timingCurve(0.3, 0.6, 0.2, 1, duration: 2.2).delay(0.35)) { settled = true }
                withAnimation(.linear(duration: 420).repeatForever(autoreverses: false)) { spin = 360 }
            }
        }
    }

    private func pearl(_ d: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Palette.pearl, Color(hex: 0x6F8583)],
                                 center: UnitPoint(x: 0.36, y: 0.3), startRadius: 0, endRadius: d * 0.62))
            .frame(width: d, height: d)
            .shadow(color: Palette.pearl.opacity(0.55), radius: d * 0.45)
            .shadow(color: .black.opacity(0.6), radius: 2, y: 1)
    }
}
