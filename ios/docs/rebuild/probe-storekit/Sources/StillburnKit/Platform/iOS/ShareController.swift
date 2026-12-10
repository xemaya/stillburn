#if os(iOS)
import Foundation
import SwiftUI
import UIKit
struct ShareSheet: UIViewControllerRepresentable {
    let png: Data; let done: (Bool) -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [png], applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in done(completed) }
        return vc
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
@MainActor func tap() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
@MainActor func open(_ u: URL) { UIApplication.shared.open(u) }
struct CodeField: View {
    @Binding var code: String
    var body: some View { TextField("", text: $code).textInputAutocapitalization(.characters).keyboardType(.asciiCapable).autocorrectionDisabled().textContentType(.oneTimeCode) }
}
#endif
