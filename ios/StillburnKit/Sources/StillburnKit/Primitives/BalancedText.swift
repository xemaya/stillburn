// Text layouts SwiftUI lacks (D; map-look 1.2, 3.4).
//
// BalancedText is CSS `text-wrap: balance`: the lines are broken at the narrowest width that keeps the same number of
// lines, and each line is still centred in the full box, so the box keeps the width the column gives it.
//
// LineText sets text line by line on a CSS line box smaller than SwiftUI's own line (the title at 1.02, the reading's
// block name at 1.08, the sheets' titles at 1.15), where `lineSpacing` cannot go below zero. Words are laid out one by
// one, greedily as the browser breaks them, each line `lineBox` tall with its glyphs centred in it (half-leading).

import SwiftUI
import CoreText

/// `text-wrap: balance` for one subview, usually a wrapping Text: its height is measured at narrower and narrower
/// widths, and it is placed at the narrowest that keeps the height it has at the full width, centred.
struct BalancedText: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let s = subviews.first else { return .zero }
        let size = s.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: Self.finite(proposal.width) ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let s = subviews.first else { return }
        let w = Self.narrowest(bounds.width) { s.sizeThatFits(ProposedViewSize(width: $0, height: nil)).height }
        s.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: ProposedViewSize(width: w, height: nil))
    }

    /// The narrowest width, to a quarter point, at which `height` is still what it is at `full`.
    static func narrowest(_ full: Double, height: (Double) -> Double) -> Double {
        guard full.isFinite, full > 1 else { return full }
        let h0 = height(full)
        var lo = 0.0, hi = full
        while hi - lo > 0.25 {
            let mid = (lo + hi) / 2
            if height(mid) <= h0 + 0.5 { hi = mid } else { lo = mid }
        }
        return hi
    }

    static func finite(_ x: CGFloat?) -> Double? {
        guard let x, x.isFinite else { return nil }
        return Double(x)
    }
}

/// CSS `width: fit-content` under a `max-width`, as every text box of a centred screen is (a flex column centring its
/// children): as wide as the content on one line, but no wider than the room offered or `max`, and text that wraps
/// gets all of that room, as a block box does. The content is placed in the box by `align`.
struct FitContent: Layout {
    var max: Double?
    var align: TextAlignment = .center

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let s = subviews.first else { return .zero }
        let w = Self.width(room: BalancedText.finite(proposal.width), max: max, ideal: Double(s.sizeThatFits(.unspecified).width))
        return CGSize(width: w, height: s.sizeThatFits(ProposedViewSize(width: w, height: nil)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let s = subviews.first else { return }
        let p = ProposedViewSize(width: bounds.width, height: nil)
        switch align {
        case .leading: s.place(at: bounds.origin, anchor: .topLeading, proposal: p)
        case .trailing: s.place(at: CGPoint(x: bounds.maxX, y: bounds.minY), anchor: .topTrailing, proposal: p)
        default: s.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: p)
        }
    }

    /// min(max-content, room, max).
    static func width(room: Double?, max: Double?, ideal: Double) -> Double {
        Swift.min(ideal, room ?? .infinity, max ?? .infinity)
    }
}

/// Text on a CSS line box smaller than SwiftUI's line, set word by word. Read as one element by VoiceOver.
struct LineText: View {
    let text: String
    let role: TextRole
    var color: Color = Palette.pearl
    var align: TextAlignment = .center
    var balanced = false

    @Environment(\.access) private var access

    var body: some View {
        let bold = access.boldText
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        WordFlow(lineBox: role.lineBox(bold: bold), space: Faces.width(" ", role.ctFont(bold: bold), kerning: role.kerning),
                 align: align, balanced: balanced) {
            ForEach(words.indices, id: \.self) { i in
                Text(verbatim: words[i])
                    .font(role.font(bold: bold))
                    .tracking(role.kerning)
                    .foregroundStyle(color)
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// Words broken into lines greedily at the width given (or balanced), each line `lineBox` tall.
struct WordFlow: Layout {
    var lineBox: Double
    var space: Double
    var align: TextAlignment
    var balanced: Bool

    struct Cache { var widths: [Double] }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(widths: subviews.map { Double($0.sizeThatFits(.unspecified).width) })
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = makeCache(subviews: subviews) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let limit = BalancedText.finite(proposal.width) ?? .infinity
        let lines = Self.lines(cache.widths, space: space, width: limit)
        let used = lines.map { Self.width(of: $0, cache.widths, space) }.max() ?? 0
        return CGSize(width: limit.isFinite ? limit : used, height: Double(lines.count) * lineBox)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        var width = Double(bounds.width)
        if balanced {
            width = BalancedText.narrowest(width) { Double(Self.lines(cache.widths, space: space, width: $0).count) }
        }
        for (k, line) in Self.lines(cache.widths, space: space, width: width).enumerated() {
            let lw = Self.width(of: line, cache.widths, space)
            var x: Double
            switch align {
            case .leading: x = Double(bounds.minX)
            case .trailing: x = Double(bounds.maxX) - lw
            default: x = Double(bounds.midX) - lw / 2
            }
            let y = Double(bounds.minY) + (Double(k) + 0.5) * lineBox
            for i in line {
                subviews[i].place(at: CGPoint(x: x, y: y), anchor: .leading, proposal: .unspecified)
                x += cache.widths[i] + space
            }
        }
    }

    /// Greedy breaking, as browsers do: a word goes on the line if it fits, else starts the next one.
    static func lines(_ widths: [Double], space: Double, width: Double) -> [[Int]] {
        var out: [[Int]] = []
        var line: [Int] = []
        var used = 0.0
        for (i, w) in widths.enumerated() {
            if line.isEmpty {
                line = [i]
                used = w
            } else if used + space + w <= width + 0.01 {
                line.append(i)
                used += space + w
            } else {
                out.append(line)
                line = [i]
                used = w
            }
        }
        if !line.isEmpty { out.append(line) }
        return out
    }

    static func width(of line: [Int], _ widths: [Double], _ space: Double) -> Double {
        line.reduce(0) { $0 + widths[$1] } + space * Double(max(0, line.count - 1))
    }
}

extension Faces {
    /// The advance of `s` in `font` with `kerning` points after each character, as CSS letter-spacing adds it.
    public static func width(_ s: String, _ font: CTFont, kerning: Double = 0) -> Double {
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTKernAttributeName as String): kerning,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
        return Double(CTLineGetTypographicBounds(line, nil, nil, nil))
    }
}
