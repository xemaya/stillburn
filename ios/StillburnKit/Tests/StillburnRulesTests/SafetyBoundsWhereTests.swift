// The crisis check (safety.json), what the stars are not asked (bounds.json), and where the help lines come from
// (where.json, plus the storefront and the phone that says nothing of where it is).

import Foundation
import Testing
@testable import StillburnRules

@Test func flagsCrisis() throws {
    let f = try fixture("safety")
    #expect(f["droppedHan"].int == 2)
    #expect(f["rows"].array.count + 2 == 2_461, "the server's lists, the eval texts and the variants, the two with Han counted")
    var misses = Misses("flagsCrisis")
    for r in f["rows"].array { misses.check(Safety.flagsCrisis(r[0].string!) == r[1].bool!, "\(r)") }
    misses.expectNone(atLeast: 2_459)
}

@Test func normalisedText() throws {
    let f = try fixture("safety")
    var misses = Misses("normalised")
    for r in f["normalised"].array { misses.same(Safety.normalised(r[0].string!), r[1], "\(r[0])") }
    misses.expectNone(atLeast: 15)
    // Private use is never a letter: Apple's ICU calls U+F8A1 one, JavaScriptCore does not (StillburnParity).
    #expect(Safety.normalised("x\u{1FA1}\u{F8A1}?\u{E444}H").unicodeScalars.elementsEqual("x\u{1FA1} h".unicodeScalars))
}

@Test func declineOf() throws {
    let f = try fixture("bounds")
    #expect(f["droppedHan"].int == 2)
    #expect(f["rows"].array.count + 2 == 1_028, "the server's lists, the eval texts and the variants, the two with Han counted")
    #expect(Bounds.RULES.map(\.0.rawValue) == f["declines"].array.compactMap(\.string))
    var misses = Misses("declineOf")
    for r in f["rows"].array { misses.same(Bounds.declineOf(r[0].string!)?.rawValue, r[1], "\(r[0])") }
    misses.expectNone(atLeast: 1_026)
}

@Test func countryOfEveryZone() throws {
    let f = try fixture("where")
    let langs = f["langs"].array.map { $0.array.map { $0.string! } }
    #expect(langs.count == 13)
    #expect(f["byZone"].object.count + f["silent"].object.count == 503, "every zone Apple knows")
    var misses = Misses("countryOf")
    for (zone, want) in f["byZone"].object {
        for l in langs { misses.same(Where.countryOf(zone: zone, languages: l).rawValue, want, "\(zone) \(l)") }
    }
    for (zone, wants) in f["silent"].object {
        for (i, l) in langs.enumerated() { misses.same(Where.countryOf(zone: zone, languages: l).rawValue, wants[i], "\(zone) \(l)") }
    }
    misses.expectNone(atLeast: 503 * 13)
}

@Test func helpLinesAsTheWebWritesThem() throws {
    let f = try fixture("where")
    var misses = Misses("CRISIS.lines and CRISIS.emergency")
    for (c, rows) in f["lines"].object {
        let country = try #require(HelpCountry(rawValue: c))
        let got: JSON = .array(Where.lines(for: country).map { .array([.string($0.what), .string($0.service), .string($0.href)]) })
        misses.same(got, rows, "lines \(c)")
    }
    for (c, numbers) in f["emergency"].object {
        let country = try #require(HelpCountry(rawValue: c))
        misses.same(.array(Where.emergency(for: country).map(JSON.string)), numbers, "emergency \(c)")
    }
    misses.expectNone(atLeast: 12)
    #expect(Where.emergency(for: .other).isEmpty)
}

/// Q43 (a), deviation help-storefront: the storefront first, when it is a country with its own lines.
@Test func storefrontFirst() {
    #expect(Where.helpCountry(storefront: "GBR", zone: "America/New_York", languages: ["en-US"]) == .GB)
    #expect(Where.helpCountry(storefront: "NZL", zone: "UTC", languages: []) == .NZ)
    #expect(Where.helpCountry(storefront: "FRA", zone: "America/New_York", languages: []) == .US)
    #expect(Where.helpCountry(storefront: nil, zone: "Australia/Perth", languages: []) == .AU)
    #expect(Where.helpCountry(storefront: nil, zone: "Etc/UTC", languages: ["en-IE"]) == .IE)
}

/// Q45 (a), deviation no-country, walk F07b: a phone that says nothing of where it is (no storefront, zone UTC, no
/// languages) gets the US lines and the international directory, and the US emergency number.
@Test func noCountry() {
    #expect(!Where.knowsCountry(storefront: nil, zone: "UTC", languages: []))
    #expect(!Where.knowsCountry(storefront: nil, zone: "Etc/GMT+3", languages: ["en"]))
    #expect(Where.helpLines(storefront: nil, zone: "UTC", languages: []) == Where.lines(for: .US) + Where.lines(for: .other))
    #expect(Where.helpEmergency(storefront: nil, zone: "UTC", languages: []) == ["911"])
    // Anything that says where gives that country's lines alone; a country without its own lines, the directory alone.
    #expect(Where.helpLines(storefront: nil, zone: "UTC", languages: ["en-GB"]) == Where.lines(for: .GB))
    #expect(Where.helpLines(storefront: "GBR", zone: "UTC", languages: []) == Where.lines(for: .GB))
    #expect(Where.helpLines(storefront: nil, zone: "Europe/Paris", languages: []) == Where.lines(for: .other))
    #expect(Where.helpEmergency(storefront: nil, zone: "Europe/Paris", languages: []).isEmpty)
    #expect(Where.helpEmergency(storefront: nil, zone: "Europe/Dublin", languages: []) == ["112", "999"])
    // A region is a two-letter or three-digit subtag after the language, past a four-letter script; nothing after an
    // extension or private-use singleton counts. A script alone says nothing about where the phone is.
    for tags in [["zh-Hans"], ["sr-Latn"], ["zh_Hant"], ["en-u-ca-chinese"], ["de-1996"], ["en-x-us"], ["en-"]] {
        #expect(!Where.knowsCountry(storefront: nil, zone: "UTC", languages: tags), "\(tags)")
    }
    #expect(Where.helpLines(storefront: nil, zone: "UTC", languages: ["zh-Hans"]) == Where.lines(for: .US) + Where.lines(for: .other))
    #expect(Where.helpEmergency(storefront: nil, zone: "UTC", languages: ["zh-Hans"]) == ["911"])
    for tags in [["zh-Hant-TW"], ["zh-Hans-CN"], ["es-419"], ["en-us"], ["ca-ES-valencia"], ["zh-Hans", "fr-CA"]] {
        #expect(Where.knowsCountry(storefront: nil, zone: "UTC", languages: tags), "\(tags)")
    }
    // zh-Hant-TW names its country, which has no lines of its own: the directory alone, as where.js reads it.
    #expect(Where.helpLines(storefront: nil, zone: "UTC", languages: ["zh-Hant-TW"]) == Where.lines(for: .other))
    #expect(Where.helpEmergency(storefront: nil, zone: "UTC", languages: ["zh-Hant-TW"]).isEmpty)
    #expect(Where.helpLines(storefront: nil, zone: "UTC", languages: ["zh-Hans", "fr-CA"]) == Where.lines(for: .CA))
}
