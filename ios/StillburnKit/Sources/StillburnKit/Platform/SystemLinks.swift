// Links, live (C; architecture.md 3.10, E11): Safari for pages, the phone for tel: and sms:, never an in-app browser;
// on iOS through Platform/iOS/OpenURL.swift, on the Mac (StillburnDesk) the default browser. `base` is the web origin
// the privacy, terms, health-data and crisis pages are served from: <API_BASE_URL> from the build settings, never a
// literal (3.6). A help line's href is opened as written, but only https, tel and sms; a path is a page under `base`.

import Foundation
import StillburnFlow
#if os(macOS)
import AppKit
#endif

public final class SystemLinks: Links {
    let base: URL

    public init(base: URL) { self.base = base }

    public func open(_ t: LinkTarget) {
        guard let url = url(for: t) else { return }
        Self.system(url)
    }

    /// Where a link goes; nil for an href this app does not open.
    func url(for t: LinkTarget) -> URL? {
        switch t {
        case .privacy: return base.appendingPathComponent("privacy.html")
        case .terms: return base.appendingPathComponent("terms.html")
        case .healthData: return base.appendingPathComponent("health-data.html")
        case .crisisPage: return base.appendingPathComponent("crisis.html")
        case .helpDirectory: return URL(string: "https://findahelpline.com/")
        case .refund: return URL(string: "https://reportaproblem.apple.com/")
        case .call(let number): return Self.dial("tel", number)
        case .text(let number): return Self.dial("sms", number)
        case .href(let s): return href(s)
        }
    }

    /// tel: or sms: with the digits only (and a leading +): "13 11 14" -> tel:131114.
    static func dial(_ scheme: String, _ number: String) -> URL? {
        let digits = number.filter { $0.isASCII && ($0.isNumber || $0 == "+") }
        return digits.isEmpty ? nil : URL(string: scheme + ":" + digits)
    }

    private func href(_ s: String) -> URL? {
        if s.hasPrefix("/") { return base.appendingPathComponent(String(s.dropFirst())) }
        guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["https", "tel", "sms"].contains(scheme) else {
            return nil
        }
        return url
    }

    static func system(_ url: URL) {
        #if os(iOS)
        OpenURL.open(url)
        #elseif os(macOS)
        NSWorkspace.shared.open(url)
        #endif
    }
}
