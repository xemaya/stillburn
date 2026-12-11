// MeResponse.with(consent:) (lead, C-18): api.js keeps the account's consent from POST /api/consent's answer
// (`if (me) me.consent = r.consent`), so the app need not ask GET /api/me again.

import Foundation
import Testing
import StillburnWire

@Test func aConsentAnswerReplacesOnlyTheConsent() throws {
    let me = try JSONDecoder().decode(MeResponse.self, from: Fixtures.data("me-fresh"))
    let answer = try JSONDecoder().decode(ConsentResponse.self, from: Fixtures.data("consent-200"))
    #expect(me.consent == nil)
    let after = me.with(consent: answer.consent)
    #expect(after.consent == answer.consent && after.consent?.granted == true)
    #expect(after.user.id == me.user.id && after.lamps.count == me.lamps.count && after.model == me.model)
    #expect(after.ai == me.ai && after.appAccountToken == me.appAccountToken)
    #expect(after.with(consent: nil).consent == nil)
}
