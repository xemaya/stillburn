// Letters turned to points of light (E; fx.js dissolveToPoint), and the bundled faces as Core Text fonts for what E
// draws itself: the mark, the dissolving words, the seed syllable in its seal.
//
// The web draws the line of text into an offscreen canvas the size of its element, centred on a middle baseline,
// and keeps every third pixel, across and down, whose alpha is above 120 of 255. So does `points`.

import CoreGraphics
import CoreText
import Foundation
import SwiftUI

/// The bundled faces (Resources/Fonts), loaded from their files so a drawing does not depend on what is registered.
/// Variable fonts: the weight is the `wght` axis; Inter also follows its optical size as Chrome's auto sizing does.
enum Typeface: String {
    case cormorant = "CormorantGaramond-VF"
    case cormorantItalic = "CormorantGaramond-Italic-VF"
    case inter = "Inter-VF"
    case mono = "JetBrainsMono-VF"
    case deva = "NotoSerifDevanagari-VF"

    private static let wght = 0x7767_6874   // 'wght'
    private static let opsz = 0x6F70_737A   // 'opsz'
    private static var loaded: [Typeface: CTFontDescriptor] = [:]

    /// The face at `size` points and CSS weight `weight` (400 normal, 600 semibold). Without its file, D's named
    /// instance of the same family (Faces), which falls back to the system face of the same character.
    func font(_ size: CGFloat, weight: Double = 400) -> CTFont {
        guard let base = descriptor else { return Faces.ctFont(family, weight: Self.step(weight), size: Double(size)) }
        var axes: [NSNumber: NSNumber] = [NSNumber(value: Self.wght): NSNumber(value: weight)]
        if self == .inter { axes[NSNumber(value: Self.opsz)] = NSNumber(value: Double(min(32, max(14, size)))) }
        let d = CTFontDescriptorCreateCopyWithAttributes(base, [kCTFontVariationAttribute: axes] as CFDictionary)
        return CTFontCreateWithFontDescriptor(d, size, nil)
    }

    /// The family in Faces.
    var family: Faces.Family {
        switch self {
        case .cormorant: return .cormorant
        case .cormorantItalic: return .cormorantItalic
        case .inter: return .inter
        case .mono: return .mono
        case .deva: return .deva
        }
    }

    /// A CSS weight as Faces' weight steps.
    static func step(_ weight: Double) -> Font.Weight {
        weight >= 700 ? .bold : weight >= 600 ? .semibold : weight >= 500 ? .medium : weight <= 300 ? .light : .regular
    }

    private var descriptor: CTFontDescriptor? {
        if let d = Self.loaded[self] { return d }
        guard let url = Bundle.module.url(forResource: rawValue, withExtension: "ttf", subdirectory: "Fonts")
                ?? Bundle.module.url(forResource: rawValue, withExtension: "ttf"),
              let all = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let d = all.first else { return nil }
        Self.loaded[self] = d
        return d
    }
}

/// A line of text set in a Core Text font, with Chrome's letter-spacing (added after every character, the last too).
struct SetLine {
    let line: CTLine
    let width: CGFloat
    let ascent: CGFloat
    let descent: CGFloat

    init(_ text: String, font: CTFont, tracking: CGFloat = 0, color: CGColor = CGColor(gray: 1, alpha: 1)) {
        var attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        if tracking != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = tracking }
        line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        // With kern on every glyph Core Text counts the trailing space too, as Chrome's letterSpacing does.
        width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        ascent = CTFontGetAscent(font)
        descent = CTFontGetDescent(font)
    }

    /// Draws with the line's centre at `x` and its baseline placed as canvas `textBaseline` says, in a context whose y
    /// grows downwards (the caller flips nothing).
    func draw(in cg: CGContext, centreX x: CGFloat, y: CGFloat, baseline: Baseline) {
        let base: CGFloat
        switch baseline {
        case .alphabetic: base = y
        case .middle: base = y + (ascent - descent) / 2
        }
        cg.saveGState()
        cg.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        cg.textPosition = CGPoint(x: x - width / 2, y: base)
        CTLineDraw(line, cg)
        cg.restoreGState()
    }

    enum Baseline { case alphabetic, middle }
}

enum TextSampler {
    /// The web's sampling: every `stride` pixels across and down, where the line drawn white and centred in a canvas of
    /// `size` has alpha above 120. Points are in that canvas, top left at the origin.
    static func points(_ text: String, font: CTFont, tracking: CGFloat = 0, size: CGSize, stride: Int = 3) -> [CGPoint] {
        let w = Int(size.width.rounded(.up)), h = Int(size.height.rounded(.up))
        guard w > 0, h > 0, !text.isEmpty,
              let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                 space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        cg.translateBy(x: 0, y: CGFloat(h))
        cg.scaleBy(x: 1, y: -1)
        SetLine(text, font: font, tracking: tracking).draw(in: cg, centreX: CGFloat(w) / 2, y: CGFloat(h) / 2, baseline: .middle)
        guard let data = cg.data?.assumingMemoryBound(to: UInt8.self) else { return [] }
        var out: [CGPoint] = []
        for y in Swift.stride(from: 0, to: h, by: stride) {
            for x in Swift.stride(from: 0, to: w, by: stride) where data[(y * w + x) * 4 + 3] > 120 {
                out.append(CGPoint(x: x, y: y))
            }
        }
        return out
    }
}
