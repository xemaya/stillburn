// The bundled faces (D; architecture.md 3.12, map-look 1.2). Resources/Fonts holds five variable files; each face is
// one of their named instances, asked for by its PostScript name through Core Text, so it keeps its weight. Sizes are
// fixed points: the screens are composed to the point, as the web's are in CSS px. A name that does not come back as
// its own family falls back to the system face of the same character, so nothing traps.

import SwiftUI
import CoreText

public enum Faces {
    /// The families of map-look 1.2. Cormorant's italic is a file of its own.
    public enum Family: String, Sendable, Hashable, CaseIterable {
        case cormorant, cormorantItalic, inter, mono, deva
    }

    private static let registered: Bool = {
        let urls = Bundle.module.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? []
        for url in urls { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
        return !urls.isEmpty
    }()

    /// Registers the bundled fonts for this process, once, before any view draws: the app's root, the snapshots and
    /// the desk call it. Later calls do nothing. False if the bundle holds no fonts.
    @discardableResult public static func register() -> Bool { registered }

    /// The named instance of `family` nearest `weight`, as the variable files name them (Inter's and Devanagari's
    /// instances come back as `<Family>-Regular_<Weight>`; JetBrains Mono's above Regular as `JetBrainsMonoRoman-`).
    public static func instance(_ family: Family, _ weight: Font.Weight) -> String {
        let w = Step(weight)
        switch family {
        case .cormorant:
            return "CormorantGaramond-" + ["Light", "Regular", "Medium", "SemiBold", "Bold"][w.rawValue]
        case .cormorantItalic:
            return "CormorantGaramond-" + ["LightItalic", "Italic", "MediumItalic", "SemiBoldItalic", "BoldItalic"][w.rawValue]
        case .inter:
            return ["Inter-Regular_Light", "Inter-Regular", "Inter-Regular_Medium", "Inter-Regular_SemiBold", "Inter-Regular_Bold"][w.rawValue]
        case .mono:
            return ["JetBrainsMonoRoman-Light", "JetBrainsMono-Regular", "JetBrainsMonoRoman-Medium", "JetBrainsMonoRoman-Medium",
                    "JetBrainsMonoRoman-Bold"][w.rawValue]
        case .deva:
            return "NotoSerifDevanagari-Regular" + ["_Light", "", "_Medium", "_SemiBold", "_Bold"][w.rawValue]
        }
    }

    /// One step heavier, for Bold Text (R8): Regular reads as Medium, Medium as SemiBold, Light as Regular.
    public static func bolder(_ weight: Font.Weight) -> Font.Weight {
        switch Step(weight) {
        case .light: return .regular
        case .regular: return .medium
        case .medium: return .semibold
        case .semibold, .bold: return .bold
        }
    }

    private static var fonts: [String: CTFont] = [:]
    private static var resolved: [String: Bool] = [:]

    /// The Core Text font, for measuring and for drawing in a Canvas. The system face if the instance is missing.
    public static func ctFont(_ family: Family, weight: Font.Weight = .regular, size: Double) -> CTFont {
        register()
        let name = instance(family, weight)
        let key = name + "@" + String(size)
        if let f = fonts[key] { return f }
        let f = has(name) ? CTFontCreateWithName(name as CFString, size, nil) : fallback(family, weight, size)
        fonts[key] = f
        return f
    }

    /// True when `name` comes back as a face of its own family: a miss comes back as an unrelated system face.
    static func has(_ name: String) -> Bool {
        if let known = resolved[name] { return known }
        let font = CTFontCreateWithName(name as CFString, 12, nil)
        let stem = name.split(separator: "-").first.map(String.init) ?? name
        let found = (CTFontCopyPostScriptName(font) as String).hasPrefix(stem)
        resolved[name] = found
        return found
    }

    private static func fallback(_ family: Family, _ weight: Font.Weight, _ size: Double) -> CTFont {
        let name: String
        switch family {
        case .cormorant, .cormorantItalic: name = "Georgia"
        case .inter: name = "Helvetica Neue"
        case .mono: name = "Menlo"
        case .deva: name = "Devanagari Sangam MN"
        }
        return CTFontCreateWithName(name as CFString, size, nil)
    }

    /// The height SwiftUI gives one line of this face at this size: the ascent and the descent, each rounded to the
    /// point, as Chrome rounds them for `line-height: normal` (measured: Cormorant italic 26.13 -> 31, Inter 12.5 -> 15,
    /// JetBrains Mono 10 -> 13, as the web's boxes).
    public static func lineHeight(_ family: Family, weight: Font.Weight = .regular, size: Double) -> Double {
        let f = ctFont(family, weight: weight, size: size)
        return (CTFontGetAscent(f).rounded() + CTFontGetDescent(f).rounded() + CTFontGetLeading(f).rounded())
    }

    /// The ascent, for placing a baseline.
    public static func ascent(_ family: Family, weight: Font.Weight = .regular, size: Double) -> Double {
        Double(CTFontGetAscent(ctFont(family, weight: weight, size: size)))
    }

    static func font(_ family: Family, weight: Font.Weight, size: Double) -> Font {
        Font(ctFont(family, weight: weight, size: size))
    }

    /// Cormorant Garamond: the voice, titles, the matter, the reading.
    public static func cormorant(_ size: Double, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        font(italic ? .cormorantItalic : .cormorant, weight: weight, size: size)
    }

    /// Inter: buttons, notes, the sheets' paragraphs.
    public static func inter(_ size: Double, weight: Font.Weight = .regular) -> Font {
        font(.inter, weight: weight, size: size)
    }

    /// JetBrains Mono: meta lines, hints, the corner, links, dates.
    public static func mono(_ size: Double) -> Font {
        font(.mono, weight: .regular, size: size)
    }

    /// Noto Serif Devanagari: the bija syllables and the guardians' Sanskrit names.
    public static func deva(_ size: Double, weight: Font.Weight = .semibold) -> Font {
        font(.deva, weight: weight, size: size)
    }
}

/// The five weights the named instances offer.
private enum Step: Int {
    case light, regular, medium, semibold, bold

    init(_ w: Font.Weight) {
        switch w {
        case .ultraLight, .thin, .light: self = .light
        case .medium: self = .medium
        case .semibold: self = .semibold
        case .bold, .heavy, .black: self = .bold
        default: self = .regular
        }
    }
}
