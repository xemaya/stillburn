// The mark as a picture to keep (E; architecture.md 3.12): 1080 x 1620, "STILLBURN". MarkGlyph carries the bija and
// the star. S0 stub: the declaration only.
//
// It needs A (S0 review E7): the star's name is Rules.mansionName(natal) uppercased (mark.js:134) and the glyph comes
// from Compose.markOf, both A's and trapping until A lands. Until then MarkImageTests build the MarkGlyph by hand and
// hand the name in. The golden hash is E's own reviewed render: Core Graphics cannot match the browser canvas byte
// for byte.

import Foundation
import StillburnRules

public enum MarkImage {
    public static func png(_ m: MarkGlyph) -> Data? { fatalError("stream E") }
}
