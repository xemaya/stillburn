// The keyboard, on iOS (D; architecture.md 2.2, deviation keyboard-lift): the traits of her text fields, the
// keyboard's height, so the lamp room and the telling screen keep their buttons above it, and a way to lower it.
// Apple imports only.
// Type-checked for iOS by `ios/test.sh --ios-typecheck`.

#if os(iOS)
import SwiftUI
import UIKit

/// Sentences start with a capital; Return is "done" on the one-line gift field.
struct IOSFieldTraits: ViewModifier {
    let multiline: Bool

    func body(content: Content) -> some View {
        content
            .textInputAutocapitalization(.sentences)
            .keyboardType(.default)
            .submitLabel(multiline ? .return : .done)
    }
}

/// The invitation code: capitals, as the web asks (`autocapitalize: characters`), and no corrections or spelling.
struct IOSCodeTraits: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled(true)
            .keyboardType(.asciiCapable)
            .submitLabel(.go)
    }
}

/// How much of the screen the keyboard covers, from its frame notifications. Read every frame by the live stage
/// (its TimelineView redraws continuously), so it needs no observation.
@MainActor final class IOSKeyboard {
    static let shared = IOSKeyboard()
    private(set) var height: Double = 0
    private var tokens: [NSObjectProtocol] = []

    private init() {
        let nc = NotificationCenter.default
        tokens.append(nc.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main) { n in
            let end = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .zero
            let screen = (n.object as? UIScreen)?.bounds.height ?? end.maxY
            MainActor.assumeIsolated { IOSKeyboard.shared.height = max(0, Double(screen - end.minY)) }
        })
        tokens.append(nc.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { IOSKeyboard.shared.height = 0 }
        })
    }

    /// Whatever field has the keyboard gives it up. On the telling screen Return is a new line, as in the web's
    /// textarea, and Safari's Done bar is not there: a tap on the ground is how she lowers it (the review of
    /// 2026-12-10, item 3).
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
#endif
