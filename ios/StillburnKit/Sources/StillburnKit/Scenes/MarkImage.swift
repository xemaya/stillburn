// The mark as a picture to keep (E; architecture.md 3.12, map-look 3.18; mark.js markImage): PNG 1080 x 1620, the
// night ground with a warm glow, the mark at x2.7 (top 150), the stamp above it and "STILLBURN" at the foot.
//
// The star's name is Rules.mansionName(natal) uppercased (mark.js:134), A's; `starName` overrides it (MarkImageTests
// draw another star's name to see that it shows). The golden is E's own reviewed render, of the glyph A's
// Compose.markOf makes for birth 1994-03-02, sealed 2026-12-10: Core Graphics cannot match the browser's canvas byte
// for byte.

import Foundation
import CoreGraphics
import CoreText
import ImageIO
import StillburnRules

public enum MarkImage {
    public static let width = 1080
    public static let height = 1620

    public static func png(_ m: MarkGlyph, starName: String? = nil) -> Data? {
        guard let img = image(m, starName: starName ?? Rules.mansionName(m.natal)) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out as CFMutableData, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, img, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    /// The picture, drawn as markImage draws it.
    static func image(_ m: MarkGlyph, starName: String) -> CGImage? {
        let w = width, h = height
        guard let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                 space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        cg.translateBy(x: 0, y: CGFloat(h))
        cg.scaleBy(x: 1, y: -1)
        cg.setFillColor(MarkLook.rgb(0x0B0C0E))
        cg.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let colors = [MarkLook.rgb(0xF2E2C4, 0.10), MarkLook.rgb(0xF2E2C4, 0)] as CFArray
        if let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1]) {
            cg.drawRadialGradient(glow, startCenter: CGPoint(x: 540, y: 760), startRadius: 20,
                                  endCenter: CGPoint(x: 540, y: 760), endRadius: 760,
                                  options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        let s = 2.7
        MarkLook.draw(m, name: starName, in: cg, s: s, ox: 540 - MarkLook.W / 2 * s, oy: 150, lit: 1, clipWidth: Double(w))
        SetLine(m.stamp.uppercased(), font: Typeface.mono.font(30), tracking: 9, color: MarkLook.rgb(0xEAE6DD, 0.55))
            .draw(in: cg, centreX: 540, y: 108, baseline: .alphabetic)
        SetLine("STILLBURN", font: Typeface.mono.font(22), tracking: 8, color: MarkLook.rgb(0xEAE6DD, 0.28))
            .draw(in: cg, centreX: 540, y: 1560, baseline: .alphabetic)
        return cg.makeImage()
    }
}

/// mark.js drawMark, in Core Graphics: the stroke of light, the seal and its syllable, the lot, her star and its name.
/// Units are the web's 300 x 470 box.
enum MarkLook {
    static let W = 300.0
    static let H = 470.0
    static let spineX = 150.0
    static let spineTop = 26.0
    static let spineBottom = 448.0
    static let sealY = 74.0
    static let sealR = 38.0
    static let hexTop = 172.0
    static let hexGap = 24.0
    static let hexWidth = 124.0
    static let hexThick = 7.0
    static let starY = 382.0
    static let starR = 11.0

    static func rgb(_ hex: UInt32, _ a: Double = 1) -> CGColor {
        CGColor(srgbRed: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: a)
    }

    /// Where the light has reached, `lit` of the way down the stroke.
    static func litY(_ lit: Double) -> Double { spineTop + (spineBottom - spineTop) * lit }

    /// Draws the mark in `cg` (y down), its box scaled by `s` with its corner at (ox, oy): faint all over, then bright
    /// down to `lit`, clipped as the web clips it (the whole width, down to the lit line).
    static func draw(_ m: MarkGlyph, name: String, in cg: CGContext, s: Double, ox: Double, oy: Double, lit: Double, clipWidth: Double) {
        pass(m, name: name, in: cg, s: s, ox: ox, oy: oy, bright: false)
        guard lit > 0 else { return }
        cg.saveGState()
        cg.clip(to: CGRect(x: 0, y: 0, width: clipWidth, height: oy + litY(lit) * s))
        pass(m, name: name, in: cg, s: s, ox: ox, oy: oy, bright: true)
        cg.restoreGState()
    }

    private static func pass(_ m: MarkGlyph, name: String, in cg: CGContext, s: Double, ox: Double, oy: Double, bright: Bool) {
        let pearl = rgb(0xEAE6DD)
        let cinnabar = rgb(0xC8372D)
        cg.saveGState()
        cg.translateBy(x: ox, y: oy)
        cg.scaleBy(x: s, y: s)
        cg.setAlpha(bright ? 1 : 0.16)
        if bright {
            cg.setShadow(offset: .zero, blur: 10 * s, color: rgb(0xF2E2C4, 0.55))
        } else {
            cg.setShadow(offset: .zero, blur: 0, color: nil)
        }
        cg.setLineCap(.round)

        // The stroke of light, broken where the seal, the lot and the star sit.
        cg.setStrokeColor(pearl)
        cg.setLineWidth(1.4)
        let gaps: [(Double, Double)] = [(spineTop, sealY - sealR - 6), (sealY + sealR + 6, hexTop - 14),
                                        (hexTop + hexGap * 5 + hexThick + 14, starY - starR - 8), (starY + starR + 8, spineBottom)]
        for (a, b) in gaps {
            cg.move(to: CGPoint(x: spineX, y: a))
            cg.addLine(to: CGPoint(x: spineX, y: b))
        }
        cg.strokePath()

        // The seal, with the guardian's seed syllable.
        cg.setStrokeColor(cinnabar)
        cg.setLineWidth(3)
        cg.addEllipse(in: CGRect(x: spineX - sealR, y: sealY - sealR, width: sealR * 2, height: sealR * 2))
        cg.strokePath()
        cg.setLineWidth(1)
        let inner = sealR - 6
        cg.addEllipse(in: CGRect(x: spineX - inner, y: sealY - inner, width: inner * 2, height: inner * 2))
        cg.strokePath()
        SetLine(m.bija, font: Typeface.deva.font(30, weight: 600), color: cinnabar)
            .draw(in: cg, centreX: spineX, y: sealY + 3, baseline: .middle)

        // The six lines, bottom first; the moving line in cinnabar.
        let x0 = spineX - hexWidth / 2
        for (i, whole) in m.lines.enumerated() {
            let y = hexTop + hexGap * Double(5 - i)
            cg.setFillColor(i + 1 == m.moving ? cinnabar : pearl)
            if whole != 0 {
                cg.fill(CGRect(x: x0, y: y, width: hexWidth, height: hexThick))
            } else {
                let part = hexWidth * 0.41
                cg.fill(CGRect(x: x0, y: y, width: part, height: hexThick))
                cg.fill(CGRect(x: x0 + hexWidth - part, y: y, width: part, height: hexThick))
            }
        }

        // Her star, four points of light, and its name.
        cg.setFillColor(pearl)
        for k in 0..<8 {
            let a = Double.pi / 4 * Double(k) - Double.pi / 2
            let r = k % 2 == 1 ? starR * 0.28 : starR
            let p = CGPoint(x: spineX + cos(a) * r, y: starY + sin(a) * r)
            if k == 0 { cg.move(to: p) } else { cg.addLine(to: p) }
        }
        cg.closePath()
        cg.fillPath()
        SetLine(name.uppercased(), font: Typeface.mono.font(10), tracking: 3, color: pearl)
            .draw(in: cg, centreX: spineX + 1.5, y: starY + 34, baseline: .middle)
        cg.restoreGState()
    }
}
