// iOS-only haptics (D; architecture.md 2.2, R16): Apple imports only, adapted to `Haptics` in
// Platform/Haptics+System.swift. Type-checked for Mac Catalyst by `ios/test.sh --ios-typecheck`. S0 placeholder.

#if os(iOS)
import UIKit

@MainActor
public final class ImpactHaptics {
    public init() {}
    public func impact(intensity: Double) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: intensity)
    }
}
#endif
