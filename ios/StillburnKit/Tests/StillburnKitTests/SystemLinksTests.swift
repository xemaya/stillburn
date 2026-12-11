// Where SystemLinks sends each link (C; architecture.md 3.10, E11): the web's pages under the configured base, the
// help directory, Apple's refund page, tel: and sms: with the digits only, and a help line's href as copy.js writes
// it, but only https, tel and sms. The base is the loopback: no other host is written in this repository.

import Foundation
import Testing
import StillburnFlow
@testable import StillburnKit

@Test func eachLinkGoesWhereTheWebSendsIt() throws {
    let links = SystemLinks(base: try #require(URL(string: "https://localhost")))
    func at(_ t: LinkTarget) -> String? { links.url(for: t)?.absoluteString }
    #expect(at(.privacy) == "https://localhost/privacy.html")
    #expect(at(.terms) == "https://localhost/terms.html")
    #expect(at(.healthData) == "https://localhost/health-data.html")
    #expect(at(.crisisPage) == "https://localhost/crisis.html")
    #expect(at(.helpDirectory) == "https://findahelpline.com/")
    #expect(at(.refund) == "https://reportaproblem.apple.com/")
    // The emergency row and a bare number: digits only.
    #expect(at(.call("911")) == "tel:911")
    #expect(at(.call("13 11 14")) == "tel:131114")
    #expect(at(.text("0477 13 11 14")) == "sms:0477131114")
    #expect(at(.call("+1 (800) 273-8255")) == "tel:+18002738255")
    #expect(at(.call("")) == nil)
    // Every crisis line of copy.js, as written.
    for href in ["tel:988", "sms:741741?&body=HOME", "tel:116123", "sms:85258?&body=SHOUT", "sms:0477131114",
                 "sms:50808?&body=TALK", "tel:1737", "https://findahelpline.com/"] {
        #expect(at(.href(href)) == href)
    }
    // CRISIS.everywhere's page, as the web links it; nothing else is opened.
    #expect(at(.href("/crisis.html")) == "https://localhost/crisis.html")
    #expect(at(.href("http://localhost/")) == nil)
    #expect(at(.href("javascript:alert(1)")) == nil)
    #expect(at(.href("file:/etc/hosts")) == nil)
    #expect(at(.href("not a link")) == nil)
}

@Test func aBaseWithAPathKeepsIt() throws {
    let links = SystemLinks(base: try #require(URL(string: "https://localhost/app/")))
    #expect(links.url(for: .privacy)?.absoluteString == "https://localhost/app/privacy.html")
    #expect(links.url(for: .href("/crisis.html"))?.absoluteString == "https://localhost/app/crisis.html")
}
