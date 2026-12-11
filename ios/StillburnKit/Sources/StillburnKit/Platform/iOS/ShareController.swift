// iOS-only share sheet (D; architecture.md 3.12, R11, R16): UIActivityViewController with the mark's PNG, its exact
// bytes, from a temporary file that is removed when the sheet closes. Apple imports only; adapted by SystemShare in
// Platform/ShareSheet+System.swift. Type-checked for Mac Catalyst by `ios/test.sh --ios-typecheck`.

#if os(iOS)
import UIKit

@MainActor
public final class ShareController {
    public init() {}

    /// Presents the sheet over the top view controller; `done(true)` once she saved or sent it, `done(false)` if she
    /// closed it or it could not open.
    public func present(png: Data, name: String, done: @escaping (Bool) -> Void) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard (try? png.write(to: url, options: .atomic)) != nil, let top = Self.top() else {
            done(false)
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            try? FileManager.default.removeItem(at: url)
            done(completed)
        }
        sheet.popoverPresentationController?.sourceView = top.view
        top.present(sheet, animated: true)
    }

    /// The view controller on top of the key window.
    static func top() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        var vc = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = vc?.presentedViewController { vc = next }
        return vc
    }
}
#endif
