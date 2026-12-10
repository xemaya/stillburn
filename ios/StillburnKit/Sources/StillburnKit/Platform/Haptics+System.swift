// Haptics (D; architecture.md 2.2, R16; Q29): a light touch only where a long hold completes, a seal is stamped and a
// lamp is lit (and the flare), never on an ordinary tap. Wired, but off until the product owner turns it on (Q29's
// default), so `enabled` starts false. iOS plays Platform/iOS/Haptics.swift; elsewhere it is silent.

import StillburnFlow

public final class SystemHaptics: Haptics {
    /// Q29: off until the product owner says on.
    public static let defaultEnabled = false
    public var enabled: Bool

    #if os(iOS)
    private let impact = ImpactHaptics()
    #endif

    public init(enabled: Bool = SystemHaptics.defaultEnabled) {
        self.enabled = enabled
    }

    /// How strongly each moment is felt; nil for none.
    public static func intensity(_ k: HapticKind) -> Double? {
        switch k {
        case .stamp: return 0.9
        case .lit: return 0.6
        case .flare: return 0.7
        case .tick: return 0.35
        }
    }

    public func play(_ k: HapticKind) {
        guard enabled, let strength = Self.intensity(k) else { return }
        #if os(iOS)
        impact.impact(intensity: strength)
        #else
        _ = strength
        #endif
    }
}
