// The phone's file (C; architecture.md 3.11). One file, `phone.json` in the given folder (Application
// Support/Stillburn in the app), written atomically with complete file protection and excluded from backup, cached in
// memory. An unreadable file reads as empty but is first moved aside to `phone.unreadable.json` (kept on the phone,
// never sent, never overwritten), so a decoding bug cannot silently erase a lamp, and Reconcile can then adopt the lit
// lamp from the server (R01). A file with a higher `v` reads as empty and is never overwritten by this build.

import Foundation
import StillburnWire

public final class FilePhoneStore: PhoneStore {
    private let directory: URL
    private let url: URL
    private let aside: URL
    private var cached: PhoneState?
    /// A newer build wrote the file: this one reads it as empty and leaves it alone.
    public private(set) var readOnly = false

    /// `directory`: the folder that holds phone.json (Application Support/Stillburn in the app).
    public init(directory: URL) {
        self.directory = directory
        url = directory.appendingPathComponent("phone.json")
        aside = directory.appendingPathComponent("phone.unreadable.json")
    }

    public func get() -> PhoneState {
        if let cached { return cached }
        let s = read()
        cached = s
        return s
    }

    public func set(_ patch: (inout PhoneState) -> Void) {
        var s = get()
        patch(&s)
        cached = s
        guard !readOnly, let data = try? JSONEncoder().encode(s) else { return }
        try? ProtectedFile.write(data, to: url, in: directory)
    }

    public func clear() {
        cached = PhoneState()
        readOnly = false
        try? FileManager.default.removeItem(at: url)
    }

    private func read() -> PhoneState {
        guard let data = try? Data(contentsOf: url) else { return PhoneState() }
        if let s = try? JSONDecoder().decode(PhoneState.self, from: data) {
            if s.v > PhoneState().v {
                readOnly = true
                return PhoneState()
            }
            return s
        }
        moveAside()
        return PhoneState()
    }

    /// The unreadable file is kept as `phone.unreadable.json`; one already there is never overwritten, so a later one
    /// is kept beside it as `phone.unreadable.2.json`, and so on.
    private func moveAside() {
        let fm = FileManager.default
        var target = aside
        var n = 1
        while fm.fileExists(atPath: target.path) {
            n += 1
            target = directory.appendingPathComponent("phone.unreadable.\(n).json")
        }
        try? fm.moveItem(at: url, to: target)
        ProtectedFile.excludeFromBackup(target)
    }
}
