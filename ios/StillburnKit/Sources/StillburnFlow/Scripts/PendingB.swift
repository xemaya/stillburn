// Stand-ins for B's front helpers that the back scripts call: paywall.js packs and lampFor, help.js crisis and
// helpLines, consent.js legalLinks and notice. Each is marked PENDING-B and has a name of its own, so neither order
// of merging redeclares anything. When B's Paywall, Help and Consent land, the calls switch to B's functions and this
// file goes. They follow the web closely enough to run the back walks, no further.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // PENDING-B: paywall.js packs()
    /// The two packs, as the app sells them. B's brings the App Store's prices (storekit-shop); here they have none.
    func pendingPacks() -> Content {
        .packs(zip(ProductID.allCases, VOW.packs).map { id, words in
            PackOffer(product: id, title: words.first ?? "", line: words.dropFirst().first ?? "", displayPrice: nil)
        })
    }

    // PENDING-B: paywall.js lampFor(), reached natively after lightLamp's 402 (paywall-402)
    /// The next lamp, once the server says none is left. True once one is counted. B's paywall sells the packs here
    /// (storekit-shop, walks P01-P07); this stand-in offers only "Not now", and resolves false.
    func pendingLampFor() async throws -> Bool {
        let el = try await screen()
        add(el.main, .meta(PAYWALL.meta, red: false))
        try await say(el.main, PAYWALL.line, style: .small).done
        let shown = stage.add(el.main, pendingPacks(), fades: true)
        let row = stage.add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: VOW.later, quiet: true)])), fades: true)
        try await wait(60)
        for x in [shown, row] { set(x, .on) }
        let choice = try await choose([(row.button(0), "later")])
        event(.paywall(choice: choice))
        return false
    }

    // PENDING-B: help.js crisis()
    /// When the words are heavier than a lamp can hold.
    func pendingCrisis() async throws {
        let el = try await screen(.help)
        pendingHelpLines(el.main, body: CRISIS.body)
        let back = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: CRISIS.back, quiet: true)])))
        try await clicked(back.button(0))
    }

    // PENDING-B: help.js helpLines(el, { body })
    /// The lines where she is. B's reads the storefront first (Where.helpCountry); this one the zone and languages.
    /// The body is the view's (Content.helpLines carries none yet).
    @discardableResult func pendingHelpLines(_ r: Region, body: String) -> Item {
        let country = Where.countryOf(zone: s.day.zone.identifier, languages: s.languages)
        return add(r, .helpLines(country: country, lines: Where.lines(for: country), emergency: Where.emergency(for: country)))
    }

    // PENDING-B: consent.js legalLinks()
    func pendingLegalLinks() -> Content {
        .links([LinkSpec(label: AI_NOTICE.privacy, target: .privacy), LinkSpec(label: AI_NOTICE.healthData, target: .healthData),
                LinkSpec(label: AI_NOTICE.terms, target: .terms)])
    }

    // PENDING-B: consent.js notice(el, { quick: true })
    /// The notice, inside the Privacy & help sheet. Her answer goes to the server; true if she agreed to both. If it
    /// can't be kept, her words stay here this time (false).
    func pendingNotice(_ el: Screen) async throws -> Bool {
        let p = me?.ai.provider ?? AI_NOTICE.unset
        let version = me?.ai.version ?? AI_NOTICE.version
        add(el.main, .meta(AI_NOTICE.meta, red: false))
        add(el.main, .voice(.small, sentences: Sentences.split(AI_NOTICE.title)))
        let ticks = [AI_NOTICE.ai(p), AI_NOTICE.health]
        let body = stage.add(el.main, .notice(NoticeSpec(provider: p, version: version,
                                                         paragraphs: [AI_NOTICE.what(p), AI_NOTICE.who + " " + AI_NOTICE.minors,
                                                                      AI_NOTICE.kept(p)], ticks: ticks)), fades: true)
        let rest = stage.add(el.main, .noticeRest(ticks: ticks, links: [AI_NOTICE.privacy, AI_NOTICE.healthData, AI_NOTICE.terms],
                                                  buttons: [AI_NOTICE.agree, AI_NOTICE.keep],
                                                  foot: AI_NOTICE.keepNote + " " + AI_NOTICE.change), fades: true)
        set(body, .on)
        set(rest, .on)
        let reply = try await ask(.notice(item: body.id))
        guard case .notice(let ai, let health) = reply else { throw StageError.unexpected(reply) }
        let yes = ai && health
        guard try await answerNotice(version: version, yes: yes) else { return false }
        return yes
    }

    // Deviation me-after-consent, pending: LEAD REQUEST C-18 lists it in DEVIATIONS.json, or makes it unneeded.
    /// api.js consent(): her answer to the server, and the cached account with it. MeResponse cannot take the new
    /// consent in place (LEAD REQUEST C-18 asks for `with(consent:)`), so the account is asked again; if that fails it
    /// is dropped, so that nothing she wrote goes to the server on a stale yes. False if the answer was not kept.
    func answerNotice(version: String, yes: Bool) async throws -> Bool {
        let api = s.api
        let kept: Bool = try await commit("consent") {
            do {
                _ = try await api.answerNotice(ConsentRequest(version: version, ai: yes, health: yes))
                return true
            } catch {
                return false
            }
        }
        guard kept else { return false }
        me = try await commit("me") { try? await api.me() }
        return true
    }
}
