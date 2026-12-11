// The text fields' platform switch (D; architecture.md 2.2, R16): iOS gives them its keyboard traits and reports the
// keyboard's height (Platform/iOS/FieldTraits.swift); macOS (Desk, snapshots) has no on-screen keyboard. With them,
// the screen's magic tap, which macOS does not have. The `#if os(iOS)` stays in Platform/.

import SwiftUI

extension View {
    /// Her text fields' keyboard: sentence capitals, Return as "done" on one line.
    func fieldTraits(multiline: Bool) -> some View {
        #if os(iOS)
        modifier(IOSFieldTraits(multiline: multiline))
        #else
        self
        #endif
    }
}

extension View {
    /// The invitation code's keyboard: capitals, no corrections, Return as "go".
    func codeTraits() -> some View {
        #if os(iOS)
        modifier(IOSCodeTraits())
        #else
        self
        #endif
    }
}

extension View {
    /// VoiceOver's magic tap (a two-finger double tap) runs `action`: a screen's default action, going on
    /// (design-native 6.6). iOS only.
    func magicTap(_ action: @escaping () -> Void) -> some View {
        #if os(iOS)
        accessibilityAction(.magicTap, action)
        #else
        self
        #endif
    }
}

enum Keyboard {
    /// The height of the screen the keyboard covers now, in points; 0 where there is none.
    @MainActor static var height: Double {
        #if os(iOS)
        IOSKeyboard.shared.height
        #else
        0
        #endif
    }

    /// Lowers the keyboard, if a field has it (a tap on the screen's ground). Nothing on macOS.
    @MainActor static func dismiss() {
        #if os(iOS)
        IOSKeyboard.dismiss()
        #endif
    }
}
