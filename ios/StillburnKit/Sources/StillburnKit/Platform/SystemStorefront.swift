// The App Store storefront's country, live (C; architecture.md 3.10, deviation help-storefront). S0 stub (S0 review
// C9, D4): the init App/Live.swift calls; country() traps until C writes it.

import Foundation
import StillburnFlow

public final class SystemStorefront: StorefrontSource {
    public init() {}
    public func country() async -> String? { fatalError("stream C") }
}
