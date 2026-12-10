// S0 PLACEHOLDER for ios/tools/make-words.mjs (stream A), which replaces this whole file with web/js/glyphs.js as
// data (architecture.md 2.2, 4.1). Hand-written by S0 from glyphs.js on 2026-12-10 (S0 review A7), so D's object
// drawings and E's seal, glyph and hexagram scenes compile and draw against the names A generates to. The eye points
// and the seed syllables are GuardianWords' (3.4); the lot's six lines are drawn from Lot (3.3), not from here.

import Foundation

/// One line drawing of glyphs.js, in its own square box (the SVG viewBox): path data and circles, stroked with round
/// caps and joins, never filled.
public struct Glyph: Equatable, Sendable {
    /// The side of the viewBox: 64 for the objects.
    public let box: Double
    /// nil: the current colour (pearl, or whatever the view sets); otherwise a CSS hex colour.
    public let stroke: String?
    public let width: Double
    /// Every `<path d="...">`, in order, as SVG path data.
    public let paths: [String]
    public let circles: [GlyphCircle]

    public init(box: Double, stroke: String?, width: Double, paths: [String], circles: [GlyphCircle]) {
        self.box = box
        self.stroke = stroke
        self.width = width
        self.paths = paths
        self.circles = circles
    }
}

public struct GlyphCircle: Equatable, Sendable {
    public let cx: Double
    public let cy: Double
    public let r: Double
    public init(cx: Double, cy: Double, r: Double) { self.cx = cx; self.cy = cy; self.r = r }
}

/// glyphs.js OBJECT_SVG: the four objects of the warm close.
public enum OBJECT_SVG {
    public static subscript(_ o: WarmObject) -> Glyph {
        switch o {
        case .lamp:
            return Glyph(box: 64, stroke: nil, width: 1.25, paths: [
                "M32 9c3.6 5.2 5.8 8.4 5.8 12.2a5.8 5.8 0 0 1-11.6 0C26.2 17.4 28.4 14.2 32 9z",
                "M32 27v6",
                "M17 35h30c-.6 8.2-6.8 13.6-15 13.6S17.6 43.2 17 35z",
                "M26 53.5h12",
            ], circles: [])
        case .key:
            return Glyph(box: 64, stroke: nil, width: 1.25, paths: [
                "M27.8 27.8 52 52",
                "M45.5 45.5 51 40",
                "M40.5 40.5 45 36",
            ], circles: [GlyphCircle(cx: 21, cy: 21, r: 9.5), GlyphCircle(cx: 21, cy: 21, r: 3.2)])
        case .thread:
            return Glyph(box: 64, stroke: "#C8372D", width: 1.4, paths: [
                "M8 46c7-1 9-14 17-17 7-2.6 13 4 9.6 9.4-3.4 5.4-12.6 1.6-9.2-6.4C29 23.6 41 20 46.5 25.5 51 30 52 38 57 40",
            ], circles: [])
        case .paper:
            return Glyph(box: 64, stroke: nil, width: 1.25, paths: [
                "M12 20.5 32 13l20 7.5v24L32 52l-20-7.5z",
                "M32 13v39",
                "M18 27.5l8 3M18 33.5l8 3",
            ], circles: [])
        }
    }
}

/// glyphs.js seal(): a rough cinnabar ring round the seed syllable, in a 120 x 120 box centred at (60, 60).
public enum SEAL {
    public static let box: Double = 120
    public static let centre: Double = 60
    public static let colour = "#C8372D"
    /// The disc (filled by CSS: `.seal .disc`) and the outer ring drawn on its edge.
    public static let disc: Double = 54
    public static let ringWidth: Double = 4.5
    /// The inner ring.
    public static let inner: Double = 47
    public static let innerWidth: Double = 1
    public static let innerOpacity: Double = 0.7
    /// The hold's progress ring: from the top, clockwise; setProgress(p) draws 2 pi 63 p of it.
    public static let progress: Double = 63
    /// The roughening filter: feTurbulence fractalNoise, base frequency 1.1, 2 octaves, seed 7; displacement 2.6.
    public static let roughFrequency: Double = 1.1
    public static let roughOctaves = 2
    public static let roughSeed = 7
    public static let roughScale: Double = 2.6
}
