// S0's part of the wire (architecture.md 3.6): MemoryTokenStore, the minimal RequestLog the walk runner reads, and
// the event request shape. C's tests (DecodeTests, ErrorMapTests, HeaderTests, TokenTests, ...) sit beside this file.

import Foundation
import Testing
import StillburnRules
import StillburnWire

@Test func memoryTokensKeepTheLastOne() throws {
    let store = MemoryTokenStore()
    #expect(store.load() == nil)
    try store.save("a")
    try store.save("b")
    #expect(store.load() == "b")
    store.clear()
    #expect(store.load() == nil)
    #expect(MemoryTokenStore("x").load() == "x")
}

/// Collects what an observer is told, from any thread.
nonisolated private final class Seen: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []
    func add(_ s: String) { lock.withLock { kept.append(s) } }
    var paths: [String] { lock.withLock { kept } }
}

@Test func requestLogKeepsAndTells() {
    let log = RequestLog()
    let seen = Seen()
    log.observe { e in seen.add(e.path) }
    log.append(.init(method: "POST", path: "/api/event", headerNames: ["content-type"], body: "{}", status: 204))
    log.append(.init(method: "GET", path: "/api/me", body: nil, status: 200))
    #expect(log.entries.map(\.path) == ["/api/event", "/api/me"])
    #expect(log.entries[0].headerNames == ["content-type"] && log.entries[1].headerNames.isEmpty)
    #expect(seen.paths == ["/api/event", "/api/me"])
    log.observe(nil)
    log.append(.init(method: "GET", path: "/api/health", body: nil, status: 200))
    #expect(seen.paths.count == 2)
    #expect(log.entries.count == 3)
}

@Test func eventsCarryOnlyWordsTheServerKeeps() throws {
    let events: [FunnelEvent] = [.door(.love, hit: false), .shadow(.love, .left), .arrive(hour: 21), .lamp, .tend(night: 3)]
    for e in events {
        let kept = (e.request.props ?? [:]).values.allSatisfy { $0.isKept }
        #expect(kept, "\(e)")
    }
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys]
    #expect(String(decoding: try enc.encode(FunnelEvent.shadow(.love, .left).request), as: UTF8.self)
            == #"{"name":"shadow","props":{"door":"love","shadow":"left"}}"#)
    // The main screen's events (51d7779), with the props app.js EVENTS keeps.
    #expect(String(decoding: try enc.encode(FunnelEvent.home(dust: 2, lamp: .due).request), as: UTF8.self)
            == #"{"name":"home","props":{"dust":2,"lamp":"due"}}"#)
    #expect(String(decoding: try enc.encode(FunnelEvent.dust(level: 3).request), as: UTF8.self) == #"{"name":"dust","props":{"level":3}}"#)
    #expect(String(decoding: try enc.encode(FunnelEvent.notnow(where: "door").request), as: UTF8.self)
            == #"{"name":"notnow","props":{"where":"door"}}"#)
    #expect(FunnelEvent.appear.request.name == "appear" && FunnelEvent.appear.request.props == nil)
    #expect(FunnelEvent.ask.request.name == "ask" && FunnelEvent.ask.request.props == nil)
    #expect(EventValue.word("Love letters").isKept == false)
    #expect(EventValue.word(String(repeating: "a", count: 25)).isKept == false)
}
