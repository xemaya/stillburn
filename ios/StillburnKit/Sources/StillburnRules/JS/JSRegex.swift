// A JS RegExp without the `u` flag (A; architecture.md 3.2). S0 stub: declarations only.

import Foundation

/// A JS RegExp without the `u` flag. \w \b \d are ASCII, \s is the JS set, `$` is end of input,
/// `i` folds as JS does. Translation rules live in make-words.mjs and are tested by the fixtures
/// and StillburnParity.
public struct JSRegex: @unchecked Sendable {
    public init(_ source: String, flags: String = "") { fatalError("stream A") }
    public func test(_ s: String) -> Bool { fatalError("stream A") }
    /// Groups, UTF-16 based like JS.
    public func exec(_ s: String) -> [String?]? { fatalError("stream A") }
    public func replacing(in s: String, with template: String) -> String { fatalError("stream A") }
}
