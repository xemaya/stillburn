import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#endif

public extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// The material palette from AGENTS.md. Three materials carry v1 (lacquer,
/// paper, cinnabar); raden is for hairlines, ember only where something burns.
public enum Palette {
    public static let urushi = Color(hex: 0x0B0C0E)
    public static let urushiRaised = Color(hex: 0x0D0E12)
    public static let pearl = Color(hex: 0xC9E7E2)
    public static let lilac = Color(hex: 0xDDD1EB)
    public static let ivory = Color(hex: 0xEAE6DD)
    public static let paper = Color(hex: 0xF3EFE6)
    public static let paperShade = Color(hex: 0xEBE5D8)
    public static let ink = Color(hex: 0x18191C)
    public static let cinnabar = Color(hex: 0xC8372D)
    public static let cinnabarDeep = Color(hex: 0xB32821)
    public static let ember = Color(hex: 0xD96B27)
    public static let ash = Color(hex: 0x2A2A2E)
    /// Gold leaf: the book's tooling, page edges and folios.
    public static let gilt = Color(hex: 0xC9A45C)
    public static let giltLight = Color(hex: 0xF0DFA8)
    public static let giltDeep = Color(hex: 0x8A6A2F)
    /// Foil catches the light from the upper left.
    public static let foil = LinearGradient(colors: [giltLight, gilt, giltDeep, gilt],
                                            startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Typography. Each role names the brand face first and falls back to a system
/// face of the same character when the brand font files are not bundled yet.
/// Drop the .ttf / .otf files into `Resources/` and they are picked up as is.
public enum SBFont {
    private static let registered: Void = {
        for ext in ["ttf", "otf"] {
            for url in Bundle.module.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? [] {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }()

    private static var cache: [String: Bool] = [:]

    /// True when `name` resolves to a face of the family it names. The bundled
    /// files are variable fonts, and a named instance can come back under a
    /// different PostScript name ("Inter-Light" resolves to "Inter-Regular_Light"),
    /// so the family stem is compared rather than the whole name. A miss comes
    /// back as an unrelated system face and fails the comparison.
    private static func has(_ name: String) -> Bool {
        _ = registered
        if let known = cache[name] { return known }
        let font = CTFontCreateWithName(name as CFString, 12, nil)
        let stem = name.split(separator: "-").first.map(String.init) ?? name
        let found = (CTFontCopyPostScriptName(font) as String).hasPrefix(stem)
        cache[name] = found
        return found
    }

    /// Built through Core Text so a named instance of a variable font keeps its
    /// weight; sizes are fixed, as the layouts are composed to the point.
    private static func face(_ name: String, _ size: CGFloat) -> Font {
        Font(CTFontCreateWithName(name as CFString, size, nil))
    }

    /// Cormorant Garamond — titles, vows, italic links.
    public static func display(_ size: CGFloat, italic: Bool = false) -> Font {
        let name = italic ? "CormorantGaramond-Italic" : "CormorantGaramond-Regular"
        if has(name) { return face(name, size) }
        let fallback = Font.system(size: size * 0.86, weight: .regular, design: .serif)
        return italic ? fallback.italic() : fallback
    }

    /// Inter Light — body copy.
    public static func body(_ size: CGFloat) -> Font {
        has("Inter-Light") ? face("Inter-Light", size) : .system(size: size, weight: .light)
    }

    /// JetBrains Mono — meta readouts.
    public static func mono(_ size: CGFloat) -> Font {
        has("JetBrainsMono-Regular") ? face("JetBrainsMono-Regular", size)
            : .system(size: size, weight: .regular, design: .monospaced)
    }

    /// The same face as `deva`, for syllables drawn through Core Text.
    public static func devaFont(_ size: CGFloat) -> CTFont {
        let name = has("NotoSerifDevanagari-Regular") ? "NotoSerifDevanagari-Regular" : "DevanagariSangamMN"
        return CTFontCreateWithName(name as CFString, size, nil)
    }

    /// Noto Serif Devanagari — Bīja syllables and Sanskrit lines.
    public static func deva(_ size: CGFloat) -> Font {
        if has("NotoSerifDevanagari-Regular") { return face("NotoSerifDevanagari-Regular", size) }
        if has("DevanagariSangamMN") { return face("DevanagariSangamMN", size) }
        return .system(size: size, design: .serif)
    }
}

public extension View {
    /// Uppercase mono readout with wide tracking.
    func metaStyle(_ size: CGFloat = 9.5, color: Color = Palette.pearl.opacity(0.68)) -> some View {
        self.font(SBFont.mono(size))
            .tracking(size * 0.18)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

/// Night urushi: a deep lacquer ground with a faint diagonal sheen, never flat grey.
public struct LacquerBackground: View {
    public init() {}

    public var body: some View {
        ZStack {
            Palette.urushi
            RadialGradient(colors: [Color(hex: 0x191A1F), Palette.urushi],
                           center: UnitPoint(x: 0.5, y: -0.08), startRadius: 0, endRadius: 560)
            LinearGradient(stops: [.init(color: .clear, location: 0.38),
                                   .init(color: Palette.pearl.opacity(0.035), location: 0.5),
                                   .init(color: .clear, location: 0.62)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .ignoresSafeArea()
    }
}

/// The two-ended mono line at the top of every screen.
public struct MetaRow: View {
    let left: String
    let right: String

    public init(left: String, right: String) {
        self.left = left
        self.right = right
    }

    public var body: some View {
        HStack {
            Text(left)
            Spacer()
            Text(right)
        }
        .metaStyle()
        .padding(.horizontal, 24)
        .frame(height: 44)
    }
}

/// An italic text link with a trailing arrow. Stillburn has no button bars.
public struct QuietLink: View {
    let title: String
    let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title).font(SBFont.display(18, italic: true))
                Text("→").font(SBFont.display(18)).opacity(0.6)
            }
            .foregroundStyle(Palette.pearl.opacity(0.86))
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

public enum Haptics {
    public static func tap() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        #endif
    }

    public static func seal() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

public func stillburnDateLine(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "EEE dd MMM yyyy"
    return f.string(from: date).uppercased()
}
