import Foundation
import R
public protocol TokenStore: AnyObject, Sendable { func load() -> String?; func save(_ token: String) throws; func clear() }
public protocol StillburnAPI: AnyObject, Sendable {
    func me() async throws -> Int?
    func record(_ e: String) async
    #if DEBUG
    func giftLamp() async throws -> Int
    #endif
}
public final class MemoryTokenStore: TokenStore, @unchecked Sendable {
    private let lock = NSLock(); private var token: String?
    public init(_ t: String? = nil) { token = t }
    public func load() -> String? { lock.withLock { token } }
    public func save(_ t: String) throws { lock.withLock { token = t } }
    public func clear() { lock.withLock { token = nil } }
}
