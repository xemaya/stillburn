// The App Store storefront's country, live (C; architecture.md 3.10, deviation help-storefront): the help lines are
// chosen by it. StoreKit gives ISO 3166-1 alpha-3 ("USA"), as FixedStorefront does in walks.

import Foundation
import StillburnFlow
#if canImport(StoreKit)
import StoreKit
#endif

public final class SystemStorefront: StorefrontSource {
    public init() {}

    /// Nil when the storefront is not known (no App Store account, or none reachable yet).
    public func country() async -> String? {
        #if canImport(StoreKit)
        return await Storefront.current?.countryCode
        #else
        return nil
        #endif
    }
}
