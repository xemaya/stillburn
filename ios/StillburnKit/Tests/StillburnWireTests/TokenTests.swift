// The session token: read from the 201's cookie, kept in a protected file, proposed by the app once S3 exists.

import Foundation
import Testing
@testable import StillburnWire
import StillburnRules

@Test func theFileStoreKeepsOneTokenInAProtectedFile() throws {
    let dir = scratchFolder().appendingPathComponent("nested", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
    let store = FileTokenStore(directory: dir)
    #expect(store.load() == nil)
    try store.save("first")
    try store.save("second")
    #expect(store.load() == "second")
    #expect(FileTokenStore(directory: dir).load() == "second")
    let file = dir.appendingPathComponent("session")
    #expect(ProtectedFile.isExcludedFromBackup(file))
    try Data("  spaced\n".utf8).write(to: file)
    #expect(store.load() == "spaced")
    try Data("\n".utf8).write(to: file)
    #expect(store.load() == nil)
    store.clear()
    #expect(!FileManager.default.fileExists(atPath: file.path))
    #expect(store.load() == nil)
}

@Test func theCookieGivesTheToken() {
    #expect(SessionToken.parse(setCookie: "sb_session=abc_DEF-123; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000") == "abc_DEF-123")
    #expect(SessionToken.parse(setCookie: "sb_session=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0") == nil)
    #expect(SessionToken.parse(setCookie: "other=1; Path=/, sb_session=t2; Path=/") == "t2")
    #expect(SessionToken.parse(setCookie: "sb_session=" + String(repeating: "a", count: 201)) == nil)
    let url = URL(string: "http://127.0.0.1:9/api/session")!
    let r = HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: ["Set-Cookie": "sb_session=tok; Path=/; HttpOnly"])!
    #expect(SessionToken.from(r) == "tok")
}

@Test func aProposedTokenIsThirtyTwoRandomBytesInBase64url() {
    let a = ProposedToken.make(), b = ProposedToken.make()
    #expect(a.count == 43 && b.count == 43 && a != b)
    let alphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
    #expect(a.allSatisfy { alphabet.contains($0) })
}

@Test func underS3TheAppProposesItsTokenAsBearer() async throws {
    let (url, port) = StubProtocol.base { r in
        let bearer = r.header("Authorization")?.replacingOccurrences(of: "Bearer ", with: "") ?? ""
        return (201, ["Set-Cookie": "sb_session=\(bearer); Path=/; HttpOnly"], Data(#"{"user":{"id":"u1","since":1}}"#.utf8))
    }
    let tokens = MemoryTokenStore()
    let api = HTTPStillburnAPI(base: url, tokens: tokens, client: ClientInfo(build: "ios/1", proposesToken: true), log: nil,
                               protocols: [StubProtocol.self])
    _ = try await api.join(invite: nil)
    let sent = try #require(StubProtocol.requests(port).first)
    let proposed = try #require(sent.header("Authorization"))
    #expect(proposed.hasPrefix("Bearer ") && proposed.count == 7 + 43)
    #expect(sent.body == Data("{}".utf8))
    #expect(tokens.load() == String(proposed.dropFirst(7)))
}
