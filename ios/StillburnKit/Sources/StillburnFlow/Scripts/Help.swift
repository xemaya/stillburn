// help.js (B): someone to talk to tonight. The lines, and the page for when the words are heavier than a lamp can
// hold. Reached from a crisis word anywhere in the flow, and at any time from Privacy & help (keeping.js, C), whose
// help view stages helpBox(body:) as one item.

import Foundation
import StillburnRules

extension Flow {
    // js: help.js#line 7f27b50b
    // js: help.js#helpLines 55301737
    // native: help-storefront
    // native: no-country
    /// The help lines for where she is: a title, a word, the lines, what to do in danger, and the public page with
    /// every country's lines, in case the phone has her in the wrong place (each line is help.js `line`, a HelpLine).
    /// Where she is: the storefront first, then the zone and her languages; with no country at all, the lines E16 asks
    /// for. The web fills them into an element; here they are a HelpBox, whose parts the crisis page stages one item
    /// each, and which the Privacy & help sheet stages as one item, `.helpLines(await helpBox(body: KEEPING.helpBody))`
    /// (keeping.js helpView, the box keeping.js makes).
    public func helpBox(body: String = CRISIS.body) async -> HelpBox {
        let storefront = await s.storefront.country()
        let zone = s.day.zone.identifier
        let languages = s.languages
        return HelpBox.lines(Where.helpLines(storefront: storefront, zone: zone, languages: languages),
                             emergency: Where.helpEmergency(storefront: storefront, zone: zone, languages: languages), body: body)
    }

    // js: help.js#crisis 9e209d73
    /// When the words are heavier than a lamp can hold.
    public func crisis() async throws {
        let el = try await screen(.help)
        // helpLines(el) appends straight to the page: each part is an item of its own.
        for part in await helpBox().parts { add(el.main, part) }
        let back = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: CRISIS.back, quiet: true)])))
        try await clicked(back.button(0))
    }
}
