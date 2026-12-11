// A JS RegExp without the `u` flag (A; architecture.md 3.2), on NSRegularExpression.
//
// The generated pattern files keep each pattern's JS source verbatim (make-words.mjs); the translation to ICU happens
// here, once per pattern, so a pattern reads in Swift exactly as it reads in web/js. What changes on the way:
//   \d \w \b and their negations are ASCII, as JS without `u` reads them (ICU's are Unicode);
//   \s is the JS white-space set (JS.isSpace), never ICU's;
//   `.` is anything but \n \r U+2028 U+2029 (ICU also stops at U+0085, VT and FF);
//   `$` is the end of the input only (ICU's also matches before a final line break);
//   \v is VT and an unknown letter escape is the letter itself (ICU reads \v \h \R \X and others as classes);
//   inside [...], `[` `&` and a `-` that is not a range are literal (ICU reads set operations);
//   `{` that does not open a quantifier is literal (Annex B);
//   [] matches nothing and [^] anything.
// Flags: `g` makes `replacing` replace every match; `i` folds case (exact for ASCII, which is all the ports use).
// Proved by the safety, bounds and where fixtures and by StillburnParity.

import Foundation

public struct JSRegex: @unchecked Sendable {
    public let source: String
    public let flags: String
    let regex: NSRegularExpression

    public init(_ source: String, flags: String = "") {
        self.source = source
        self.flags = flags
        var options: NSRegularExpression.Options = []
        if flags.contains("i") { options.insert(.caseInsensitive) }
        let pattern = JSRegex.translate(source, dotAll: flags.contains("s"), multiline: flags.contains("m"))
        do {
            regex = try NSRegularExpression(pattern: pattern, options: options)
        } catch {
            preconditionFailure("JSRegex: cannot read /\(source)/ (ICU: \(pattern))")
        }
    }

    /// RegExp.prototype.test (no lastIndex: a global pattern is still tested from the start).
    public func test(_ s: String) -> Bool {
        regex.firstMatch(in: s, options: [], range: NSRange(location: 0, length: s.utf16.count)) != nil
    }

    /// RegExp.prototype.exec: the match and its groups (nil for a group that did not take part), by UTF-16 ranges.
    public func exec(_ s: String) -> [String?]? {
        let ns = s as NSString
        guard let m = regex.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
    }

    /// String.prototype.replace(re, template): the first match, or every match with the `g` flag. The template reads
    /// `$$`, `$&`, `` $` ``, `$'` and `$1`...`$99` as JS does.
    public func replacing(in s: String, with template: String) -> String {
        let ns = s as NSString
        let all = regex.matches(in: s, options: [], range: NSRange(location: 0, length: ns.length))
        let matches = flags.contains("g") ? all : Array(all.prefix(1))
        guard !matches.isEmpty else { return s }
        let t = Array(template.utf16)
        var out: [UInt16] = []
        var at = 0
        let units = Array(s.utf16)
        for m in matches {
            let r = m.range
            out += units[at..<r.location]
            var i = 0
            while i < t.count {
                let c = t[i]
                guard c == 0x24, i + 1 < t.count else { out.append(c); i += 1; continue } // `$`
                let n = t[i + 1]
                switch n {
                case 0x24: out.append(0x24); i += 2
                case 0x26: out += units[r.location..<(r.location + r.length)]; i += 2
                case 0x60: out += units[0..<r.location]; i += 2
                case 0x27: out += units[(r.location + r.length)...]; i += 2
                case 0x30...0x39:
                    var group = Int(n - 0x30)
                    var used = 2
                    if i + 2 < t.count, (0x30...0x39).contains(t[i + 2]), group * 10 + Int(t[i + 2] - 0x30) < m.numberOfRanges {
                        group = group * 10 + Int(t[i + 2] - 0x30); used = 3
                    }
                    if group >= 1 && group < m.numberOfRanges {
                        let g = m.range(at: group)
                        if g.location != NSNotFound { out += units[g.location..<(g.location + g.length)] }
                        i += used
                    } else {
                        out.append(c); i += 1
                    }
                default: out.append(c); i += 1
                }
            }
            at = r.location + r.length
        }
        out += units[at...]
        return String(decoding: out, as: UTF16.self)
    }

    // MARK: - Translation

    static let word = "A-Za-z0-9_"
    /// JS white space as ICU set content (JS.isSpace, written numerically).
    static let space = "\\x{9}-\\x{D}\\x{20}\\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{2028}\\x{2029}\\x{202F}\\x{205F}\\x{3000}\\x{FEFF}"
    static let lineEnds = "\\x{A}\\x{D}\\x{2028}\\x{2029}"

    /// The ICU pattern for a JS source (non-unicode mode).
    static func translate(_ source: String, dotAll: Bool, multiline: Bool) -> String {
        let s = Array(source.unicodeScalars)
        var out = ""
        var i = 0
        func hex(_ v: UInt32) -> String { "\\x{" + String(v, radix: 16, uppercase: true) + "}" }
        func isHex(_ u: Unicode.Scalar) -> Bool { ("0"..."9").contains(u) || ("a"..."f").contains(u) || ("A"..."F").contains(u) }
        /// A code point escape at s[j] (after the backslash): \uXXXX, \xXX, \cX, \0, or the control escapes.
        func codeEscape(_ j: Int) -> (value: UInt32, length: Int)? {
            let c = s[j]
            switch c {
            case "n": return (0x0A, 1)
            case "r": return (0x0D, 1)
            case "t": return (0x09, 1)
            case "f": return (0x0C, 1)
            case "v": return (0x0B, 1)
            case "0" where j + 1 >= s.count || !("0"..."9").contains(s[j + 1]): return (0, 1)
            case "u" where j + 4 < s.count && s[(j + 1)...(j + 4)].allSatisfy(isHex):
                return (UInt32(String(String.UnicodeScalarView(s[(j + 1)...(j + 4)])), radix: 16)!, 5)
            case "x" where j + 2 < s.count && s[(j + 1)...(j + 2)].allSatisfy(isHex):
                return (UInt32(String(String.UnicodeScalarView(s[(j + 1)...(j + 2)])), radix: 16)!, 3)
            case "c" where j + 1 < s.count && (("a"..."z").contains(s[j + 1]) || ("A"..."Z").contains(s[j + 1])):
                return (s[j + 1].value % 32, 2)
            default: return nil
            }
        }
        /// A literal scalar, safe in ICU outside or inside a class.
        func literal(_ u: Unicode.Scalar) -> String {
            if u.value > 0x7E || u.value < 0x20 { return hex(u.value) }
            if ("a"..."z").contains(u) || ("A"..."Z").contains(u) || ("0"..."9").contains(u) || u == " " || u == "_" { return String(u) }
            return "\\" + String(u)
        }
        while i < s.count {
            let c = s[i]
            switch c {
            case "\\":
                guard i + 1 < s.count else { out += "\\\\"; i += 1; continue }
                let n = s[i + 1]
                switch n {
                case "d": out += "[0-9]"; i += 2
                case "D": out += "[^0-9]"; i += 2
                case "w": out += "[\(word)]"; i += 2
                case "W": out += "[^\(word)]"; i += 2
                case "s": out += "[\(space)]"; i += 2
                case "S": out += "[^\(space)]"; i += 2
                case "b": out += "(?:(?<=[\(word)])(?![\(word)])|(?<![\(word)])(?=[\(word)]))"; i += 2
                case "B": out += "(?:(?<=[\(word)])(?=[\(word)])|(?<![\(word)])(?![\(word)]))"; i += 2
                case "1"..."9":
                    var j = i + 1
                    while j < s.count, ("0"..."9").contains(s[j]) { j += 1 }
                    out += "\\" + String(String.UnicodeScalarView(s[(i + 1)..<j])); i = j
                default:
                    if let e = codeEscape(i + 1) { out += hex(e.value); i += 1 + e.length } else { out += literal(n); i += 2 }
                }
            case "[":
                // A class: atoms and class escapes, then ranges between two atoms.
                var j = i + 1
                var negate = false
                if j < s.count, s[j] == "^" { negate = true; j += 1 }
                enum Item { case atom(UInt32), set(String), dash }
                var items: [Item] = []
                while j < s.count, s[j] != "]" {
                    if s[j] == "\\", j + 1 < s.count {
                        let n = s[j + 1]
                        switch n {
                        case "d": items.append(.set("0-9")); j += 2
                        case "D": items.append(.set("[^0-9]")); j += 2
                        case "w": items.append(.set(word)); j += 2
                        case "W": items.append(.set("[^\(word)]")); j += 2
                        case "s": items.append(.set(space)); j += 2
                        case "S": items.append(.set("[^\(space)]")); j += 2
                        case "b": items.append(.atom(0x08)); j += 2
                        default:
                            if let e = codeEscape(j + 1) { items.append(.atom(e.value)); j += 1 + e.length } else { items.append(.atom(n.value)); j += 2 }
                        }
                    } else if s[j] == "-" {
                        items.append(.dash); j += 1
                    } else {
                        items.append(.atom(s[j].value)); j += 1
                    }
                }
                precondition(j < s.count, "JSRegex: unterminated class in /\(source)/")
                var body = ""
                var k = 0
                while k < items.count {
                    if case .atom(let a) = items[k], k + 2 < items.count, case .dash = items[k + 1], case .atom(let b) = items[k + 2] {
                        body += literal(Unicode.Scalar(a)!) + "-" + literal(Unicode.Scalar(b)!); k += 3; continue
                    }
                    switch items[k] {
                    case .atom(let a): body += literal(Unicode.Scalar(a) ?? "\u{FFFD}")
                    case .set(let set): body += set
                    case .dash: body += "\\-"
                    }
                    k += 1
                }
                if items.isEmpty { out += negate ? "[\\s\\S]" : "(?!)" } else { out += (negate ? "[^" : "[") + body + "]" }
                i = j + 1
            case ".":
                out += dotAll ? "[\\s\\S]" : "[^\(lineEnds)]"; i += 1
            case "$":
                out += multiline ? "(?=[\(lineEnds)]|\\z)" : "\\z"; i += 1
            case "^":
                out += multiline ? "(?:(?<=[\(lineEnds)])|\\A)" : "\\A"; i += 1
            case "{":
                // A quantifier {n}, {n,} or {n,m}; anything else is a literal brace.
                var j = i + 1
                var digits = 0
                while j < s.count, ("0"..."9").contains(s[j]) { j += 1; digits += 1 }
                var ok = digits > 0
                if ok, j < s.count, s[j] == "," { j += 1; while j < s.count, ("0"..."9").contains(s[j]) { j += 1 } }
                ok = ok && j < s.count && s[j] == "}"
                if ok { out += String(String.UnicodeScalarView(s[i...j])); i = j + 1 } else { out += "\\{"; i += 1 }
            case "}":
                out += "\\}"; i += 1
            case "(":
                // Group openers are the same in ICU: (?: (?= (?! (?<= (?<! (?<name>.
                var j = i + 1
                if j < s.count, s[j] == "?" {
                    j += 1
                    if j < s.count, s[j] == "<", j + 1 < s.count, s[j + 1] != "=", s[j + 1] != "!" {
                        while j < s.count, s[j] != ">" { j += 1 }
                    } else if j < s.count, s[j] == "<" {
                        j += 1
                    }
                    j += 1
                }
                out += String(String.UnicodeScalarView(s[i..<min(j, s.count)])); i = j
            case ")", "|", "*", "+", "?":
                out += String(c); i += 1
            default:
                out += literal(c); i += 1
            }
        }
        return out
    }
}
