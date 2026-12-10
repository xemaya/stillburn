// The phone's file (C; architecture.md 3.11). S0 stub: the declaration only, so App/Live.swift (D) compiles alone.
// One file, `Application Support/Stillburn/phone.json`, written atomically with `.completeFileProtection` and
// excluded from backup, cached in memory. An unreadable file reads as empty but is first moved aside to
// `phone.unreadable.json`; a higher `v` reads as empty and is never overwritten.

import Foundation

public final class FilePhoneStore: PhoneStore {
    /// `directory`: the folder that holds phone.json (Application Support/Stillburn in the app).
    public init(directory: URL) {}
    public func get() -> PhoneState { fatalError("stream C") }
    public func set(_ patch: (inout PhoneState) -> Void) { fatalError("stream C") }
    public func clear() { fatalError("stream C") }
}
