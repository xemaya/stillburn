// Probe: the StoreKit 2 calls StoreKitPurchases makes, and the iOS-only view code, type-checked
// for macOS 14 and for Mac Catalyst (iOS 17 API surface) with only the CLT macOS SDK.
import Foundation
import StoreKit
import SwiftUI

@MainActor final class StoreProbe {
    func offers() async throws -> [(String, String)] {
        let ps = try await Product.products(for: ["stillburn.lamp.one", "stillburn.lamp.three"])
        return ps.map { ($0.id, $0.displayPrice) }
    }
    var canPay: Bool { AppStore.canMakePayments }
    func country() async -> String? { await Storefront.current?.countryCode }
    func buy(_ p: Product, account: UUID) async throws -> String {
        let r = try await p.purchase(options: [.appAccountToken(account)])
        switch r {
        case .success(let v):
            let jws = v.jwsRepresentation
            switch v {
            case .verified(let t): return "ok \(t.id) \(t.productID) \(String(describing: t.appAccountToken)) \(jws.count)"
            case .unverified(let t, let e): return "unverified \(t.id) \(e)"
            }
        case .pending: return "pending"
        case .userCancelled: return "cancelled"
        @unknown default: return "unknown"
        }
    }
    func unfinished() async -> [UInt64] { var ids: [UInt64] = []; for await v in Transaction.unfinished { if case .verified(let t) = v { ids.append(t.id) } }; return ids }
    func listen() -> Task<Void, Never> { Task { for await v in Transaction.updates { if case .verified(let t) = v { await t.finish() } } } }
    func finish(_ id: UInt64) async { for await v in Transaction.unfinished { if case .verified(let t) = v, t.id == id { await t.finish() } } }
}

#if os(iOS)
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
struct Feedback: View { @State var n = 0; var body: some View { Color.clear.sensoryFeedback(.impact(weight: .light), trigger: n) } }
struct Announce { @MainActor static func say(_ s: String) { AccessibilityNotification.Announcement(s).post() } }
