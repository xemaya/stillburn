// The type roles of map-look 1.2 (D): face, size, CSS line height, tracking, case and measure, one value per role, so
// every size and spacing of text on screen comes from here. Sizes that follow the viewport (`clamp(.., vw, ..)`) and
// the short-screen rules (`max-height: 700px`) are functions of the Metrics.
//
// CSS sets a line box of `line-height x size` and centres the glyphs in it (half-leading). SwiftUI gives a line the
// face's ascent and descent rounded to the point (Faces.lineHeight), so a role adds the difference between lines
// (`lineSpacing`) and half of it above the first line and below the last (`padding`). Where the CSS box is smaller
// than SwiftUI's line (the title, the reading's block name, the sheets' titles), lines are set one by one
// (LineText), because SwiftUI ignores a negative line spacing.

import SwiftUI

public struct TextRole: Equatable, Sendable {
    public var family: Faces.Family
    public var weight: Font.Weight
    public var size: Double
    /// CSS `line-height` as a multiple of the size; nil is `normal`, the face's own line.
    public var lineHeight: Double?
    /// CSS `letter-spacing` in em.
    public var tracking: Double
    /// CSS `text-transform: uppercase`.
    public var uppercase: Bool
    /// CSS `max-width`, in points.
    public var maxWidth: Double?

    public init(_ family: Faces.Family, _ size: Double, weight: Font.Weight = .regular, lineHeight: Double? = nil,
                tracking: Double = 0, uppercase: Bool = false, maxWidth: Double? = nil) {
        self.family = family
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.uppercase = uppercase
        self.maxWidth = maxWidth
    }

    /// The weight drawn: one step heavier under Bold Text.
    public func drawnWeight(bold: Bool) -> Font.Weight { bold ? Faces.bolder(weight) : weight }

    public func font(bold: Bool = false) -> Font { Faces.font(family, weight: drawnWeight(bold: bold), size: size) }

    public func ctFont(bold: Bool = false) -> CTFont { Faces.ctFont(family, weight: drawnWeight(bold: bold), size: size) }

    /// SwiftUI's own line at this size.
    public func naturalLine(bold: Bool = false) -> Double { Faces.lineHeight(family, weight: drawnWeight(bold: bold), size: size) }

    /// The CSS line box.
    public func lineBox(bold: Bool = false) -> Double { lineHeight.map { $0 * size } ?? naturalLine(bold: bold) }

    /// CSS leading: what goes between two lines; half of it sits above the first line and below the last.
    public func leading(bold: Bool = false) -> Double { lineBox(bold: bold) - naturalLine(bold: bold) }

    /// Letter-spacing in points.
    public var kerning: Double { tracking * size }

    /// The text as CSS shows it (`text-transform`).
    public func shown(_ s: String) -> String { uppercase ? s.uppercased() : s }

    public func with(size: Double) -> TextRole { var r = self; r.size = size; return r }
    public func with(maxWidth: Double?) -> TextRole { var r = self; r.maxWidth = maxWidth; return r }
    public func with(weight: Font.Weight) -> TextRole { var r = self; r.weight = weight; return r }
}

// MARK: - The roles (map-look 1.2), at their CSS values

extension TextRole {
    /// `.voice`: Cormorant italic clamp(24, 6.5vw, 31), 23 on a short screen; 1.3; .005em; max 16.5em; balanced.
    public static func voice(_ m: Metrics) -> TextRole {
        let size = m.compact ? 23 : m.clamp(24, vw: 6.5, 31)
        return TextRole(.cormorantItalic, size, lineHeight: 1.3, tracking: 0.005, maxWidth: 16.5 * size)
    }

    /// `.voice.small`: clamp(21, 5.6vw, 26) (it outranks the short-screen 23).
    public static func voiceSmall(_ m: Metrics) -> TextRole { voice(m).sized(m.clamp(21, vw: 5.6, 26)) }

    /// `.slot.talk .voice`: the lamp room's line, clamp(20, 5.3vw, 24) whatever its class.
    public static func voiceTalk(_ m: Metrics) -> TextRole { voice(m).sized(m.clamp(20, vw: 5.3, 24)) }

    /// `.matter`: Cormorant clamp(25, 6.8vw, 31); 1.28; max 15em; balanced.
    public static func matter(_ m: Metrics) -> TextRole {
        let size = m.clamp(25, vw: 6.8, 31)
        return TextRole(.cormorant, size, lineHeight: 1.28, maxWidth: 15 * size)
    }

    /// `.title`: Cormorant 500 clamp(36, 10vw, 46); 1.02.
    public static func title(_ m: Metrics) -> TextRole { TextRole(.cormorant, m.clamp(36, vw: 10, 46), weight: .medium, lineHeight: 1.02) }

    /// `.meta`: Mono 10.5; 1.7; .22em; uppercase.
    public static let meta = TextRole(.mono, 10.5, lineHeight: 1.7, tracking: 0.22, uppercase: true)
    /// The reading's last line: a meta at 9 px (reading.js:184).
    public static let metaSmall = TextRole(.mono, 9, lineHeight: 1.7, tracking: 0.22, uppercase: true)
    /// `.note`: Inter 12.5; 1.5; max 26em.
    public static let note = TextRole(.inter, 12.5, lineHeight: 1.5, maxWidth: 26 * 12.5)
    /// `.hint`: Mono 10; .24em; uppercase.
    public static let hint = TextRole(.mono, 10, tracking: 0.24, uppercase: true)
    /// `.btn`: Inter 500 11.5; .22em; uppercase.
    public static let button = TextRole(.inter, 11.5, weight: .medium, tracking: 0.22, uppercase: true)
    /// `.corner`: Mono 9.5; .2em; uppercase.
    public static let corner = TextRole(.mono, 9.5, tracking: 0.2, uppercase: true)
    /// `.door .label`: Mono 10; .2em; uppercase.
    public static let doorLabel = TextRole(.mono, 10, tracking: 0.2, uppercase: true)
    /// `.deva`: Noto Serif Devanagari 15; .05em.
    public static let deva = TextRole(.deva, 15, tracking: 0.05)
    /// `.anchor`: Cormorant italic 19.
    public static let anchor = TextRole(.cormorantItalic, 19)
    /// `.card`: Cormorant 22; 1.2.
    public static let card = TextRole(.cormorant, 22, lineHeight: 1.2)
    /// `textarea.tell`: Cormorant 23; 1.38.
    public static let tell = TextRole(.cormorant, 23, lineHeight: 1.38)
    /// `input.gift`: Cormorant 21.
    public static let gift = TextRole(.cormorant, 21)
    /// `input.gift::placeholder`: Cormorant italic 21.
    public static let giftPlaceholder = TextRole(.cormorantItalic, 21)
    /// `input.code`: the gate's invitation code.
    public static let code = TextRole(.mono, 20, tracking: 0.3, uppercase: true)
    /// `.giftline`: Cormorant 21; 1.35.
    public static let giftLine = TextRole(.cormorant, 21, lineHeight: 1.35)
    /// `.datebox select`: Mono 16; .08em.
    public static let dateSelect = TextRole(.mono, 16, tracking: 0.08)
    /// `.date-big`: Mono 22; .2em; uppercase.
    public static let dateBig = TextRole(.mono, 22, tracking: 0.2, uppercase: true)
    /// `.paperline`: Cormorant 22; 1.35.
    public static let paperLine = TextRole(.cormorant, 22, lineHeight: 1.35)
    /// `.plan-row p`: Cormorant 19.5; 1.36.
    public static let planRow = TextRole(.cormorant, 19.5, lineHeight: 1.36)
    /// `.reading .poem`: Cormorant italic 19.5; 1.35; max 19em.
    public static let poem = TextRole(.cormorantItalic, 19.5, lineHeight: 1.35, maxWidth: 19 * 19.5)
    /// `.reading .blockname`: Cormorant 500 clamp(29, 8vw, 36); 1.08; max 12em; balanced.
    public static func blockName(_ m: Metrics) -> TextRole {
        let size = m.clamp(29, vw: 8, 36)
        return TextRole(.cormorant, size, weight: .medium, lineHeight: 1.08, maxWidth: 12 * size)
    }
    /// `.reading .verdict`: Cormorant 19.5, 18 on a short screen; 1.42; max 19em; each sentence a block 8 apart.
    public static func verdict(_ m: Metrics) -> TextRole {
        let size: Double = m.compact ? 18 : 19.5
        return TextRole(.cormorant, size, lineHeight: 1.42, maxWidth: 19 * size)
    }
    /// `.reading .special`: Cormorant italic 17; max 20em.
    public static let special = TextRole(.cormorantItalic, 17, maxWidth: 20 * 17)
    /// `.reading .gives`: Cormorant 19, 18 on a short screen; 1.4; max 19em.
    public static func gives(_ m: Metrics) -> TextRole {
        let size: Double = m.compact ? 18 : 19
        return TextRole(.cormorant, size, lineHeight: 1.4, maxWidth: 19 * size)
    }
    /// `.reading .guardian`: Cormorant italic 20; 1.38; max 18em.
    public static let guardian = TextRole(.cormorantItalic, 20, lineHeight: 1.38, maxWidth: 18 * 20)
    /// `.reading .bija-mark`: Noto Serif Devanagari 18.
    public static let bijaMark = TextRole(.deva, 18)
    /// `.reading .foretold`: Cormorant italic 20.
    public static let foretold = TextRole(.cormorantItalic, 20)
    /// `.help h1`, `.sheet h1`: Cormorant 500 31; 1.15.
    public static let sheetTitle = TextRole(.cormorant, 31, weight: .medium, lineHeight: 1.15)
    /// `.help p`: Inter 15; 1.55.
    public static let helpPara = TextRole(.inter, 15, lineHeight: 1.55)
    /// `.help a`: Inter 16.
    public static let helpLink = TextRole(.inter, 16)
    /// `.help a span`: Mono 11; .18em.
    public static let helpService = TextRole(.mono, 11, tracking: 0.18)
    /// `.help a.more`: Inter 14.
    public static let helpMore = TextRole(.inter, 14)
    /// `.notice-body p`, `.sheet p`: Inter 300 14.5; 1.55.
    public static let sheetPara = TextRole(.inter, 14.5, weight: .light, lineHeight: 1.55)
    /// `.tick`: Inter 14; 1.5.
    public static let tick = TextRole(.inter, 14, lineHeight: 1.5)
    /// `p.notice-foot`: Inter 13; 1.5.
    public static let noticeFoot = TextRole(.inter, 13, lineHeight: 1.5)
    /// `.links a`: Mono 10.5; .2em; uppercase.
    public static let link = TextRole(.mono, 10.5, tracking: 0.2, uppercase: true)
    /// `.sheet h2`: Mono 10.5; .22em; uppercase.
    public static let sheetHeading = TextRole(.mono, 10.5, tracking: 0.22, uppercase: true)
    /// `.pack-name`: Cormorant 20.
    public static let packName = TextRole(.cormorant, 20)
    /// The page's own text: Inter 16.
    public static let body = TextRole(.inter, 16)

    func sized(_ size: Double) -> TextRole {
        var r = self
        if let w = maxWidth, self.size > 0 { r.maxWidth = w / self.size * size }
        r.size = size
        return r
    }
}

// MARK: - Setting text in a role

extension View {
    /// The role's face, tracking and line box. For a Text that may wrap, the line box holds for every line.
    public func role(_ r: TextRole) -> some View { modifier(RoleStyle(role: r)) }
}

struct RoleStyle: ViewModifier {
    let role: TextRole
    @Environment(\.access) private var access

    func body(content: Content) -> some View {
        let bold = access.boldText
        let lead = role.leading(bold: bold)
        content
            .font(role.font(bold: bold))
            .tracking(role.kerning)
            .lineSpacing(Swift.max(0, lead))
            .padding(.vertical, lead / 2)
    }
}

/// Staged text in a role: `Text(verbatim:)` (R12), uppercased as the CSS shows it, coloured, aligned, and boxed as the
/// web boxes it (fit-content, no wider than the role's measure). Roles whose line box is smaller than SwiftUI's line are set line by line (LineText).
struct RoleText: View {
    let text: String
    let role: TextRole
    var color: Color = Palette.pearl
    var align: TextAlignment = .center
    var balanced = false

    @Environment(\.access) private var access

    var body: some View {
        FitContent(max: role.maxWidth, align: align) {
            if role.leading(bold: access.boldText) < -0.5 {
                LineText(text: role.shown(text), role: role, color: color, align: align, balanced: balanced)
            } else if balanced {
                BalancedText { plain }
            } else {
                plain
            }
        }
    }

    private var plain: some View {
        Text(verbatim: role.shown(text))
            .role(role)
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}
