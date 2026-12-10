#if PROBE_SETTERS
import SwiftUI
// Which system accessibility values can a snapshot set directly?
func setters<V: View>(_ v: V) -> some View {
    v.environment(\.accessibilityReduceMotion, true)
     .environment(\.colorSchemeContrast, .increased)
     .environment(\.legibilityWeight, .bold)
     .environment(\.dynamicTypeSize, .accessibility1)
}
#endif
