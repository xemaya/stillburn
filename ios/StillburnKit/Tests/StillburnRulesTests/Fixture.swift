// Reading the parity fixtures (architecture.md 4.2; map-logic 5.3): a small JSON value, `fixture(_:)`, and `Misses`,
// which collects every mismatch of a walk over the rows and reports the count and the first eight.

import Foundation
import Testing
@testable import StillburnRules

/// A JSON value. Objects compare with a missing key equal to null (Swift leaves nil out; the web writes null).
indirect enum JSON: Decodable, CustomStringConvertible {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSON].self)) }
    }

    subscript(_ k: String) -> JSON {
        if case .object(let o) = self { return o[k] ?? .null }
        return .null
    }
    subscript(_ i: Int) -> JSON {
        if case .array(let a) = self, i < a.count { return a[i] }
        return .null
    }
    var array: [JSON] { if case .array(let a) = self { return a }; return [] }
    var object: [String: JSON] { if case .object(let o) = self { return o }; return [:] }
    var string: String? { if case .string(let s) = self { return s }; return nil }
    var number: Double? { if case .number(let n) = self { return n }; return nil }
    var int: Int? { number.map { Int($0) } }
    var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    var isNull: Bool { if case .null = self { return true }; return false }
    var day: DayKey? { string.flatMap(DayKey.init) }

    var description: String {
        switch self {
        case .null: return "null"
        case .bool(let b): return String(b)
        case .number(let n): return n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        case .string(let s): return "\"\(s)\""
        case .array(let a): return "[" + a.map(\.description).joined(separator: ",") + "]"
        case .object(let o): return "{" + o.keys.sorted().map { "\"\($0)\":\(o[$0]!)" }.joined(separator: ",") + "}"
        }
    }

    /// The path of the first difference, or nil when equal. Strings compare scalar for scalar.
    func difference(_ other: JSON, at path: String = "$") -> String? {
        switch (self, other) {
        case (.null, .null): return nil
        case let (.bool(a), .bool(b)): return a == b ? nil : "\(path): \(a) != \(b)"
        case let (.number(a), .number(b)): return a == b ? nil : "\(path): \(a) != \(b)"
        case let (.string(a), .string(b)):
            return a.unicodeScalars.elementsEqual(b.unicodeScalars) ? nil : "\(path): \"\(a)\" != \"\(b)\""
        case let (.array(a), .array(b)):
            if a.count != b.count { return "\(path): \(a.count) items != \(b.count)" }
            for i in a.indices { if let d = a[i].difference(b[i], at: "\(path)[\(i)]") { return d } }
            return nil
        case let (.object(a), .object(b)):
            for k in Set(a.keys).union(b.keys).sorted() {
                if let d = (a[k] ?? .null).difference(b[k] ?? .null, at: "\(path).\(k)") { return d }
            }
            return nil
        default: return "\(path): \(self) != \(other)"
        }
    }
}

extension JSON: Encodable {
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let n): try c.encode(n)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }
}

/// A fixture value as one of the Swift types, through their own Decodable (nil for null).
func decode<T: Decodable>(_ type: T.Type, _ j: JSON) throws -> T? {
    if j.isNull { return nil }
    return try JSONDecoder().decode(T.self, from: JSONEncoder().encode(j))
}

/// The value of an Encodable as JSON, with its JS key names.
func json<T: Encodable>(_ v: T) -> JSON {
    let data = try! JSONEncoder().encode(v)
    return try! JSONDecoder().decode(JSON.self, from: data)
}

private let fixtureCache = FixtureCache()
private final class FixtureCache: @unchecked Sendable {
    let lock = NSLock()
    var files: [String: JSON] = [:]
}

/// Fixtures/<name>.json, decoded once per test process.
func fixture(_ name: String) throws -> JSON {
    fixtureCache.lock.lock(); defer { fixtureCache.lock.unlock() }
    if let j = fixtureCache.files[name] { return j }
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    let j = try JSONDecoder().decode(JSON.self, from: Data(contentsOf: url))
    fixtureCache.files[name] = j
    return j
}

/// Every mismatch of one walk over a fixture's rows.
struct Misses {
    let what: String
    var rows = 0
    var list: [String] = []

    init(_ what: String) { self.what = what }

    /// Counts a row; records it when `ok` is false.
    mutating func check(_ ok: Bool, _ message: @autoclosure () -> String) {
        rows += 1
        if !ok { list.append(message()) }
    }

    /// Counts a row; records the first difference between what Swift gave and what the web gave.
    mutating func same(_ swift: JSON, _ web: JSON, _ row: @autoclosure () -> String) {
        rows += 1
        if let d = swift.difference(web) { list.append("\(row()): \(d)") }
    }

    mutating func same(_ swift: String?, _ web: JSON, _ row: @autoclosure () -> String) {
        same(swift.map(JSON.string) ?? .null, web, row())
    }

    /// Expects no misses, and at least `atLeast` rows walked.
    func expectNone(atLeast: Int = 1, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(rows >= atLeast, "\(what): only \(rows) rows walked", sourceLocation: sourceLocation)
        #expect(list.isEmpty, "\(what): \(list.count) misses of \(rows); first: \(list.prefix(8).joined(separator: " | "))",
                sourceLocation: sourceLocation)
    }
}

/// A fixture instant ("2026-12-10T05:00:00.000Z") as a Date, exactly to the millisecond.
func instant(_ iso: String) -> Date {
    let u = Array(iso.utf8)
    func n(_ r: Range<Int>) -> Int { r.reduce(0) { $0 * 10 + Int(u[$1] - 48) } }
    let day = DayKey(y: n(0..<4), m: n(5..<7), d: n(8..<10))!
    let ms = ((day.epochDay * 24 + n(11..<13)) * 60 + n(14..<16)) * 60_000 + n(17..<19) * 1000 + n(20..<23)
    return Date(timeIntervalSince1970: Double(ms) / 1000)
}

extension Kind { init(_ j: JSON) { self = Kind(rawValue: j.string ?? "")! } }
