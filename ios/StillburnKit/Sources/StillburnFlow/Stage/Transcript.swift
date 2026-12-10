// The walk transcript (architecture.md 3.9, grammar 5.4): one line per visible change, answer, event, request
// and store write, at its stage time. Both runners write it byte for byte.

import Foundation

nonisolated public struct TranscriptLine: Equatable, Sendable {
    public let t: StageMS
    public let text: String
    public init(t: StageMS, text: String) { self.t = t; self.text = text }
}

public final class Transcript {
    public private(set) var lines: [TranscriptLine] = []

    public init() {}

    public func append(_ t: StageMS, _ text: String) { lines.append(TranscriptLine(t: t, text: text)) }

    /// "%7.0f  text" per line, each line ending in a newline. The time is rounded as JS Math.round does (half up),
    /// so both runners agree on fractional stage times. Ids and signed transactions are normalised:
    /// `"appAccountToken":"<uuid>"` -> `<acct>`, any other UUID -> `<id:n>`, a JWS -> `<jws:n>`, numbered by first
    /// appearance.
    public func render() -> String {
        var ids: [String: Int] = [:]
        var jws: [String: Int] = [:]
        var out = ""
        for line in lines {
            let t = (line.t + 0.5).rounded(.down)
            let stamp = t.isFinite ? String(Int64(t)) : String(describing: t)
            out += String(repeating: " ", count: max(0, 7 - stamp.count)) + stamp + "  " + Self.normalise(line.text, ids: &ids, jws: &jws) + "\n"
        }
        return out
    }

    /// The rendered transcript with every quoted text masked as "…" (walks compared in structure mode until A lands).
    public func structure() -> String { Self.masked(render()) }

    /// A rendered transcript (or golden) with every quoted text masked as "…": structure mode (5.5).
    public static func masked(_ s: String) -> String {
        replacing(Self.quoted, in: s) { _ in "\"\u{2026}\"" }
    }

    private static let acct = try! NSRegularExpression(pattern: "(\"appAccountToken\"\\s*:\\s*\")[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\"")
    private static let uuid = try! NSRegularExpression(pattern: "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}")
    private static let signed = try! NSRegularExpression(pattern: "eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+")
    private static let quoted = try! NSRegularExpression(pattern: "\"[^\"\\n]*\"")

    static func normalise(_ s: String, ids: inout [String: Int], jws: inout [String: Int]) -> String {
        var s = replacing(acct, in: s) { m in m[1] + "<acct>\"" }
        var seenJWS = jws
        s = replacing(signed, in: s) { m in
            let n = seenJWS[m[0]] ?? (seenJWS.count + 1)
            seenJWS[m[0]] = n
            return "<jws:\(n)>"
        }
        jws = seenJWS
        var seenIDs = ids
        s = replacing(uuid, in: s) { m in
            let key = m[0].lowercased()
            let n = seenIDs[key] ?? (seenIDs.count + 1)
            seenIDs[key] = n
            return "<id:\(n)>"
        }
        ids = seenIDs
        return s
    }

    /// Replaces every match of `re` in `s` with `f(groups)`, groups[0] being the whole match.
    static func replacing(_ re: NSRegularExpression, in s: String, _ f: ([String]) -> String) -> String {
        let ns = s as NSString
        var out = ""
        var last = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let groups = (0..<m.numberOfRanges).map { i -> String in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
            out += f(groups)
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }
}

/// Numbers as a JS template string writes them (ECMA-262 Number::toString): 850, 0.5, 0.000001, 1e-7,
/// 123456789012345680000, 1e+21, Infinity. Built from Swift's shortest round-trip digits, which are the digits JS
/// picks; plain from 1e-6 up to 1e21, exponent form outside (S0 review B8).
enum JSNumber {
    static func format(_ x: Double) -> String {
        if x.isNaN { return "NaN" }
        if x.isInfinite { return x < 0 ? "-Infinity" : "Infinity" }
        if x == 0 { return "0" }
        if x < 0 { return "-" + format(-x) }
        let (digits, n) = shortest(x)
        let k = digits.count
        if k <= n && n <= 21 { return digits + String(repeating: "0", count: n - k) }
        if 0 < n && n <= 21 { return String(digits.prefix(n)) + "." + String(digits.dropFirst(n)) }
        if -6 < n && n <= 0 { return "0." + String(repeating: "0", count: -n) + digits }
        let e = n - 1
        let exp = "e" + (e < 0 ? "-" : "+") + String(abs(e))
        return k == 1 ? digits + exp : String(digits.prefix(1)) + "." + String(digits.dropFirst()) + exp
    }

    /// The shortest round-trip decimal digits of a positive finite x, without leading or trailing zeros, and n such
    /// that x = 0.<digits> x 10^n (the k and n of Number::toString).
    static func shortest(_ x: Double) -> (digits: String, n: Int) {
        let text = "\(x)"
        let parts = text.split(separator: "e", maxSplits: 1)
        let mantissa = String(parts[0])
        let exponent = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        let pieces = mantissa.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let whole = String(pieces[0])
        let fraction = pieces.count > 1 ? String(pieces[1]) : ""
        var all = whole + fraction
        var point = whole.count + exponent
        while all.hasPrefix("0") {
            all.removeFirst()
            point -= 1
        }
        while all.hasSuffix("0") { all.removeLast() }
        return (all.isEmpty ? "0" : all, point)
    }
}
