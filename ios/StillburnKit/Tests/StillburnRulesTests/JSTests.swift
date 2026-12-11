// The JavaScript semantics the ports lean on (architecture.md 3.2): white space, case mapping with Final_Sigma, UTF-16
// lengths, toFixed, Math.round, %, and RegExp without the u flag. Each expectation is what JavaScriptCore gives.

import Foundation
import Testing
@testable import StillburnRules

/// The JS white-space set: WhiteSpace and LineTerminator (ECMA-262 12.2, 12.3), with U+FEFF and without U+0085,
/// U+180E and U+200B.
private let jsSpace: Set<UInt32> = Set([0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF]
    + Array(0x2000...0x200A))

@Test func whiteSpace() {
    for v in UInt32(0)...0xFFFF where !(0xD800...0xDFFF).contains(v) {
        #expect(JS.isSpace(Unicode.Scalar(v)!) == jsSpace.contains(v), "U+\(String(v, radix: 16))")
    }
    #expect(JS.trim("\u{FEFF}\u{3000} a b\u{2028}\u{A0}") == "a b")
    #expect(JS.trim("\u{85}a\u{200B}") == "\u{85}a\u{200B}")
    #expect(JS.splitSpaces("") == [""])
    // The same set in a pattern's \s and \S.
    #expect(JSRegex("^\\s+$").test("\u{FEFF}\u{2028}\u{1680}\u{9}"))
    #expect(!JSRegex("\\s").test("\u{85}\u{200B}\u{180E}"))
    #expect(JSRegex("\\S+", flags: "g").replacing(in: "a\u{85}b c\u{200B}", with: "x") == "x x")
    #expect(JSRegex("[\\s,]+", flags: "g").replacing(in: "a,\u{FEFF} b", with: "-") == "a-b")
}

@Test func caseMapping() {
    // Final_Sigma: a capital sigma at the end of a word lowers to the final form.
    #expect(JS.lower("\u{3A3}\u{3BF}\u{3C6}\u{3AF}\u{3B1} \u{39F}\u{394}\u{39F}\u{3A3}") == "\u{3C3}\u{3BF}\u{3C6}\u{3AF}\u{3B1} \u{3BF}\u{3B4}\u{3BF}\u{3C2}")
    #expect(JS.lower("\u{391}\u{3A3}.") == "\u{3B1}\u{3C2}.")
    #expect(JS.lower("\u{3A3}") == "\u{3C3}")
    // Dotted capital I lowers to i and a combining dot, whatever the locale.
    #expect(JS.lower("\u{130}stanbul").unicodeScalars.map(\.value) == [0x69, 0x307] + "stanbul".unicodeScalars.map(\.value))
    #expect(JS.upper("stra\u{DF}e") == "STRASSE")
    // Final_Sigma as ICU reads it (StillburnParity found these): nothing cased before it, or a cased letter after it,
    // keeps the plain sigma; case-ignorable scalars are passed over both ways, even those that are also cased.
    func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }
    #expect(same(JS.lower("\u{328}\u{3A3}"), "\u{328}\u{3C3}") && same(JS.lower("\u{2019}\u{3A3}"), "\u{2019}\u{3C3}"))
    #expect(same(JS.lower("eK\u{3A3}\u{2018}\u{1F3FB}\u{180E}\u{FE0F}\u{C9}"), "ek\u{3C3}\u{2018}\u{1F3FB}\u{180E}\u{FE0F}\u{E9}"))
    #expect(same(JS.lower("o\u{1E933}\u{30C}.\u{200D}\u{3A3}"), "o\u{1E933}\u{30C}.\u{200D}\u{3C2}"))
    #expect(same(JS.lower("\u{345}\u{3A3}"), "\u{345}\u{3C3}") && same(JS.lower("A\u{3A3}\u{345}"), "a\u{3C2}\u{345}"))
    #expect(same(JS.lower("A\u{2B0}\u{3A3}"), "a\u{2B0}\u{3C2}") && same(JS.lower("A\u{3A3}\u{2B0}B"), "a\u{3C3}\u{2B0}b"))
    #expect(same(JS.lower("A" + String(repeating: "\u{301}", count: 300) + "\u{3A3}"), "a" + String(repeating: "\u{301}", count: 300) + "\u{3C2}"))
    // A leading U+FEFF stays, as in JS (NSString(string:) would drop it; StillburnParity found it).
    #expect(JS.lower("\u{FEFF}").unicodeScalars.map(\.value) == [0xFEFF])
    #expect(JS.lower("\u{FEFF}A").unicodeScalars.map(\.value) == [0xFEFF, 0x61])
    #expect(JS.upper("\u{FEFF}\u{275B}").unicodeScalars.map(\.value) == [0xFEFF, 0x275B])
    #expect(JS.capitalised("say it") == "Say it" && JS.capitalised("") == "")
}

@Test func utf16Lengths() {
    #expect(JS.length("a") == 1 && JS.length("\u{E9}") == 1 && JS.length("e\u{301}") == 2)
    #expect(JS.length("\u{1F600}") == 2 && JS.length("\u{939}\u{94D}\u{930}\u{940}\u{903}") == 5)
    #expect(JS.slice("a\u{1F600}b", 3) == "b" && JS.slice("abc", -2) == "bc" && JS.slice("abc", 2, 1) == "")
}

@Test func toFixed() {
    let cases: [(Double, Int, String)] = [
        (1.005, 2, "1.00"), (0.125, 2, "0.13"), (1.5, 0, "2"), (2.5, 0, "3"), (-2.5, 0, "-3"), (-1.5, 0, "-2"),
        (0, 2, "0.00"), (-0.0, 2, "0.00"), (-0.0001, 2, "-0.00"), (0.000001, 7, "0.0000010"), (123.456, 1, "123.5"),
        (1e20, 2, "100000000000000000000.00"), (0.1, 20, "0.10000000000000000555"), (5e-324, 2, "0.00"), (29.53058867, 1, "29.5"),
    ]
    for (x, d, want) in cases { #expect(JS.toFixed(x, d) == want, "(\(x)).toFixed(\(d))") }
}

@Test func round() {
    let cases: [(Double, Double)] = [
        (2.5, 3), (-2.5, -2), (1.5, 2), (-1.5, -1), (0.49999999999999994, 0), (4503599627370495.5, 4503599627370496), (-0.6, -1), (7, 7),
    ]
    for (x, want) in cases { #expect(JS.round(x) == want, "Math.round(\(x))") }
    #expect(JS.round(-0.4).sign == .minus && JS.round(-0.4) == 0)
    #expect(JS.round(0.4).sign == .plus)
}

@Test func remainder() {
    #expect(JS.mod(-7, 3) == -1 && JS.mod(7, -3) == 1 && JS.mod(5.5, 2) == 1.5 && JS.mod(-0.0, 3).sign == .minus)
    #expect(JS.parseInt10(" \u{FEFF}-42px") == -42 && JS.parseInt10("x1") == nil && JS.parseInt10("+7") == 7)
}

@Test func regexWithoutUnicode() {
    // \w, \d and \b are ASCII.
    #expect(!JSRegex("\\w").test("\u{E9}") && !JSRegex("\\d").test("\u{662}") && JSRegex("\\bcaf\\b").test("caf\u{E9}"))
    // . stops at the four line ends only; $ is the end of the input.
    #expect(JSRegex("^a.b$").test("a\u{85}b") && !JSRegex("^a.b$").test("a\u{2028}b") && !JSRegex("a$").test("a\n"))
    // A brace that opens no quantifier is literal; [] matches nothing and [^] anything.
    #expect(JSRegex("a{,2}").test("a{,2}") && JSRegex("^x{2}$").test("xx") && !JSRegex("[]").test("a") && JSRegex("^[^]$").test("\n"))
    // Groups, lookarounds, alternation and the replacement template.
    #expect(JSRegex("(?:ab)+(?=c)").test("ababc") && JSRegex("(?<!x)y").test("ay") && !JSRegex("(?<!x)y").test("xy"))
    #expect(JSRegex("(\\w+) (\\w+)").replacing(in: "hello world", with: "$2 $1 $$ [$&]") == "world hello $ [hello world]")
    #expect(JSRegex("o", flags: "g").replacing(in: "foo", with: "0") == "f00" && JSRegex("o").replacing(in: "foo", with: "0") == "f0o")
    #expect(JSRegex("ab", flags: "i").test("xAB"))
    #expect(JSRegex("(a)|(b)").exec("b")! == ["b", nil, "b"])
}
