// iOS-only share sheet (D; architecture.md 3.12, R11, R16): UIActivityViewController with the mark's PNG, its exact
// bytes, from a temporary file of its own that stays until the sheet has gone. Apple imports only; adapted by
// SystemShare in Platform/ShareSheet+System.swift. Type-checked for Mac Catalyst by `ios/test.sh --ios-typecheck`.

#if os(iOS)
import UIKit

@MainActor
public final class ShareController {
    public init() {}

    /// Where the pictures wait while a sheet is up: one folder per sheet, the file inside keeping its name (the name
    /// is what Files and AirDrop show).
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stillburn-share", isDirectory: true)

    /// Presents the sheet over the top view controller and calls `done` once, when the sheet has gone: true if any
    /// action she took completed (Save Image, a message sent), false if she closed it or it could not open. The
    /// handler also runs while the sheet stays up, when she backs out of Messages or Mail (completed false, iOS 13 on),
    /// and she may still pick Save Image: so, as Safari's navigator.share does (WebKit's WKShareSheet), the outcome is
    /// kept across calls and the file is removed only at the end (the review of 2026-12-10, item 7).
    public func present(png: Data, name: String, done: @escaping (Bool) -> Void) {
        let fm = FileManager.default
        try? fm.removeItem(at: Self.folder)          // what a sheet left when the app went away under it
        let own = Self.folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let url = own.appendingPathComponent(name)
        guard (try? fm.createDirectory(at: own, withIntermediateDirectories: true)) != nil,
              (try? png.write(to: url, options: .atomic)) != nil, let top = Self.top() else {
            try? fm.removeItem(at: own)
            done(false)
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        let outcome = Outcome()
        sheet.completionWithItemsHandler = { [weak sheet] type, completed, _, _ in
            outcome.kept = outcome.kept || completed
            // Still up (she backed out of an activity): wait for the sheet itself to go.
            if type != nil, let sheet, sheet.presentingViewController != nil, !sheet.isBeingDismissed { return }
            guard !outcome.finished else { return }
            outcome.finished = true
            try? FileManager.default.removeItem(at: own)
            done(outcome.kept)
        }
        sheet.popoverPresentationController?.sourceView = top.view
        top.present(sheet, animated: true)
    }

    /// One sheet's outcome across the handler's calls.
    private final class Outcome {
        var kept = false
        var finished = false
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
