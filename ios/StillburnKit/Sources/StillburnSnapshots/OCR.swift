// OCR for Han glyphs (D; architecture.md 6 Checks): Vision reads each frame, accurate, zh-Hans and en-US, revision
// 3 (on this Mac it read the Han glyph in a test render and none in an English one, probe-render/). Any Han glyph it
// finds goes to ocr.json, which must stay empty.
//
// It reads the text Vision can read. Two things are painted over first, in the colour round them (Art), both seen on
// B's walks before they merged:
// - line drawings, which cannot be text: Vision took the lamp's foot under its bowl (glyphs.js `M26 53.5h12`, drawn
//   as the web draws it) for the Han numeral one, on the take frame;
// - Devanagari, which Vision does not read (zh-Hans and en-US only) and takes for Han: the seals' bija, the guardian
//   name's second line. It is staged only in guardian content (Content.allowsDevanagari), and the strings check reads
//   every staged string's code points, those included.
// The self-test proves the mask lands where it is told, and takes the colour round it.
//
// And a hit must hold up before it counts: the frame is read again, 1.5 times larger, and a hit counts only if Han is
// read again where it was. Vision, Han allowed, now and then takes faint Latin or bare ground for Han: the doors'
// empty arches for two numerals, the 3 of NIGHT 3 OF 7 for a glyph. Read larger, those come back as Latin or as
// nothing; a real glyph comes back. A confidence floor would not do: such misreads score 0.3 or 0.5, and so do most
// real glyphs. Measured on this Mac: of 143 real glyphs the first read found in frame-like renders (eight glyphs, 12 to
// 40 pt, pearl, faint, ink on paper, in a seal's ring, inside a line of Latin), the second kept 139; of 51 misreads on
// the walks' frames read without masks, it dropped all but six, and those six lie under masks (the seal's bija, the six
// bars). A crop of the hit, enlarged, kept only 103 to 122 of the 143: Vision often finds no line in a crop of one
// glyph. What is dropped is written to ocr-dropped.json, which does not fail the gate.

import Foundation
import CoreGraphics
import Vision
import StillburnFlow

enum OCR {
    /// What Vision said when its last read failed (nil after a read that worked): a failed read finds nothing, and the
    /// self-test says why.
    nonisolated(unsafe) static var lastError: Error?

    /// What Vision read as Han on a frame: the hits that held up when the frame was read again, larger, and those that
    /// did not.
    struct Reading {
        var held: [String] = []
        var dropped: [String] = []
    }

    /// How much larger the second read sees the frame.
    static let again: Double = 1.5

    /// The Han glyphs Vision reads on the frame and reads again on it larger.
    static func han(in image: CGImage, masking art: [CGRect] = [], scale: Double = 1) -> [String] {
        read(image, masking: art, scale: scale).held
    }

    static func read(_ image: CGImage, masking art: [CGRect] = [], scale: Double = 1) -> Reading {
        let seen = art.isEmpty ? image : (masked(image, art, scale: scale) ?? image)
        guard let first = hits(in: seen), !first.isEmpty else { return Reading() }
        // A second read that cannot be made holds every hit: the gate fails rather than lets one by.
        guard let larger = enlarged(seen, by: again), let second = hits(in: larger) else { return Reading(held: first.map(\.text)) }
        var reading = Reading()
        for hit in first {
            if second.contains(where: { $0.box.intersects(hit.box) }) {
                reading.held.append(hit.text)
            } else {
                reading.dropped.append(hit.text)
            }
        }
        return reading
    }

    /// The lines Vision reads that hold a Han glyph, each with the box of its Han run (its first Han glyph to its last),
    /// normalized: a box read on the larger frame lies where it lay on the first. Nil when Vision fails.
    static func hits(in image: CGImage) -> [(text: String, box: CGRect)]? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.revision = VNRecognizeTextRequestRevision3
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
            lastError = nil
        } catch {
            lastError = error
            return nil
        }
        let isHan = { (c: Character) in c.unicodeScalars.contains(where: Checks.isHan) }
        return (request.results ?? []).compactMap { line in
            guard let top = line.topCandidates(1).first, let lo = top.string.firstIndex(where: isHan),
                  let hi = top.string.lastIndex(where: isHan) else { return nil }
            let run = (try? top.boundingBox(for: lo..<top.string.index(after: hi)))?.boundingBox ?? line.boundingBox
            return (top.string, run)
        }
    }

    /// The image drawn `k` times larger, smoothly.
    static func enlarged(_ image: CGImage, by k: Double) -> CGImage? {
        let w = Int((Double(image.width) * k).rounded()), h = Int((Double(image.height) * k).rounded())
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    /// How far past a drawing's frame the paint reaches, in points: a lifted object rises 10 and grows 1.18 inside its
    /// 98 pt target, bobs 6, and glows.
    static let reach: Double = 6

    /// The image with each region (points, origin at the top left) painted over in the colour round it: per channel,
    /// the median of eight pixels just outside it (its corners and the middles of its sides), all read before any is
    /// painted. So the paint lies flat on whatever is under it, the night, a sheet or paper, and draws no box of its own
    /// for Vision to read.
    static func masked(_ image: CGImage, _ art: [CGRect], scale: Double) -> CGImage? {
        let w = image.width, h = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let row = ctx.bytesPerRow
        // In pixels, origin at the top left, as the bitmap's rows run.
        let boxes = art.map { r -> CGRect in
            let p = r.insetBy(dx: -reach, dy: -reach)
            return CGRect(x: p.minX * scale, y: p.minY * scale, width: p.width * scale, height: p.height * scale)
        }
        let fills = boxes.map { b -> CGColor in
            var around: [[UInt8]] = []
            for y in [b.minY - 2, b.midY, b.maxY + 1] {
                for x in [b.minX - 2, b.midX, b.maxX + 1] where x != b.midX || y != b.midY {
                    let i = min(max(Int(y), 0), h - 1) * row + min(max(Int(x), 0), w - 1) * 4
                    around.append([data[i], data[i + 1], data[i + 2], data[i + 3]])
                }
            }
            let mid = (0..<4).map { c -> Double in
                let v = around.map { Double($0[c]) }.sorted()
                return (v[3] + v[4]) / 2 / 255
            }
            let a = max(mid[3], 1.0 / 255)   // the rows hold premultiplied colour
            return CGColor(srgbRed: min(mid[0] / a, 1), green: min(mid[1] / a, 1), blue: min(mid[2] / a, 1), alpha: mid[3])
        }
        ctx.setBlendMode(.copy)
        for (b, fill) in zip(boxes, fills) {
            ctx.setFillColor(fill)
            ctx.fill(CGRect(x: b.minX, y: Double(h) - b.maxY, width: b.width, height: b.height))
        }
        return ctx.makeImage()
    }
}

/// What the OCR does not read on the stage: line drawings and Devanagari.
enum Art {
    /// An item left unread whole: one that draws no text (its content has no strings: the hexagram, the plate, the
    /// nights, the knot, the lights, an orb without its seal, a rule), the four objects (their names are VoiceOver's
    /// only), or guardian content in Devanagari (the seal, the orb's seal, the mark, the reading's bija mark). The plan
    /// and the guardian's name are read but for their parts.
    static func whole(_ c: Content) -> Bool {
        switch c {
        case .objects: return true
        case .plan, .guardianName: return false
        default: return c.strings.isEmpty || c.allowsDevanagari
        }
    }

    /// The parts left unread inside an item that is read: the plan's pictures (the lot, the stars and the lamp are
    /// drawings, the seal's bija is Devanagari), the small lot of the reading's lot line, and the guardian name's
    /// Devanagari line.
    static func parts(_ c: Content, id: Int) -> [String] {
        switch c {
        case .plan(let rows): return rows.indices.map { "\(id).icon\($0)" }
        case .readingPart(.lot): return ["\(id).lot"]
        case .guardianName: return ["\(id).deva"]
        default: return []
        }
    }

    /// Every such frame on the stage, in points, from the frames the render read back.
    static func regions(_ stage: Stage, boxes: [Int: CGRect], parts: [String: CGRect]) -> [CGRect] {
        var screens = stage.screens
        if let s = stage.sheet { screens.append(s.screen) }
        var out: [CGRect] = []
        for s in screens {
            for it in s.items {
                if whole(it.content), let r = boxes[it.id] { out.append(r) }
                out += self.parts(it.content, id: it.id).compactMap { parts[$0] }
            }
        }
        return out.filter { $0.width > 0 && $0.height > 0 }
    }
}
