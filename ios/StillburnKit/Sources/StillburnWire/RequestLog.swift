// What the app asked the server (C owns this file; architecture.md 3.6). DEBUG builds and tests only: method,
// path, header names, canonical body and status, never header values. S0 wrote the minimal body the walk runner
// needs (entries, append, and the walk's transcript hook); C grows it.

import Foundation

public final class RequestLog: @unchecked Sendable {
    public struct Entry: Sendable, Equatable {
        public let method: String
        public let path: String
        public let headerNames: [String]
        /// Canonical JSON (sorted keys), or nil for a request without a body.
        public let body: String?
        public let status: Int
        public init(method: String, path: String, headerNames: [String] = [], body: String?, status: Int) {
            self.method = method
            self.path = path
            self.headerNames = headerNames
            self.body = body
            self.status = status
        }
    }

    private let lock = NSLock()
    private var kept: [Entry] = []
    private var observer: (@Sendable (Entry) -> Void)?

    public init() {}

    public var entries: [Entry] { lock.withLock { kept } }

    public func append(_ e: Entry) {
        let tell = lock.withLock { () -> (@Sendable (Entry) -> Void)? in
            kept.append(e)
            return observer
        }
        tell?(e)
    }

    /// Called after each append (the walk runner writes the `api` transcript line here). S0.
    public func observe(_ f: (@Sendable (Entry) -> Void)?) { lock.withLock { observer = f } }
}
