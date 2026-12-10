// MarkImage (E; architecture.md 3.12, map-look 3.18): the picture she keeps, 1080 x 1620, for the glyph the web
// composes for birth 1994-03-02, sealed 2026-12-10 (tools/vectors/mark.json, so the syllable is never typed by hand).
// The golden is E's own render, for the lead to review: ios/.snapshots/e/mark.png. It is a hash of the decoded pixels,
// so a different PNG encoder does not move it; a different drawing does.

import Testing
import Foundation
import CoreGraphics
import CryptoKit
import ImageIO
@testable import StillburnKit
import StillburnRules

private struct MarkVector: Decodable {
    struct Glyph: Decodable {
        let bija: String
        let lines: [Int]
        let moving: Int
        let natal: Int
        let label: String
        let day: String
        let stamp: String
    }

    let glyph: Glyph
    let mansionName: String
}

enum MarkFixture {
    /// The web's glyph and its star's name.
    static func load() throws -> (glyph: MarkGlyph, name: String) {
        let v = try Vectors.load("mark.json", as: MarkVector.self)
        let p = v.glyph.day.split(separator: "-").compactMap { Int($0) }
        let day = p.count == 3 ? DayKey(y: p[0], m: p[1], d: p[2]) : nil
        let g = MarkGlyph(bija: v.glyph.bija, lines: v.glyph.lines, moving: v.glyph.moving, natal: v.glyph.natal,
                          label: v.glyph.label, day: day, stamp: v.glyph.stamp)
        return (g, v.mansionName)
    }

    /// The glyph's syllable, from the web's vectors: never typed by hand.
    static func bija() throws -> String { try load().glyph.bija }
}

/// Decoded RGBA pixels, top row first.
struct PixelGrid {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init?(png: Data) {
        guard let src = CGImageSourceCreateWithData(png as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        self.init(img)
    }

    init?(_ img: CGImage) {
        let w = img.width, h = img.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ok = data.withUnsafeMutableBytes { buf -> Bool in
            guard let cg = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                     space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            cg.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        width = w
        height = h
        bytes = data
    }

    var sha256: String { SHA256.hash(data: Data(bytes)).map { String(format: "%02x", $0) }.joined() }

    /// (r, g, b) at a point, top left at the origin.
    func rgb(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
        let i = (y * width + x) * 4
        return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]))
    }
}

/// E's own render, reviewed by the lead (stream E report).
private let golden = "8edfcdb0237239fcb8d4be7eaf9815d2faec7af5231e3209871e71dad43f8cf4"

@Test func theMarkIsTheWebsSizeAndMatchesItsGolden() throws {
    let (glyph, name) = try MarkFixture.load()
    let png = try #require(MarkImage.png(glyph, starName: name))
    try FrameFiles.write(png, "mark.png")
    let px = try #require(PixelGrid(png: png))
    #expect(px.width == 1080)
    #expect(px.height == 1620)
    #expect(px.sha256 == golden)
}

@Test func theMarkIsDrawnTheSameEveryTime() throws {
    let (glyph, name) = try MarkFixture.load()
    let a = try #require(MarkImage.png(glyph, starName: name))
    let b = try #require(MarkImage.png(glyph, starName: name))
    #expect(a == b)
    let other = try #require(MarkImage.png(glyph, starName: "The Basket"))
    #expect(PixelGrid(png: other)?.sha256 != PixelGrid(png: a)?.sha256)
}

@Test func theMarkSitsWhereTheWebPutsIt() throws {
    let (glyph, name) = try MarkFixture.load()
    let png = try #require(MarkImage.png(glyph, starName: name))
    let px = try #require(PixelGrid(png: png))
    // The box at x2.7 from (135, 150): a unit point (u, v) is pixel (135 + 2.7u, 150 + 2.7v).
    func at(_ u: Double, _ v: Double) -> (r: Int, g: Int, b: Int) { px.rgb(Int(135 + 2.7 * u), Int(150 + 2.7 * v)) }
    // The moving line (the second from the bottom, whole) is cinnabar across the middle.
    #expect(glyph.moving == 2 && glyph.lines[1] == 1)
    let moving = at(150, 172 + 24 * 4 + 3.5)
    #expect(moving.r > 150 && moving.g < 90)
    // The bottom line is broken: dark at the centre, pearl at its ends.
    #expect(glyph.lines[0] == 0)
    let gap = at(150, 172 + 24 * 5 + 3.5)
    #expect(gap.r < 60)
    let end = at(150 - 50, 172 + 24 * 5 + 3.5)
    #expect(end.r > 180 && end.g > 170)
    // The seal's outer ring, cinnabar, at its rim; its centre is the syllable's, not the ground's.
    let rim = at(150 - 38, 74)
    #expect(rim.r > 120 && rim.g < 90)
    // The ground at a corner is the night lacquer.
    let corner = px.rgb(2, 2)
    #expect(corner.r < 20 && corner.g < 20 && corner.b < 24)
}
