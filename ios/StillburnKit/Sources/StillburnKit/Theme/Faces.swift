// The bundled faces (D; architecture.md 3.12, map-look 1.2). S0 stub with system fallbacks (S0 review E5): nothing
// traps, so scenes render before D lands; D registers Resources/Fonts and returns the bundled faces.

import SwiftUI

public enum Faces {
    /// Registers the bundled fonts (Resources/Fonts) once, before any view draws. S0: nothing to register yet.
    public static func register() {}

    /// Cormorant Garamond. S0 fallback: the system serif.
    public static func cormorant(_ size: Double, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        let f = Font.system(size: size, weight: weight, design: .serif)
        return italic ? f.italic() : f
    }

    /// Inter. S0 fallback: the system sans-serif.
    public static func inter(_ size: Double, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// JetBrains Mono. S0 fallback: the system monospaced face.
    public static func mono(_ size: Double) -> Font {
        .system(size: size, design: .monospaced)
    }

    /// Noto Serif Devanagari. S0 fallback: the system face, which draws Devanagari.
    public static func deva(_ size: Double, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}
