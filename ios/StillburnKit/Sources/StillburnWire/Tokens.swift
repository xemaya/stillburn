// Token stores on disk (C; architecture.md 3.6). S0 stub. MemoryTokenStore is S0's, in StillburnAPI.swift.

import Foundation

/// The file "session" in the given folder: complete file protection, excluded from backup (D3 a).
public final class FileTokenStore: TokenStore, @unchecked Sendable {
    public init(directory: URL) {}
    public func load() -> String? { fatalError("stream C") }
    public func save(_ token: String) throws { fatalError("stream C") }
    public func clear() { fatalError("stream C") }
}
