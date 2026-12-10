#if PROBE_COLLIDE
import SwiftUI
import StoreKit
import F
func useProgress(_ p: Progress) -> Double { p.value }
final class SystemStorefront: Storefront { func country() async -> String? { await StoreKit.Storefront.current?.countryCode } }
#endif
#if PROBE_COLLIDE
func makeProgress() -> Progress { Progress(value: 1, at: 2) }
struct UsesContent<Content: View>: View { let c: Content; var body: some View { c } }
#endif
