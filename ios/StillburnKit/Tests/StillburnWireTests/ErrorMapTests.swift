// Every status maps to its ServerError (architecture.md 9.4: "Every status maps to its ServerError"): the 18 error
// fixtures as captured, and the statuses the fixtures do not hold.

import Foundation
import Testing
import StillburnRules
import StillburnWire

private let captured: [(String, ServerError)] = [
    ("error-400-bad-json", .badJSON),
    ("error-400-input", .input),
    ("error-400-purchase", .purchase(reason: "product")),
    ("error-401-auth", .auth),
    ("error-402-lamp", .needsLamp),
    ("error-403-account", .account),
    ("error-403-invite", .invite),
    ("error-404-lamp", .lampNotFound),
    ("error-404-not-found", .notFound),
    ("error-409-lit", .lit),
    ("error-409-not-yet", .notYet),
    ("error-409-owned", .owned),
    ("error-409-version", .staleNotice),
    ("error-413-too-large", .tooLarge),
    ("error-415-json-only", .jsonOnly),
    ("error-429-busy", .busy),
    ("error-429-limit", .limit),
    ("error-503-purchases-off", .purchasesOff),
]

@Test func everyErrorFixtureHasItsCase() throws {
    let errors = try Fixtures.index.filter { $0.status >= 400 }
    #expect(errors.count == captured.count)
    for (name, expected) in captured {
        let status = try Fixtures.status(name)
        let failure = WireCodec.failure(status: status, data: try Fixtures.data(name))
        #expect(failure == .server(expected), "\(name)")
    }
}

@Test func statusesWithoutAFixtureMapToo() {
    func map(_ status: Int, _ body: String) -> APIFailure { WireCodec.failure(status: status, data: Data(body.utf8)) }
    #expect(map(500, #"{"error":"server"}"#) == .server(.server))
    #expect(map(403, #"{"error":"origin"}"#) == .server(.origin))
    #expect(map(400, #"{"error":"aborted"}"#) == .server(.badJSON))
    #expect(map(400, #"{"error":"purchase"}"#) == .server(.purchase(reason: "")))
    #expect(map(400, #"{"error":"purchase","reason":"chain"}"#) == .server(.purchase(reason: "chain")))
    // A status alone decides where the code does not matter, even when the body is not the server's JSON.
    #expect(map(401, "<html>") == .server(.auth))
    #expect(map(402, "") == .server(.needsLamp))
    #expect(map(404, "") == .server(.notFound))
    #expect(map(413, "") == .server(.tooLarge))
    #expect(map(415, "") == .server(.jsonOnly))
    #expect(map(429, "") == .server(.busy))
    #expect(map(503, "") == .server(.purchasesOff))
    // Anything else is unexpected, with the code when there is one.
    #expect(map(408, "") == .server(.unexpected(status: 408, code: nil)))
    #expect(map(502, #"{"error":"bad gateway"}"#) == .server(.unexpected(status: 502, code: "bad gateway")))
    #expect(map(403, #"{"error":"teapot"}"#) == .server(.unexpected(status: 403, code: "teapot")))
    #expect(map(409, "") == .server(.unexpected(status: 409, code: nil)))
}

@Test func aTwoHundredNeverFails() throws {
    #expect(try WireCodec.decode(OKResponse.self, status: 200, data: Data(#"{"ok":true}"#.utf8)).ok)
    #expect(try WireCodec.decode(LampLitResponse.self, status: 201, data: Fixtures.data("lamp-201")).night == 1)
}
