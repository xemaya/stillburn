// Calls that must reach the server in the end: profile, lightLamp, tend, close (C; architecture.md 3.11).
// S0 stub: the declarations. The initialiser and attach(phone:) only keep their parts, so Services can be built and
// FlowHost started before C lands.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public struct OutboxRecord: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case profile, lightLamp, tend, close }
    public var kind: Kind
    /// StoredLamp.local
    public var lamp: UUID?
    /// The request JSON; never free text.
    public var body: Data
    public var firstTried: Date
    public var tries: Int
    public var nextAt: Date
    public init(kind: Kind, lamp: UUID?, body: Data, firstTried: Date, tries: Int, nextAt: Date) {
        self.kind = kind
        self.lamp = lamp
        self.body = body
        self.firstTried = firstTried
        self.tries = tries
        self.nextAt = nextAt
    }
}

public protocol OutboxStore: AnyObject {
    func load() -> [OutboxRecord]
    func save(_ records: [OutboxRecord])
}

public final class Outbox {
    let store: OutboxStore
    let api: StillburnAPI
    let day: DayClock
    /// The phone store a retried lightLamp writes the server id into, a 409 lit adopts into, and a queued tend reads
    /// the id from (S0 review C6). FlowHost.init attaches it; Services built without FlowHost (tests) attach it too.
    public private(set) var phone: PhoneStore?

    public init(store: OutboxStore, api: StillburnAPI, day: DayClock) {
        self.store = store
        self.api = api
        self.day = day
    }

    public func attach(phone: PhoneStore) { self.phone = phone }

    public func enqueue(_ r: OutboxRecord) { fatalError("stream C") }
    @discardableResult public func flush() async -> [OutboxRecord.Kind: Int] { fatalError("stream C") }
    /// Erase everything (R6): nothing queued for an erased account is ever sent.
    public func clear() { fatalError("stream C") }
    /// Then once per launch.
    public static let backoff: [TimeInterval] = [30, 120, 600]
    public static let maxAge: TimeInterval = 14 * 86_400
}
