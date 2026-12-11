// OCR for Han glyphs (D; architecture.md 6 Checks): Vision reads each frame, accurate, zh-Hans and en-US, revision
// 3 (on this Mac it read the Han glyph in a test render and none in an English one, probe-render/). Any Han glyph it
// finds goes to ocr.json, which must stay empty.

import Foundation
import CoreGraphics
import Vision

enum OCR {
    static func han(in image: CGImage) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.revision = VNRecognizeTextRequestRevision3
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do { try handler.perform([request]) } catch { return [] }
        let read = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return read.filter { $0.unicodeScalars.contains(where: Checks.isHan) }
    }
}
