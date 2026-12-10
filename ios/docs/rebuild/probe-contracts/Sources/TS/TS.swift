import Foundation
import F
import W
/// Lives in a MainActor-by-default module but conforms to a nonisolated Sendable protocol (as TapeAPI and FakeServer do).
public final class TapeAPI: StillburnAPI, @unchecked Sendable {
    private var calls: [String] = []
    public init() {}
    public func me() async throws -> Int? { calls.append("me"); return 1 }
    public func record(_ e: String) async { calls.append(e) }
    #if DEBUG
    public func giftLamp() async throws -> Int { 1 }
    #endif
}
/// The same, marked nonisolated (Swift 6.1+ allows nonisolated on a type).
nonisolated public final class TapeAPI2: StillburnAPI, @unchecked Sendable {
    private let lock = NSLock(); private var calls: [String] = []
    public init() {}
    public func me() async throws -> Int? { lock.withLock { calls.append("me") }; return 1 }
    public func record(_ e: String) async { lock.withLock { calls.append(e) } }
    #if DEBUG
    public func giftLamp() async throws -> Int { 1 }
    #endif
}
public final class FakePurchases: Purchases {
    public var canMakePayments = true
    public init() {}
    public func offers() async throws -> [String] { ["one", "three"] }
    public func updates() -> AsyncStream<Int> { AsyncStream { $0.finish() } }
}
