// Token stores on disk (C; architecture.md 3.6, 4.4). MemoryTokenStore is S0's, in StillburnAPI.swift; the Keychain
// store (D3 b) is in the Kit's Platform folder, written but not wired.

import Foundation

/// The file "session" in the given folder (Application Support/Stillburn in the app): complete file protection,
/// excluded from backup (D3 a). The token is the only thing in it.
public final class FileTokenStore: TokenStore, @unchecked Sendable {
    private let directory: URL
    private let url: URL
    private let lock = NSLock()

    public init(directory: URL) {
        self.directory = directory
        url = directory.appendingPathComponent("session")
    }

    public func load() -> String? {
        lock.withLock {
            guard let data = try? Data(contentsOf: url), let s = String(data: data, encoding: .utf8) else { return nil }
            let token = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return token.isEmpty ? nil : token
        }
    }

    public func save(_ token: String) throws {
        try lock.withLock {
            try ProtectedFile.write(Data(token.utf8), to: url, in: directory)
        }
    }

    public func clear() {
        lock.withLock { try? FileManager.default.removeItem(at: url) }
    }
}

/// Writing a file the phone keeps to itself: atomically, with complete file protection where the volume has it,
/// excluded from backup. Shared by the token, phone and outbox files.
public enum ProtectedFile {
    public static func write(_ data: Data, to url: URL, in directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            // A volume without data protection (a Mac's test folder) refuses the option; the file is still written.
            try data.write(to: url, options: [.atomic])
        }
        excludeFromBackup(url)
    }

    public static func excludeFromBackup(_ url: URL) {
        var u = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? u.setResourceValues(values)
    }

    public static func isExcludedFromBackup(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isExcludedFromBackupKey]))?.isExcludedFromBackup ?? false
    }
}
