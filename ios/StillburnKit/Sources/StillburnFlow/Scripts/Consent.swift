// consent.js (B): before her words go to the model, one quiet page, once (App Review 5.1.2(i); Washington's My Health
// My Data Act; UK GDPR article 9). It names the provider, says what the model writes and that it is not a person, and
// asks two separate things: her words sent to that provider, and what she writes, which may touch on her health, used
// for this alone. Both, or her words stay on this phone and the lines are written ones. The server keeps her answer;
// it is asked again only when the notice or the provider changes.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // js: consent.js#aiAllowed 15600a40
    /// consent.js aiAllowed is Flow.aiAllowed (native: notice-version). This is the same test with the answer she has
    /// just given in place of the account's, for beforeTelling: answerNotice puts it on `me` too, as api.js does, but
    /// with no account cached there is nothing to put it on, and her answer still counts.
    func aiAllowed(given c: ConsentDTO) -> Bool {
        guard let me, me.ai.on, c.granted, me.ai.version == AI_NOTICE.version else { return false }
        #if DEBUG
        return true
        #else
        return !(me.ai.provider ?? "").isEmpty
        #endif
    }

    // js: consent.js#noticeDue f1398544
    // consent.js noticeDue is Flow.noticeDue (native: notice-version).

    // js: consent.js#beforeTelling 59b92269
    /// Before she first tells a matter: the notice if it is due. Resolves with whether her words may go.
    public func beforeTelling() async throws -> Bool {
        if noticeDue {
            let el = try await screen(.scroll, .notice)
            if let given = try await askNotice(el.main, account: me, quick: false).consent { return aiAllowed(given: given) }
        }
        return aiAllowed
    }

    // js: consent.js#legalLinks b3eb9fed
    /// The privacy notice, the health-data notice and the terms, each opened in Safari (E11).
    public func legalLinks() -> [LinkSpec] {
        [LinkSpec(label: AI_NOTICE.privacy, target: .privacy), LinkSpec(label: AI_NOTICE.healthData, target: .healthData),
         LinkSpec(label: AI_NOTICE.terms, target: .terms)]
    }

    // js: consent.js#notice d8798103
    // js: consent.js#tick 8d0b7954
    /// The notice, written into r (a screen, or the Privacy & help sheet). Her answer is sent to the server and kept
    /// there. Resolves true if she agreed to both, false if she keeps her words here. If the answer can't be kept, her
    /// words stay here this time, and she is asked again next time. The two agreements (consent.js `tick`) are drawn by
    /// the view in the rest of the notice: Agree gives both, "Keep my words here" neither.
    @discardableResult public func notice(_ r: Region, me account: MeResponse? = nil, quick: Bool = false) async throws -> Bool {
        try await askNotice(r, account: account ?? me, quick: quick).yes
    }

    /// notice(), with the consent the server kept, nil if it could not be kept.
    func askNotice(_ r: Region, account: MeResponse?, quick: Bool) async throws -> (yes: Bool, consent: ConsentDTO?) {
        let p = account?.ai.provider.flatMap { $0.isEmpty ? nil : $0 } ?? AI_NOTICE.unset
        add(r, .meta(AI_NOTICE.meta, red: false))
        let title: Line? = quick ? nil : say(r, AI_NOTICE.title, style: .small)
        if quick { add(r, .voice(.small, sentences: Sentences.split(AI_NOTICE.title))) }
        let ticks = [AI_NOTICE.ai(p), AI_NOTICE.health]
        let body = stage.add(r, .notice(NoticeSpec(provider: p, version: AI_NOTICE.version,
                                                   paragraphs: [AI_NOTICE.what(p), AI_NOTICE.who + " " + AI_NOTICE.minors,
                                                                AI_NOTICE.kept(p)],
                                                   ticks: ticks)), fades: true)
        let rest = stage.add(r, .noticeRest(ticks: ticks, links: legalLinks().map(\.label), buttons: [AI_NOTICE.agree, AI_NOTICE.keep],
                                            foot: AI_NOTICE.keepNote + " " + AI_NOTICE.change), fades: true)
        if let title { try await title.done }
        set(body, .on)
        if !quick { try await wait(500) }
        set(rest, .on)

        let reply = try await ask(.notice(item: body.id))
        guard case .notice(let ai, let health) = reply else { throw StageError.unexpected(reply) }
        let yes = ai && health
        let version = account.map { $0.ai.version.isEmpty ? AI_NOTICE.version : $0.ai.version } ?? AI_NOTICE.version
        guard let kept = try await answerNotice(version: version, yes: yes) else { return (false, nil) }
        return (yes, kept.consent)
    }

    /// api.js consent(): her answer to the server, and the cached account with it (`if (me) me.consent = r.consent`,
    /// MeResponse.with(consent:)), so the answer shows without another GET /api/me. The request outlives a caller that
    /// is ended meanwhile (the sheet closed), as a web request does. The server's answer, nil if it could not be kept.
    /// Also keeping.js's stop view: her words stay here from now on.
    func answerNotice(version: String, yes: Bool) async throws -> ConsentResponse? {
        let api = s.api
        let kept: ConsentResponse? = try await commit("consent") {
            try? await api.answerNotice(ConsentRequest(version: version, ai: yes, health: yes))
        }
        if let kept { me = me?.with(consent: kept.consent) }
        return kept
    }
}
