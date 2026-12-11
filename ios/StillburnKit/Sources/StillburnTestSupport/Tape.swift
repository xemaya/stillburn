// The server's answers the web oracle recorded for a walk (B; architecture.md 5.3 step 6): `tapes/<id>.json`, written by
// `ios/tools/walk/run.mjs` only, never by hand. Each call is a request the web made (method, path, canonical body) and
// the answer it got (status and body), in the order the web made them. Ids and signed transactions are placeholders,
// `<id:n>` and `<jws:n>`, numbered by first appearance over the tape; the account token is `<acct>` and the invite code
// `<invite>` (tape.mjs). TapeAPI replays it.
//
// JSONValue writes JSON the way tape.mjs canonicalJSON does (JSON.stringify of the value with its keys sorted at every
// level and its null members left out), so a body the app sends can be compared with the web's byte for byte.

import Foundation

nonisolated public struct Tape: Sendable, Equatable, Decodable {
    nonisolated public struct Call: Sendable, Equatable, Decodable {
        public let method: String
        /// Path and query, as the web asked for them.
        public let path: String
        /// The canonical JSON the web sent, or nil for a request without a body.
        public let body: String?
        /// The answer's status; 0 when the walk's fault took the network away (`offline`).
        public let status: Int
        /// The answer's body, canonical; nil when it had none.
        public let response: JSONValue?
        /// The fetch failed as a lost network fails it: there was no answer.
        public let offline: Bool?
        /// The walk's fault held the answer back this long (ms): it arrives that much later (TapeAPI).
        public let delayMs: Double?

        public init(method: String, path: String, body: String?, status: Int, response: JSONValue?, offline: Bool? = nil,
                    delayMs: Double? = nil) {
            self.method = method; self.path = path; self.body = body; self.status = status
            self.response = response; self.offline = offline; self.delayMs = delayMs
        }

        /// `POST /api/event`: fire and forget on both sides, so it may be asked for out of the tape's order (TapeAPI).
        public var isEvent: Bool { method == "POST" && path == "/api/event" }
        public var describe: String { "\(method) \(path)" + (body.map { " " + $0 } ?? "") }
    }

    public let id: String
    /// The sha256 of every source the tape was made from (sources.mjs; `run.mjs --check`'s fast path).
    public let sources: String
    /// The walk's `server` object the oracle's server was started with.
    public let server: FakeServerConfig
    public let calls: [Call]

    public init(id: String, sources: String = "", server: FakeServerConfig, calls: [Call]) {
        self.id = id; self.sources = sources; self.server = server; self.calls = calls
    }

    /// `tapes/<id>.json` beside the walks (Walk.directory).
    @MainActor public static func load(_ id: String) throws -> Tape {
        try decode(Data(contentsOf: Walk.directory.appendingPathComponent("tapes/\(id).json")))
    }

    public static func decode(_ data: Data) throws -> Tape { try JSONDecoder().decode(Tape.self, from: data) }

    /// The ids of every tape beside the walks.
    @MainActor public static func all() throws -> [String] {
        let dir = Walk.directory.appendingPathComponent("tapes", isDirectory: true)
        guard FileManager.default.fileExists(atPath: dir.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".json") }.sorted()
            .map { String($0.dropLast(5)) }
    }
}

/// A JSON value as JavaScript sees it: one number type, objects without order.
nonisolated public enum JSONValue: Sendable, Equatable, Decodable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let x = try? c.decode(Double.self) { self = .number(x) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    /// Reads JSON text (JSONDecoder, which reads true and false only as booleans and numbers only as numbers).
    public static func parse(_ text: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }

    /// tape.mjs canonicalJSON: JSON.stringify with keys sorted by UTF-16 code unit at every level and null members of
    /// objects left out (null array elements stay).
    public var canonical: String {
        var s = ""
        write(into: &s)
        return s
    }

    /// The same value with every string (keys untouched) passed through `f`.
    public func mapStrings(_ f: (String) -> String) -> JSONValue {
        switch self {
        case .string(let s): return .string(f(s))
        case .array(let a): return .array(a.map { $0.mapStrings(f) })
        case .object(let o): return .object(o.mapValues { $0.mapStrings(f) })
        default: return self
        }
    }

    public subscript(key: String) -> JSONValue? {
        if case .object(let o) = self { return o[key] }
        return nil
    }

    private func write(into s: inout String) {
        switch self {
        case .null: s += "null"
        case .bool(let b): s += b ? "true" : "false"
        case .number(let x): s += JSONValue.number(x)
        case .string(let t): JSONValue.quote(t, into: &s)
        case .array(let a):
            s += "["
            for (i, v) in a.enumerated() {
                if i > 0 { s += "," }
                v.write(into: &s)
            }
            s += "]"
        case .object(let o):
            s += "{"
            var first = true
            for k in o.keys.sorted(by: { $0.utf16.lexicographicallyPrecedes($1.utf16) }) {
                guard let v = o[k] else { continue }
                if case .null = v { continue }
                if !first { s += "," }
                first = false
                JSONValue.quote(k, into: &s)
                s += ":"
                v.write(into: &s)
            }
            s += "}"
        }
    }

    /// JSON.stringify of a string: `"` and `\` escaped, the C0 controls as `\b \f \n \r \t` or `\u00xx`, the rest as is.
    static func quote(_ t: String, into s: inout String) {
        s += "\""
        for u in t.unicodeScalars {
            switch u {
            case "\"": s += "\\\""
            case "\\": s += "\\\\"
            case "\u{08}": s += "\\b"
            case "\u{0C}": s += "\\f"
            case "\n": s += "\\n"
            case "\r": s += "\\r"
            case "\t": s += "\\t"
            default:
                if u.value < 0x20 {
                    let hex = String(u.value, radix: 16)
                    s += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                } else {
                    s.unicodeScalars.append(u)
                }
            }
        }
        s += "\""
    }

    /// JSON.stringify of a number (Number::toString; null when not finite, "0" for -0).
    public static func number(_ x: Double) -> String {
        guard x.isFinite else { return "null" }
        if x == 0 { return "0" }
        if x < 0 { return "-" + number(-x) }
        let (digits, n) = shortest(x)
        let k = digits.count
        if k <= n && n <= 21 { return digits + String(repeating: "0", count: n - k) }
        if 0 < n && n <= 21 { return String(digits.prefix(n)) + "." + String(digits.dropFirst(n)) }
        if -6 < n && n <= 0 { return "0." + String(repeating: "0", count: -n) + digits }
        let e = n - 1
        let exp = "e" + (e < 0 ? "-" : "+") + String(abs(e))
        return k == 1 ? digits + exp : String(digits.prefix(1)) + "." + String(digits.dropFirst()) + exp
    }

    /// The shortest round-trip digits of a positive finite x and n such that x = 0.<digits> x 10^n. Swift's description
    /// is the shortest round-trip form too ("1.2", "1e-07", "12345.0").
    private static func shortest(_ x: Double) -> (String, Int) {
        let text = "\(x)"
        let parts = text.split(separator: "e", maxSplits: 1)
        let exponent = parts.count > 1 ? Int(parts[1].replacingOccurrences(of: "+", with: "")) ?? 0 : 0
        let pieces = parts[0].split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let whole = String(pieces[0])
        var all = whole + (pieces.count > 1 ? String(pieces[1]) : "")
        var point = whole.count + exponent
        while all.hasPrefix("0") {
            all.removeFirst()
            point -= 1
        }
        while all.hasSuffix("0") { all.removeLast() }
        return (all, point)
    }
}
