// JS string and number semantics (A; architecture.md 3.2): what the ported rules need of String.prototype and
// Number.prototype, exactly as JavaScriptCore does them. Proved by JSTests and by StillburnParity.

import Foundation

public enum JS {
    /// The JS WhiteSpace + LineTerminator set (`\s`, `trim`): TAB, LF, VT, FF, CR, the Zs space separators, U+2028,
    /// U+2029 and U+FEFF. Not U+0085, not U+180E, not U+200B.
    public static func isSpace(_ u: Unicode.Scalar) -> Bool {
        switch u.value {
        case 0x09...0x0D, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: return true
        default: return false
        }
    }

    /// String.prototype.trim.
    public static func trim(_ s: String) -> String {
        let u = s.unicodeScalars
        guard let first = u.firstIndex(where: { !isSpace($0) }) else { return "" }
        let last = u.lastIndex(where: { !isSpace($0) })!
        return String(u[first...last])
    }

    /// `s.trim().split(/\s+/)` with the JS whitespace set; "" -> [""] as JS does.
    public static func splitSpaces(_ s: String) -> [String] {
        let t = trim(s)
        if t.isEmpty { return [""] }
        var out: [String] = []
        var word = String.UnicodeScalarView()
        var inSpace = false
        for u in t.unicodeScalars {
            if isSpace(u) {
                if !inSpace { out.append(String(word)); word = String.UnicodeScalarView(); inSpace = true }
            } else {
                word.append(u); inSpace = false
            }
        }
        out.append(String(word))
        return out
    }

    /// String.prototype.toLowerCase: the full Unicode mappings with Final_Sigma ("ΟΔΟΣ" -> "οδος", "İ" -> "i̇"),
    /// through NSString, which applies the context the Swift standard library leaves out.
    public static func lower(_ s: String) -> String { NSString(string: s).lowercased }

    /// String.prototype.toUpperCase: the full mappings ("ß" -> "SS").
    public static func upper(_ s: String) -> String { NSString(string: s).uppercased }

    /// String.prototype.length: UTF-16 code units.
    public static func length(_ s: String) -> Int { s.utf16.count }

    /// String.prototype.slice, by UTF-16 offsets; negative offsets count from the end.
    public static func slice(_ s: String, _ start: Int, _ end: Int? = nil) -> String {
        let units = Array(s.utf16)
        let n = units.count
        func clamp(_ i: Int) -> Int { i < 0 ? max(0, n + i) : min(i, n) }
        let from = clamp(start)
        let to = clamp(end ?? n)
        guard from < to else { return "" }
        return String(decoding: units[from..<to], as: UTF16.self)
    }

    /// Math.round: the nearest integer, a tie going towards +infinity; -0.4 gives -0 (written "0" by String).
    /// Exact where `(x + 0.5).rounded(.down)` is not: 0.49999999999999994 gives 0.
    public static func round(_ x: Double) -> Double {
        guard x.isFinite else { return x }
        var r = x.rounded(.down)
        if x - r >= 0.5 { r += 1 }
        if r == 0 && x < 0 { return -0.0 }
        return r
    }

    /// Number.prototype.toFixed for |x| < 1e21 and 0...100 digits: the integer n for which n / 10^digits is nearest
    /// to the exact value of x, the larger on a tie (so 0.125 gives "0.13", 1.005 gives "1.00", -2.5 gives "-3").
    /// At 1e21 and above JS writes the number as String(x) does; that is not needed here and traps.
    public static func toFixed(_ x: Double, _ digits: Int) -> String {
        precondition((0...100).contains(digits), "toFixed: digits out of range")
        if x.isNaN { return "NaN" }
        precondition(abs(x) < 1e21, "toFixed: |x| >= 1e21 is not ported")
        let negative = x < 0
        let a = abs(x)
        // a = significand * 2^exponent exactly; n = floor(a * 10^digits + 1/2).
        var n: BigNat
        if a == 0 {
            n = BigNat(0)
        } else {
            let e = Int(a.exponent) - 52
            let m = a.significandBitPattern | (a.isNormal ? (1 << 52) : 0)
            let exponent = a.isNormal ? e : -1074
            var v = BigNat(m)
            for _ in 0..<digits { v.multiply(by: 10) }
            if exponent >= 0 {
                v.shiftLeft(exponent)
                n = v
            } else {
                v.multiply(by: 2)
                v.add(BigNat.power2(-exponent))
                v.shiftRight(-exponent + 1)
                n = v
            }
        }
        var text = n.decimal
        if digits > 0 {
            if text.count <= digits { text = String(repeating: "0", count: digits - text.count + 1) + text }
            text.insert(".", at: text.index(text.endIndex, offsetBy: -digits))
        }
        // JS writes "-0.00" for a negative x that rounds to zero, as toFixed takes the sign first.
        return negative ? "-" + text : text
    }

    /// The JS % operator on numbers: the sign of the dividend (fmod).
    public static func mod(_ a: Double, _ b: Double) -> Double { a.truncatingRemainder(dividingBy: b) }

    /// parseInt(s, 10): JS white space skipped, an optional sign, then the longest run of ASCII digits; nil (NaN) when
    /// there is none. Numbers beyond Int give nil (JS would give an inexact double; none occurs here).
    public static func parseInt10(_ s: String) -> Int? {
        var it = s.unicodeScalars.drop(while: isSpace).makeIterator()
        var c = it.next()
        var sign = 1
        if c == "-" || c == "+" { if c == "-" { sign = -1 }; c = it.next() }
        var n = 0
        var any = false
        while let d = c, ("0"..."9").contains(d) {
            let (m, o1) = n.multipliedReportingOverflow(by: 10)
            let (p, o2) = m.addingReportingOverflow(Int(d.value - 48))
            if o1 || o2 { return nil }
            n = p; any = true; c = it.next()
        }
        return any ? sign * n : nil
    }

    /// `s[0].toUpperCase() + s.slice(1)`: the first UTF-16 unit upper-cased with the full mappings ("ß" -> "SS"),
    /// a first character beyond the BMP left as it is (JS upper-cases a lone surrogate to itself); "" gives "".
    public static func capitalised(_ s: String) -> String {
        guard let first = s.unicodeScalars.first else { return "" }
        if first.value > 0xFFFF { return s }
        return upper(String(first)) + String(s.unicodeScalars.dropFirst())
    }
}

/// A small natural number of any size, for toFixed's exact arithmetic: 32-bit limbs, least significant first.
struct BigNat {
    var limbs: [UInt32]

    init(_ v: UInt64) {
        limbs = v == 0 ? [] : [UInt32(truncatingIfNeeded: v), UInt32(truncatingIfNeeded: v >> 32)]
        trim()
    }

    static func power2(_ k: Int) -> BigNat {
        var b = BigNat(1)
        b.shiftLeft(k)
        return b
    }

    mutating func trim() { while limbs.last == 0 { limbs.removeLast() } }

    mutating func multiply(by k: UInt32) {
        var carry: UInt64 = 0
        for i in limbs.indices {
            let p = UInt64(limbs[i]) * UInt64(k) + carry
            limbs[i] = UInt32(truncatingIfNeeded: p)
            carry = p >> 32
        }
        if carry > 0 { limbs.append(UInt32(carry)) }
    }

    mutating func add(_ o: BigNat) {
        var carry: UInt64 = 0
        let n = max(limbs.count, o.limbs.count)
        if limbs.count < n { limbs += Array(repeating: 0, count: n - limbs.count) }
        for i in 0..<n {
            let s = UInt64(limbs[i]) + UInt64(i < o.limbs.count ? o.limbs[i] : 0) + carry
            limbs[i] = UInt32(truncatingIfNeeded: s)
            carry = s >> 32
        }
        if carry > 0 { limbs.append(UInt32(carry)) }
    }

    mutating func shiftLeft(_ k: Int) {
        guard k > 0, !limbs.isEmpty else { return }
        let words = k / 32, bits = k % 32
        if bits > 0 {
            var carry: UInt32 = 0
            for i in limbs.indices {
                let v = limbs[i]
                limbs[i] = (v << UInt32(bits)) | carry
                carry = v >> UInt32(32 - bits)
            }
            if carry > 0 { limbs.append(carry) }
        }
        limbs.insert(contentsOf: Array(repeating: 0, count: words), at: 0)
    }

    mutating func shiftRight(_ k: Int) {
        guard k > 0 else { return }
        let words = k / 32, bits = k % 32
        if words >= limbs.count { limbs = []; return }
        limbs.removeFirst(words)
        if bits > 0 {
            for i in limbs.indices {
                let high: UInt32 = i + 1 < limbs.count ? limbs[i + 1] << UInt32(32 - bits) : 0
                limbs[i] = (limbs[i] >> UInt32(bits)) | high
            }
        }
        trim()
    }

    /// The decimal digits, "0" for zero.
    var decimal: String {
        if limbs.isEmpty { return "0" }
        var v = limbs
        var digits: [UInt8] = []
        while !v.isEmpty {
            var rem: UInt64 = 0
            for i in stride(from: v.count - 1, through: 0, by: -1) {
                let cur = (rem << 32) | UInt64(v[i])
                v[i] = UInt32(cur / 10)
                rem = cur % 10
            }
            digits.append(UInt8(rem) + 48)
            while v.last == 0 { v.removeLast() }
        }
        return String(decoding: digits.reversed(), as: UTF8.self)
    }
}
