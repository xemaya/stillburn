// The live services (D; architecture.md 2.2, 2.4, 3.10): HTTP to the API base the build names, the phone's files in
// Application Support, the Keychain, StoreKit, the system clock (moved by time travel in DEBUG), the system's links
// and storefront, and the preferred languages. The app target calls `AppModel.live`, so it imports StillburnKit alone.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

extension Services {
    /// The services the app runs on. `base`: the API base URL, from Info.plist `API_BASE_URL` (an untracked xcconfig
    /// sets it); `build`: CFBundleVersion.
    public static func live(base: URL, build: String) -> Services {
        let folder = Live.folder()
        let tokens = KeychainTokenStore()
        let api = HTTPStillburnAPI(base: base, tokens: tokens, client: ClientInfo(build: "ios/" + build))
        #if DEBUG
        let day: DayClock = ShiftedDayClock(base: SystemDayClock())
        #else
        let day: DayClock = SystemDayClock()
        #endif
        return Services(api: api, tokens: tokens, phone: FilePhoneStore(directory: folder),
                        outbox: Outbox(store: FileOutboxStore(directory: folder), api: api, day: day), day: day,
                        purchases: StoreKitPurchases(), haptics: SystemHaptics(), links: SystemLinks(base: base),
                        storefront: SystemStorefront(), languages: Locale.preferredLanguages, session: .invite)
    }
}

extension AppModel {
    /// The app's model, started: the live services on a LiveClock (Reduce Motion halves waits and fades, Q32).
    /// Nil when the build names no API base (the untracked xcconfig is missing).
    public static func live(bundle: Bundle = .main, reduceMotion: Bool = false) -> AppModel? {
        guard let base = Live.apiBase(bundle) else { return nil }
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        let host = FlowHost(services: .live(base: base, build: build), clock: LiveClock(pace: reduceMotion ? .reduced : .normal),
                            flags: FlowFlags())
        host.start()
        return AppModel(host: host)
    }
}

enum Live {
    /// Info.plist `API_BASE_URL`: an https URL, or nothing (an unset build variable leaves "$(API_BASE_URL)" or "").
    static func apiBase(_ bundle: Bundle) -> URL? {
        guard let s = bundle.object(forInfoDictionaryKey: "API_BASE_URL") as? String else { return nil }
        return apiBase(s)
    }

    /// The address as the build gives it: HTTPS with a host; in DEBUG also plain HTTP, for a development server on the
    /// local network (Info-Debug.plist allows local networking; map-requirements 2.7).
    static func apiBase(_ s: String) -> URL? {
        guard let url = URL(string: s.trimmingCharacters(in: .whitespaces)), let host = url.host, !host.isEmpty else { return nil }
        #if DEBUG
        guard url.scheme == "https" || url.scheme == "http" else { return nil }
        #else
        guard url.scheme == "https" else { return nil }
        #endif
        return url
    }

    /// Application Support/Stillburn, made if missing and kept out of backups' reach of other apps.
    static func folder() -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = support.appendingPathComponent("Stillburn", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}

/// The outbox's records in outbox.json beside phone.json, written whole and atomically, protected while the phone
/// is locked. An interim stand-in until stream C's `FileOutboxStore(directory:)` (StillburnFlow/Store/Outbox.swift)
/// lands: then delete this class, and `Services.live` uses C's under the same name and initialiser (LEAD REQUEST 4).
final class FileOutboxStore: OutboxStore {
    private let url: URL

    init(directory: URL) { url = directory.appendingPathComponent("outbox.json") }

    func load() -> [OutboxRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([OutboxRecord].self, from: data)) ?? []
    }

    func save(_ records: [OutboxRecord]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
