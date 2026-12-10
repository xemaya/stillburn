// The session at launch (architecture.md 5.2): nothing under today's invite policy; under `.open` (server changes S2
// and S3) an account is made silently, and made again when the stored token is no longer known.

import Foundation
import Testing
import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

@MainActor private func open(_ token: String? = nil, faults: [WalkFault] = []) -> (FakeServer, MemoryTokenStore, RequestLog) {
    let tokens = MemoryTokenStore(token)
    let log = RequestLog()
    let server = FakeServer(FakeServerConfig(ai: false, session: "open"), day: TestDayClock(day: "2026-12-10"), tokens: tokens,
                            faults: faults, log: log, oracle: .standIn)
    return (server, tokens, log)
}

@Test func underTheInvitePolicyNothingIsSent() async throws {
    let (server, tokens, log) = open()
    let boot = SessionBootstrap(api: server, tokens: tokens, policy: .invite)
    #expect(try await boot.ensure(invite: nil) == nil)
    #expect(log.entries.isEmpty)
}

@Test func openWithoutATokenMakesTheAccount() async throws {
    let (server, tokens, log) = open()
    let boot = SessionBootstrap(api: server, tokens: tokens, policy: .open)
    let me = try #require(try await boot.ensure(invite: nil))
    #expect(!me.user.id.isEmpty && tokens.load() != nil)
    #expect(log.entries.map(\.path) == ["/api/session", "/api/me"])
    #expect(log.entries[0].body == "{}", "no invitation under .open")
}

@Test func openWithAKnownTokenOnlyReadsMe() async throws {
    let (server, tokens, log) = open()
    _ = try await server.join(invite: nil)
    let boot = SessionBootstrap(api: server, tokens: tokens, policy: .open)
    #expect(try await boot.ensure(invite: nil) != nil)
    #expect(log.entries.map(\.path) == ["/api/session", "/api/me"])
    #expect(server.accounts == 1)
}

@Test func openWithAForgottenTokenMakesANewAccount() async throws {
    let (server, tokens, _) = open("left-from-a-deleted-account")
    let boot = SessionBootstrap(api: server, tokens: tokens, policy: .open)
    let me = try #require(try await boot.ensure(invite: nil))
    #expect(server.accounts == 1 && server.currentAccount == me.user.id)
    #expect(tokens.load() != "left-from-a-deleted-account")
}

@Test func openWhileOfflineThrowsAndTheAppTriesLater() async throws {
    let (server, tokens, _) = open(faults: [WalkFault(call: "session", offline: true)])
    let boot = SessionBootstrap(api: server, tokens: tokens, policy: .open)
    await #expect(throws: APIFailure.offline(.notConnectedToInternet)) { _ = try await boot.ensure(invite: nil) }
    #expect(try await boot.ensure(invite: nil) != nil)
}
