// What the wire and store tests share: the contract fixtures, a URLProtocol that answers instead of the network, a day
// clock the test sets, and a scratch folder.

import Foundation
import StillburnFlow
import StillburnRules
import StillburnWire

nonisolated enum Fixtures {
    static let folder: URL = Bundle.module.url(forResource: "Contract", withExtension: nil)!

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: folder.appendingPathComponent(name + ".json"))
    }

    struct Entry: Decodable, Sendable { let name: String; let status: Int }

    /// INDEX.json: every fixture with the status it was captured with.
    static var index: [Entry] {
        get throws { try JSONDecoder().decode([Entry].self, from: data("INDEX")) }
    }

    static func status(_ name: String) throws -> Int {
        guard let e = try index.first(where: { $0.name == name }) else { throw Missing(name: name) }
        return e.status
    }

    struct Missing: Error { let name: String }
}

/// One request as the stub saw it.
nonisolated struct SeenRequest: Sendable {
    let method: String
    let path: String
    let headers: [String: String]
    let body: Data?

    func header(_ name: String) -> String? {
        headers.first { $0.key.lowercased() == name.lowercased() }?.value
    }
}

/// Answers every request to http://127.0.0.1:<port>/ with the handler registered for that port, and keeps what it was
/// sent. Each test takes its own port, so tests running side by side never share a handler.
nonisolated final class StubProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (SeenRequest) -> (status: Int, headers: [String: String], body: Data)

    private static let lock = NSLock()
    nonisolated(unsafe) private static var handlers: [Int: Handler] = [:]
    nonisolated(unsafe) private static var seen: [Int: [SeenRequest]] = [:]
    nonisolated(unsafe) private static var nextPort = 41_000

    /// A fresh port with its handler: the base URL a client under test is given.
    static func base(_ handler: @escaping Handler) -> (URL, Int) {
        lock.withLock {
            nextPort += 1
            handlers[nextPort] = handler
            return (URL(string: "http://127.0.0.1:\(nextPort)/")!, nextPort)
        }
    }

    static func requests(_ port: Int) -> [SeenRequest] { lock.withLock { seen[port] ?? [] } }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "127.0.0.1"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let port = request.url?.port ?? 0
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream {
            stream.open()
            var d = Data()
            var buf = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buf, maxLength: buf.count)
                if n <= 0 { break }
                d.append(buf, count: n)
            }
            stream.close()
            body = d
        }
        let r = SeenRequest(method: request.httpMethod ?? "GET", path: request.url?.path ?? "",
                            headers: request.allHTTPHeaderFields ?? [:], body: body)
        let handler: Handler? = Self.lock.withLock {
            Self.seen[port, default: []].append(r)
            return Self.handlers[port]
        }
        guard let handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        let a = handler(r)
        if a.status == 0 {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        var headers = a.headers
        headers["Content-Type"] = headers["Content-Type"] ?? "application/json; charset=utf-8"
        let response = HTTPURLResponse(url: url, statusCode: a.status, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: a.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// A day clock the test moves by hand.
final class TestDayClock: DayClock {
    var date: Date
    let zone: TimeZone

    init(_ date: Date, zone: TimeZone = TimeZone(identifier: "UTC")!) {
        self.date = date
        self.zone = zone
    }

    /// Noon (UTC by default) of a day.
    convenience init(day: String, hour: Int = 12, zone: TimeZone = TimeZone(identifier: "UTC")!) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let k = DayKey(day)!
        self.init(cal.date(from: DateComponents(year: k.y, month: k.m, day: k.d, hour: hour))!, zone: zone)
    }

    func now() -> Date { date }

    func advance(_ seconds: TimeInterval) { date = date.addingTimeInterval(seconds) }

    func advance(days: Int) { date = date.addingTimeInterval(TimeInterval(days) * 86_400) }

    /// The day in the clock's zone (the server's day under a midnight boundary).
    var today: DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return DayKey(y: c.year!, m: c.month!, d: c.day!)!
    }
}

/// A folder of its own under the temporary directory, removed by the caller.
func scratchFolder(_ name: String = #function) -> URL {
    let safe = name.filter { $0.isLetter || $0.isNumber }
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("stillburn-tests", isDirectory: true)
        .appendingPathComponent(safe + "-" + UUID().uuidString, isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

extension DayKey {
    func plus(_ n: Int) -> DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.date(from: DateComponents(year: y, month: m, day: self.d, hour: 12))!
        let c = cal.dateComponents([.year, .month, .day], from: d.addingTimeInterval(TimeInterval(n) * 86_400))
        return DayKey(y: c.year!, m: c.month!, d: c.day!)!
    }
}
