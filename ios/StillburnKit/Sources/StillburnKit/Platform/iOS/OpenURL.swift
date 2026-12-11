// UIApplication.open for SystemLinks (C; architecture.md 2.2, E11, R16): Safari for https, the phone for tel: and
// sms:, never an in-app browser. Apple imports only, type-checked for Mac Catalyst by `ios/test.sh --ios-typecheck`.

#if os(iOS)
import UIKit

@MainActor
public enum OpenURL {
    public static func open(_ url: URL) {
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}
#endif
