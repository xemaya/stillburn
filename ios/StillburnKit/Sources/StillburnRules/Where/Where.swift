// Where she is, for the help lines (A; architecture.md 3.5). S0 stub: declarations only.
// S0 review A1: a line is copy.js CRISIS.lines' triple, [what she taps, who answers, the link], because the links
// cannot be rebuilt from numbers (three are sms: links with a body, `other` is an https directory); the emergency
// numbers are a list (IE has two) and empty for `other`, where the web says CRISIS.dangerElsewhere instead.

import Foundation

public struct HelpLine: Codable, Equatable, Sendable {
    /// What she taps: "Call or text 988".
    public let what: String
    /// Who answers (the web's span): "988 Lifeline".
    public let service: String
    /// The link as the web writes it: "tel:988", "sms:741741?&body=HOME", or the help directory's https address.
    public let href: String
    public init(what: String, service: String, href: String) { self.what = what; self.service = service; self.href = href }
}

public enum Where {
    /// where.js, exact.
    public static func countryOf(zone: String, languages: [String]) -> HelpCountry { fatalError("stream A") }
    // native: help-storefront
    public static func helpCountry(storefront: String?, zone: String, languages: [String]) -> HelpCountry { fatalError("stream A") }
    /// CRISIS.lines[c], or CRISIS.lines.other.
    public static func lines(for c: HelpCountry) -> [HelpLine] { fatalError("stream A") }
    /// CRISIS.emergency[c]: the first is the one the call row dials; empty for `other`.
    public static func emergency(for c: HelpCountry) -> [String] { fatalError("stream A") }
}
