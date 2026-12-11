// The Privacy & help sheet (keeping.js; C) and the notice's answer: what the sheet says of the model when the server's
// notice is not the one in the app (deviation notice-version), the version an answer to the notice carries, and the
// order of the forget view's lines. Walk F20 runs on a server whose notice is newer than the app's.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// Walk F20 with the sheet visited first, at the doors: `answers` are given there, before the walk's own. `prompts`:
/// how many prompts they answer.
private func f20(sheet answers: [WalkAnswer], prompts: Int) throws -> Walk {
    var walk = try Walk.load("F20")
    walk.launches[0].answers.insert(contentsOf: [.sheet(.keeping)] + answers, at: 0)
    let until = walk.launches[0].until
    let n = try #require(Int(until.dropFirst("prompt:".count)))
    walk.launches[0].until = "prompt:\(n + prompts)"
    return walk
}

/// The review of 2026-12-10, item 4 (C06): the server's notice is newer than the app's, so the model counts as off.
/// The sheet says so, with no way to the notice: the app's notice is not the server's, and an answer to it would be
/// kept under a text she never saw.
@MainActor @Test func aNewerNoticeOnTheServerShowsTheModelOffInTheSheet() async throws {
    let runner = WalkWorld.runner(for: try f20(sheet: [.choose("close")], prompts: 1))
    let result = await runner.run()
    #expect(result.outcome == .finished)
    let lines = result.transcript.render().split(separator: "\n").map(String.init)
    #expect(lines.contains { $0.contains(KEEPING.aiNone) })
    #expect(!lines.contains { $0.contains(KEEPING.aiOff) || $0.contains(KEEPING.read) })
    #expect(!result.requests.contains { $0.path == "/api/consent" })
}

/// Item 4: an answer to the notice carries the version of the text she was shown, the app's. A server whose notice is
/// newer refuses it (409 version), nothing is recorded, and her words stay on the phone.
@MainActor @Test func anAnswerToTheNoticeCarriesTheAppsVersion() async throws {
    let h = Harness()
    h.replies = { p in
        guard case .notice = p.ask else { return nil }
        return (.notice(ai: true, health: true), p.at + 600)
    }
    let day = WalkDayClock(start: Date(timeIntervalSince1970: 1_796_938_200), zone: TimeZone(identifier: "UTC")!, clock: h.clock)
    let tokens = MemoryTokenStore(), log = RequestLog()
    let server = FakeServer(FakeServerConfig(ai: true, model: "fake", noticeVersion: "2099-01-01", provider: "Example Model Co"),
                            day: day, clock: h.clock, tokens: tokens, log: log, oracle: .standIn)
    _ = try await server.join(invite: FakeServer.inviteCode)
    let services = Services(api: server, tokens: tokens, phone: MemoryPhoneStore(),
                            outbox: Outbox(store: MemoryOutboxStore(), api: server, day: day), day: day, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                            languages: ["en-US"], session: .invite)
    let flow = Flow(stage: h.stage, services: services, flags: FlowFlags())
    flow.me = try await server.me()
    let agreed = try #require(await h.run { try await flow.notice(try await flow.screen(.scroll, .notice).main) })
    #expect(try agreed.get() == false)
    let sent = try #require(log.entries.first { $0.path == "/api/consent" })
    #expect(sent.status == 409 && sent.body?.contains("\"version\":\"\(AI_NOTICE.version)\"") == true)
    #expect(try await server.me()?.consent == nil)
    #expect(!flow.aiAllowed)
}

/// D's note on the merge: keeping.js:127 appends the two buttons and then the status line, where a failed erase is
/// said; the native draws them in that order.
@MainActor @Test func theForgetViewsStatusComesAfterItsButtons() async throws {
    let runner = WalkWorld.runner(for: try f20(sheet: [.choose("forget"), .choose("no"), .choose("close")], prompts: 3))
    let result = await runner.run()
    #expect(result.outcome == .finished)
    let lines = result.transcript.render().split(separator: "\n").map(String.init)
    let keep = try #require(lines.firstIndex { $0.contains("+ button") && $0.contains("\"\(KEEPING.forgetNo)\"") })
    let erase = try #require(lines.firstIndex { $0.contains("+ button") && $0.contains("\"\(KEEPING.forgetYes)\"") })
    let status = try #require(lines.firstIndex { $0.contains("+ p.forget-status") })
    #expect(keep < erase && erase < status)
}
