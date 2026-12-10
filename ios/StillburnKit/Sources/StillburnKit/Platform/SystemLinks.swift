// Links, live (C; architecture.md 3.10, E11): Safari for pages, the phone for tel: and sms:, never an in-app browser;
// on iOS through Platform/iOS/OpenURL.swift. `base` is the web origin the privacy, terms, health-data and crisis pages
// are served from: <API_BASE_URL> from the build settings, never a literal (3.6). S0 stub (S0 review C9, D4): the
// init App/Live.swift calls; open(_:) traps until C writes it.

import Foundation
import StillburnFlow

public final class SystemLinks: Links {
    let base: URL

    public init(base: URL) { self.base = base }

    public func open(_ t: LinkTarget) { fatalError("stream C") }
}
