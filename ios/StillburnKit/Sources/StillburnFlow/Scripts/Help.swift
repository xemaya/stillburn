// help.js (B): someone to talk to tonight. The lines, and the page for when the words are heavier than a lamp can
// hold. Reached from a crisis word anywhere in the flow, and at any time from Privacy & help (keeping.js, C).

import Foundation
import StillburnRules

extension Flow {
    // js: help.js#line 7f27b50b
    // js: help.js#helpLines 55301737
    // native: help-storefront
    // native: no-country
    /// The help lines, in r: a title, a word, the lines where she is, what to do in danger, and the public page with
    /// every country's lines, in case the phone has her in the wrong place. One item: the view draws the title, the
    /// body (KEEPING.helpBody in the Privacy & help sheet, CRISIS.body elsewhere), each line as a link (help.js `line`),
    /// the danger row and the page. Where she is: the storefront first, then the zone and her languages; with no country
    /// at all, the lines E16 asks for.
    @discardableResult public func helpLines(_ r: Region) async -> Item {
        let storefront = await s.storefront.country()
        let zone = s.day.zone.identifier
        let languages = s.languages
        return add(r, .helpLines(country: Where.helpCountry(storefront: storefront, zone: zone, languages: languages),
                                 lines: Where.helpLines(storefront: storefront, zone: zone, languages: languages),
                                 emergency: Where.helpEmergency(storefront: storefront, zone: zone, languages: languages)))
    }

    // js: help.js#crisis 9e209d73
    /// When the words are heavier than a lamp can hold.
    public func crisis() async throws {
        let el = try await screen(.help)
        await helpLines(el.main)
        let back = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: CRISIS.back, quiet: true)])))
        try await clicked(back.button(0))
    }
}
