// Where she is, for the help lines (A; architecture.md 3.5): where.js, plus the storefront (help-storefront) and the
// help a phone that says nothing of where it is gets (no-country, Q45). A line is copy.js CRISIS.lines' triple,
// [what she taps, who answers, the link], because the links cannot be rebuilt from numbers (three are sms: links with a
// body, `other` is an https directory); the emergency numbers are a list (IE has two) and empty for `other`, where the
// web says CRISIS.dangerElsewhere instead (S0 review A1).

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
    // js: where.js#countryOf 445a7e03
    /// where.js, exact: the zone first, because it moves with the phone; the region of her languages only when the zone
    /// says nothing.
    public static func countryOf(zone: String, languages: [String]) -> HelpCountry {
        if Safety.isASCII(zone), let c = ZONES[zone] { return c }
        if zone.utf8.starts(with: "Australia/".utf8) { return .AU }
        if US.test(zone) { return .US }
        if CA.test(zone) { return .CA }
        if !SILENT.test(zone) { return .other }
        for tag in languages {
            let parts = tag.unicodeScalars.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == "_" }
            guard parts.count > 1 else { continue }
            let region = JS.upper(String(String.UnicodeScalarView(parts[1])))
            if Safety.isASCII(region), let c = REGIONS[region] { return c }
        }
        return .other
    }

    /// The App Store countries with their own lines, by the storefront's alpha-3 code.
    static let storefronts: [String: HelpCountry] = ["USA": .US, "GBR": .GB, "CAN": .CA, "AUS": .AU, "IRL": .IE, "NZL": .NZ]

    // native: help-storefront
    /// The storefront's country when it is one with its own lines (Q43 a), else where.js on the zone and languages.
    public static func helpCountry(storefront: String?, zone: String, languages: [String]) -> HelpCountry {
        if let s = storefront, let c = storefronts[s] { return c }
        return countryOf(zone: zone, languages: languages)
    }

    // native: no-country
    /// Whether anything says where the phone is: a storefront, a zone that names a place, or a language with a region.
    /// A script alone ("zh-Hans", "sr-Latn") says nothing, so with a silent zone it gets the no-country lines.
    public static func knowsCountry(storefront: String?, zone: String, languages: [String]) -> Bool {
        if storefront != nil || !SILENT.test(zone) { return true }
        return languages.contains(where: hasRegion)
    }

    /// A BCP 47 region in a language tag: a subtag after the first that is two ASCII letters or three ASCII digits
    /// ("zh-Hant-TW", "es-419"). A four-letter script and longer variants are passed over; nothing after a singleton
    /// (an extension or private use, "-u-", "-x-") counts.
    static func hasRegion(_ tag: String) -> Bool {
        let letter = { (u: Unicode.Scalar) in (0x41...0x5A).contains(u.value) || (0x61...0x7A).contains(u.value) }
        let digit = { (u: Unicode.Scalar) in (0x30...0x39).contains(u.value) }
        for part in tag.unicodeScalars.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "-" || $0 == "_" }).dropFirst() {
            if part.count == 1 { return false }
            if part.count == 2, part.allSatisfy(letter) { return true }
            if part.count == 3, part.allSatisfy(digit) { return true }
        }
        return false
    }

    /// CRISIS.lines[c]; `other` is the international directory.
    public static func lines(for c: HelpCountry) -> [HelpLine] { CRISIS.lines[c] }

    /// CRISIS.emergency[c]: the first is the one the call row dials; empty for `other`.
    public static func emergency(for c: HelpCountry) -> [String] { CRISIS.emergency[c] }

    // native: no-country
    /// The help page's lines: those of helpCountry; with no country at all, the US lines and then the international
    /// directory (Q45 a, map-requirements E16; the web shows the directory alone).
    public static func helpLines(storefront: String?, zone: String, languages: [String]) -> [HelpLine] {
        guard knowsCountry(storefront: storefront, zone: zone, languages: languages) else { return lines(for: .US) + lines(for: .other) }
        return lines(for: helpCountry(storefront: storefront, zone: zone, languages: languages))
    }

    // native: no-country
    /// The help page's emergency numbers: those of helpCountry; with no country at all, the US number (Q45 a).
    public static func helpEmergency(storefront: String?, zone: String, languages: [String]) -> [String] {
        guard knowsCountry(storefront: storefront, zone: zone, languages: languages) else { return emergency(for: .US) }
        return emergency(for: helpCountry(storefront: storefront, zone: zone, languages: languages))
    }
}
