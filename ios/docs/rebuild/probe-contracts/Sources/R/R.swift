import Foundation
public struct DayKey: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let y: Int, m: Int, d: Int
    public init?(y: Int, m: Int, d: Int) { guard (1...12).contains(m), (1...31).contains(d) else { return nil }; self.y = y; self.m = m; self.d = d }
    public var description: String { String(format: "%04d-%02d-%02d", y, m, d) }
    public static func < (a: DayKey, b: DayKey) -> Bool { (a.y, a.m, a.d) < (b.y, b.m, b.d) }
}
public struct Chart: Codable, Equatable, Sendable { public var birth: DayKey; public var natal: Int; public var guardian: String
    public init(birth: DayKey, natal: Int, guardian: String) { self.birth = birth; self.natal = natal; self.guardian = guardian } }
public struct MarkLot: Codable, Equatable, Sendable { public var lines: [Int]; public var moving: Int }
public struct MarkGlyph: Codable, Equatable, Sendable {
    public let bija: String; public let lot: MarkLot; public let natal: Int; public let label: String; public let day: DayKey?; public let stamp: String
}
public enum Compose {
    public static func markFor(occasionInDays: Int?) -> String? { occasionInDays == 0 ? "For today" : nil }
}
