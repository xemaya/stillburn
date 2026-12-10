// JS string and number semantics (A; architecture.md 3.2). S0 stub: declarations only.

import Foundation

public enum JS {
    /// The JS WhiteSpace + LineTerminator set: includes U+FEFF, excludes U+0085 and U+200B.
    public static func isSpace(_ u: Unicode.Scalar) -> Bool { fatalError("stream A") }
    public static func trim(_ s: String) -> String { fatalError("stream A") }
    /// `s.trim().split(/\s+/)` with the JS whitespace set; "" -> [""] as JS does.
    public static func splitSpaces(_ s: String) -> [String] { fatalError("stream A") }
    /// Through NSString, so Final_Sigma applies.
    public static func lower(_ s: String) -> String { fatalError("stream A") }
    public static func upper(_ s: String) -> String { fatalError("stream A") }
    /// UTF-16 code units.
    public static func length(_ s: String) -> Int { fatalError("stream A") }
    /// UTF-16 offsets.
    public static func slice(_ s: String, _ start: Int, _ end: Int? = nil) -> String { fatalError("stream A") }
    /// Math.round = (x + 0.5).rounded(.down)
    public static func round(_ x: Double) -> Double { fatalError("stream A") }
    public static func toFixed(_ x: Double, _ digits: Int) -> String { fatalError("stream A") }
    /// JS % = truncatingRemainder
    public static func mod(_ a: Double, _ b: Double) -> Double { fatalError("stream A") }
    public static func parseInt10(_ s: String) -> Int? { fatalError("stream A") }
    public static func capitalised(_ s: String) -> String { fatalError("stream A") }
}
