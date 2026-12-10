// UIApplication.open for SystemLinks (C; architecture.md 2.2, R16): Apple imports only, type-checked for Mac Catalyst
// by `ios/test.sh --ios-typecheck`. S0 stub (S0 review C9): the declaration; it traps until C writes it.

#if os(iOS)
import UIKit

@MainActor
public enum OpenURL {
    public static func open(_ url: URL) { fatalError("stream C") }
}
#endif
