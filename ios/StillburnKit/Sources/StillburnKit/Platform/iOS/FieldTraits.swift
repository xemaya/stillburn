// The keyboard, on iOS (D; architecture.md 2.2, deviation keyboard-lift): the traits of her text fields, and the
// keyboard's height, so the lamp room and the telling screen keep their buttons above it. Apple imports only.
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
}
#endif
