// Calls that must reach the server in the end: profile, lightLamp, tend, close (C; architecture.md 3.11, 5.4).
// A script that fails one of these enqueues it; the outbox sends it again until the server answers for good.
//
// Rules: a lightLamp goes before that lamp's tends and close; a close goes behind the lamp's queued tends (the server
// closes a lamp only after its seventh tend, 409 not yet before it) and replaces a queued close of the same lamp
// (architecture 3.11, amended 2026-12-10). A lamp's records go in order: one left queued holds back the rest of its
// lamp, so a tend never overtakes an earlier one (400 input) and a close never goes before its tends. A lightLamp goes
// behind the queued closes of other lamps, since the server takes no lamp while another burns (409 lit); refused as
// lit for a lamp whose close cannot land, it is dropped ("lit", the review of 2026-12-10). A record is
// dropped on a definitive answer (2xx, `already`, `lampNotFound`, `notYet`, a 409 for a lamp the server has closed, or a
// 400 the server will always give), or
// once it is 14 days old. Within a launch a record is tried at once, then after 30 s, 2 min and
// 10 min; after that only once per launch. A flush that is forced (at launch, on .active, after any successful call)
// also sends a record whose last try found no network, whatever its backoff. The outbox flushes at launch, on
// .active, after any successful call (FlushingAPI), and on the app's minute tick when a record is due.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public struct OutboxRecord: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case profile, lightLamp, tend, close }
    public var kind: Kind
    /// StoredLamp.local
    public var lamp: UUID?
    /// The request JSON; never free text.
    public var body: Data
    public var firstTried: Date
    public var tries: Int
    public var nextAt: Date
    public init(kind: Kind, lamp: UUID?, body: Data, firstTried: Date, tries: Int, nextAt: Date) {
        self.kind = kind
        self.lamp = lamp
        self.body = body
        self.firstTried = firstTried
        self.tries = tries
        self.nextAt = nextAt
    }

    /// A record for a call that has just failed once: its first retry is 30 s away (or the next forced flush).
    static func failed(_ kind: Kind, lamp: UUID?, body: Data, at: Date) -> OutboxRecord {
        OutboxRecord(kind: kind, lamp: lamp, body: body, firstTried: at, tries: 1, nextAt: at.addingTimeInterval(Outbox.backoff[0]))
    }

    public static func profile(_ r: ProfileRequest, at: Date) -> OutboxRecord {
        .failed(.profile, lamp: nil, body: WireCodec.encode(r), at: at)
    }

    public static func lightLamp(_ r: LampRequest, lamp: UUID, at: Date) -> OutboxRecord {
        .failed(.lightLamp, lamp: lamp, body: WireCodec.encode(r), at: at)
    }

    /// `r.id` may be "" while the lamp has no server id: the outbox fills it in once its lightLamp is answered.
    public static func tend(_ r: TendRequest, lamp: UUID, at: Date) -> OutboxRecord {
        .failed(.tend, lamp: lamp, body: WireCodec.encode(r), at: at)
    }

    /// `r.id` may be "" while the lamp has no server id, as for a tend.
    public static func close(_ r: CloseRequest, lamp: UUID, at: Date) -> OutboxRecord {
        .failed(.close, lamp: lamp, body: WireCodec.encode(r), at: at)
    }
}

public protocol OutboxStore: AnyObject {
    func load() -> [OutboxRecord]
    func save(_ records: [OutboxRecord])
}

/// 403 `account` refusals (E6): when each unfinished transaction was last refused, kept across launches so that it is
/// sent at most once a day, not at every cold launch (merge review 11). FileOutboxStore keeps them beside outbox.json.
public protocol RefusalStore: AnyObject {
    func loadRefusals() -> [UInt64: Date]
    func saveRefusals(_ refusals: [UInt64: Date])
}

/// `outbox.json` in the given folder (Application Support/Stillburn in the app): complete file protection, excluded
/// from backup. An unreadable file reads as empty. The purchase refusals are `refused.json` beside it.
public final class FileOutboxStore: OutboxStore, RefusalStore {
    private let directory: URL
    private let url: URL
    private let refusalsURL: URL

    public init(directory: URL) {
        self.directory = directory
        url = directory.appendingPathComponent("outbox.json")
        refusalsURL = directory.appendingPathComponent("refused.json")
    }

    public func loadRefusals() -> [UInt64: Date] {
        guard let data = try? Data(contentsOf: refusalsURL),
              let byName = try? JSONDecoder().decode([String: Date].self, from: data) else { return [:] }
        return Dictionary(byName.compactMap { k, v in UInt64(k).map { ($0, v) } }, uniquingKeysWith: { a, _ in a })
    }

    public func saveRefusals(_ refusals: [UInt64: Date]) {
        if refusals.isEmpty {
            try? FileManager.default.removeItem(at: refusalsURL)
            return
        }
        let byName = Dictionary(refusals.map { (String($0.key), $0.value) }, uniquingKeysWith: { a, _ in a })
        guard let data = try? JSONEncoder().encode(byName) else { return }
        try? ProtectedFile.write(data, to: refusalsURL, in: directory)
    }

    public func load() -> [OutboxRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([OutboxRecord].self, from: data)) ?? []
    }

    public func save(_ records: [OutboxRecord]) {
        if records.isEmpty {
            try? FileManager.default.removeItem(at: url)
            return
        }
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? ProtectedFile.write(data, to: url, in: directory)
    }
}

public final class Outbox {
    let store: OutboxStore
    let api: StillburnAPI
    let day: DayClock
    /// The phone store a retried lightLamp writes the server id into, a 409 lit adopts into, and a queued tend reads
    /// the id from (S0 review C6). FlowHost.init attaches it; Services built without FlowHost (tests) attach it too.
    public private(set) var phone: PhoneStore?

    /// Why records were dropped without being delivered, in order (`notYet` is logged here): tests and walks read it.
    public private(set) var dropped: [(kind: OutboxRecord.Kind, why: String)] = []
    /// Tries of each record in this launch, and whether its last try found no network.
    private var tried: [Data: Int] = [:]
    private var noNetwork: Set<Data> = []
    private var flushing = false
    /// Flushes asked to wait for the running one (`flush(force:wait: true)`), resumed when it ends.
    private var waiters: [CheckedContinuation<Void, Never>] = []
    /// The stage's ledger (FlowHost attaches it): a flush that waits for the running one counts as parked there, so
    /// headless time may move while it waits.
    private var ledger: Ledger?

    public init(store: OutboxStore, api: StillburnAPI, day: DayClock) {
        self.store = store
        self.api = api
        self.day = day
    }

    public func attach(phone: PhoneStore) { self.phone = phone }
    public func attach(ledger: Ledger) { self.ledger = ledger }

    /// The records waiting, in order.
    public var records: [OutboxRecord] { store.load() }
    public var isEmpty: Bool { store.load().isEmpty }

    /// A new launch: every record may be tried once more (FlowHost calls it at each boot).
    public func launched() {
        tried = [:]
        noNetwork = []
    }

    public func enqueue(_ r: OutboxRecord) { enqueue(r, tried: true) }

    /// `tried`: the call was just tried and failed (a script's), so its first retry waits; false: never tried (a
    /// Reconcile registration or profile resend), so the next flush sends it.
    func enqueue(_ r: OutboxRecord, tried wasTried: Bool) {
        var records = store.load()
        let key = Self.key(r)
        switch r.kind {
        case .profile:
            records.removeAll { $0.kind == .profile }
            records.append(r)
        case .lightLamp:
            guard !records.contains(where: { $0.kind == .lightLamp && $0.lamp == r.lamp }) else { return }
            if let i = records.firstIndex(where: { $0.lamp == r.lamp && ($0.kind == .tend || $0.kind == .close) }) {
                records.insert(r, at: i)
            } else {
                records.append(r)
            }
        case .tend:
            guard !records.contains(where: { $0.kind == .close && $0.lamp == r.lamp }) else { return }
            records.append(r)
        case .close:
            // Behind the lamp's queued tends: none can be queued after it, so the end of the queue is behind them all.
            // A lamp the server holds (no lightLamp of its own queued) is closed before another lamp's lightLamp queued
            // after its records: the server takes no lamp while it burns (409 lit, the review of 2026-12-10).
            records.removeAll { $0.kind == .close && $0.lamp == r.lamp }
            let after = records.lastIndex { $0.lamp == r.lamp }.map { $0 + 1 } ?? 0
            if !records.contains(where: { $0.kind == .lightLamp && $0.lamp == r.lamp }),
               let i = records[after...].firstIndex(where: { $0.kind == .lightLamp }) {
                records.insert(r, at: i)
            } else {
                records.append(r)
            }
        }
        if wasTried {
            tried[key, default: 0] += 1
            noNetwork.insert(key)
        }
        store.save(records)
    }

    /// A queued close names this server lamp: by its id, or, for a close without one yet, by the queued lightLamp of
    /// its lamp (the same sealed day, door, shadow and lot: a lost 201). Reconcile does not adopt such a lamp: the
    /// phone let it go, it did not lose it (merge review 8).
    public func closes(_ lamp: LampDTO) -> Bool {
        let records = store.load()
        for r in records where r.kind == .close {
            guard let c = try? JSONDecoder().decode(CloseBody.self, from: r.body) else { continue }
            if c.id == lamp.id { return true }
            guard c.id.isEmpty, let light = records.first(where: { $0.kind == .lightLamp && $0.lamp == r.lamp }),
                  let l = try? JSONDecoder().decode(LampBody.self, from: light.body) else { continue }
            if l.sealedDay == lamp.sealedDay, l.door == lamp.door, l.shadow == lamp.shadow, l.lot == lamp.lot { return true }
        }
        return false
    }

    /// Drops a lamp's queued records (of the given kinds): Reconcile, when the lamp closed on the server or turned out
    /// to be lit there already.
    public func drop(lamp: UUID, kinds: Set<OutboxRecord.Kind> = [.lightLamp, .tend, .close]) {
        var records = store.load()
        records.removeAll { $0.lamp == lamp && kinds.contains($0.kind) }
        store.save(records)
    }

    /// Erase everything (R6): nothing queued for an erased account is ever sent, and the purchase refusals kept
    /// beside the queue go too.
    public func clear() {
        store.save([])
        (store as? RefusalStore)?.saveRefusals([:])
        tried = [:]
        noNetwork = []
    }

    /// Records of this server lamp wait in the queue: by the id in their body, or by their lamp on the phone.
    public func holds(lamp id: String) -> Bool {
        let local = phone?.get().lamp.flatMap { $0.id == id ? $0.local : nil }
        return store.load().contains { r in
            if let local, r.lamp == local { return true }
            switch r.kind {
            case .tend: return (try? JSONDecoder().decode(TendBody.self, from: r.body))?.id == id
            case .close: return (try? JSONDecoder().decode(CloseBody.self, from: r.body))?.id == id
            case .profile, .lightLamp: return false
            }
        }
    }

    /// A close waits in the queue: a lightLamp goes behind it (FlushingAPI, flush).
    public var holdsClose: Bool { store.load().contains { $0.kind == .close } }

    // native: lamp-lit-elsewhere
    /// 409 lit for another lamp (the review of 2026-12-10). When the lamp burning there is one the phone let go (its
    /// sealed day is in `past`) and its close can still land, queued already or taken by the server again today
    /// (Reconcile.resendable), the close is queued as never tried and this is true: the lightLamp goes behind it. Else
    /// false: retried, the lightLamp would be refused again, since the server measures the old lamp's idle days to the
    /// new lamp's sealed day.
    func closeFirst(_ lit: LampDTO) -> Bool {
        if closes(lit) { return true }
        let now = day.now()
        let today = Civil.night(of: now, in: day.zone)
        guard let gone = phone?.get().past?.last(where: { $0.day == lit.sealedDay }),
              let outcome = Reconcile.resendable(lit, gone.outcome, today: today) else { return false }
        // The phone kept no local id for a lamp it archived; the close carries the server's, as Reconcile's.
        enqueue(.close(CloseRequest(id: lit.id, outcome: outcome, day: today), lamp: UUID(), at: now), tried: false)
        return true
    }

    /// Then once per launch.
    nonisolated public static let backoff: [TimeInterval] = [30, 120, 600]
    nonisolated public static let maxAge: TimeInterval = 14 * 86_400

    /// Sends what is due, in order; returns how many records of each kind were settled (delivered, or answered for
    /// good). Stops at the first try that finds no network or no session.
    @discardableResult public func flush() async -> [OutboxRecord.Kind: Int] {
        await flush(force: false)
    }

    /// Records due now, without sending anything: the minute tick flushes only then.
    public var hasDue: Bool {
        let now = day.now()
        return store.load().contains { due($0, now: now, force: false) }
    }

    /// While another flush is running, this one returns at once (that one sends what is due), unless `wait`: then it
    /// waits for it to end and sends in its turn (FlowHost.foreground, which reads /api/me only after the outbox has
    /// had its turn, merge review 8).
    @discardableResult public func flush(force: Bool, wait: Bool = false) async -> [OutboxRecord.Kind: Int] {
        while flushing {
            guard wait else { return [:] }
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                ledger?.blocked += 1
                waiters.append(c)
            }
        }
        flushing = true
        defer { flushed() }
        var settled: [OutboxRecord.Kind: Int] = [:]
        let now = day.now()
        var records = store.load()
        for r in records where now.timeIntervalSince(r.firstTried) > Self.maxAge { dropped.append((r.kind, "old")) }
        records.removeAll { now.timeIntervalSince($0.firstTried) > Self.maxAge }
        store.save(records)
        /// Lamps with a record this pass left queued (not due, or kept): the rest of that lamp's records wait behind it.
        var waiting: Set<UUID> = []
        /// A close this pass left queued: every lightLamp after it waits too, and its lamp's records with it, since the
        /// server takes no lamp while the closing one burns (409 lit, the review of 2026-12-10).
        var closeLeft = false
        var i = 0
        while i < records.count {
            let r = records[i]
            if let lamp = r.lamp, waiting.contains(lamp) || (r.kind == .lightLamp && closeLeft) {
                waiting.insert(lamp)
                if r.kind == .close { closeLeft = true }
                i += 1
                continue
            }
            guard due(r, now: now, force: force) else {
                if let lamp = r.lamp { waiting.insert(lamp) }
                if r.kind == .close { closeLeft = true }
                i += 1
                continue
            }
            let answer = await send(r)
            records = store.load()
            guard let at = records.firstIndex(of: r) else { continue }
            switch answer {
            case .settled:
                records.remove(at: at)
                settled[r.kind, default: 0] += 1
                store.save(records)
                i = at
            case .drop(let why):
                records.remove(at: at)
                dropped.append((r.kind, why))
                settled[r.kind, default: 0] += 1
                store.save(records)
                i = at
            case .keep(let offline, let stop):
                let key = Self.key(r)
                var kept = r
                kept.tries += 1
                let n = tried[key, default: 0]
                kept.nextAt = now.addingTimeInterval(Self.backoff[min(max(n - 1, 0), Self.backoff.count - 1)])
                records[at] = kept
                if offline { noNetwork.insert(key) } else { noNetwork.remove(key) }
                store.save(records)
                if let lamp = r.lamp { waiting.insert(lamp) }
                if r.kind == .close { closeLeft = true }
                if stop { return settled }
                i = at + 1
            }
        }
        return settled
    }

    /// The running flush has ended: the flushes waiting for it go on (each waker unparks what it resumes).
    private func flushed() {
        flushing = false
        let waiting = waiters
        waiters = []
        for c in waiting {
            ledger?.blocked -= 1
            c.resume()
        }
    }

    /// Due: not yet tried in this launch; or its backoff has run out and it has tries left in this launch; or the flush
    /// is forced and its last try found no network.
    private func due(_ r: OutboxRecord, now: Date, force: Bool) -> Bool {
        let key = Self.key(r)
        let n = tried[key, default: 0]
        if n == 0 { return true }
        if force && noNetwork.contains(key) { return true }
        return n <= Self.backoff.count && now >= r.nextAt
    }

    /// A record's identity in this launch: everything but its counters.
    static func key(_ r: OutboxRecord) -> Data {
        var d = Data(r.kind.rawValue.utf8)
        d.append(Data((r.lamp?.uuidString ?? "-").utf8))
        d.append(r.body)
        return d
    }

    private enum Answer {
        case settled
        case drop(String)
        case keep(offline: Bool, stop: Bool)
    }

    private func send(_ r: OutboxRecord) async -> Answer {
        let key = Self.key(r)
        tried[key, default: 0] += 1
        do {
            switch r.kind {
            case .profile:
                guard let req = try? JSONDecoder().decode(ProfileBody.self, from: r.body) else { return .drop("unreadable") }
                try await api.setProfile(ProfileRequest(mansion: req.mansion, guardian: req.guardian))
            case .lightLamp:
                guard let req = try? JSONDecoder().decode(LampBody.self, from: r.body) else { return .drop("unreadable") }
                do {
                    let lit = try await api.lightLamp(req.request)
                    registered(r.lamp, id: lit.id)
                } catch APIFailure.server(.lit) {
                    // Which lamp burns there is not known yet, or none burns any more: asked again later.
                    guard let me = try? await api.me(), let lamp = me.litLamp else { return .keep(offline: false, stop: false) }
                    if lamp.sealedDay == req.sealedDay, lamp.door == req.door, lamp.shadow == req.shadow, lamp.lot == req.lot {
                        // Its 201 was lost and the lamp already burns on the server: adopt that one (contract A.3, R04).
                        registered(r.lamp, id: lamp.id)
                    } else if closeFirst(lamp) {
                        // 409 lit (a): the lamp she let go is closed first; this one waits behind its close.
                        return .keep(offline: false, stop: false)
                    } else {
                        // (b) Deviation lamp-lit-elsewhere: this lamp stays on the phone without an id, as lamp.js keeps
                        // it, and nothing more is sent for it.
                        return .drop("lit")
                    }
                }
            case .tend:
                guard var req = try? JSONDecoder().decode(TendBody.self, from: r.body) else { return .drop("unreadable") }
                guard let id = serverID(req.id, lamp: r.lamp) else { return .drop("no lamp id") }
                req.id = id
                _ = try await api.tend(TendRequest(id: req.id, day: req.day))
            case .close:
                guard var req = try? JSONDecoder().decode(CloseBody.self, from: r.body) else { return .drop("unreadable") }
                guard let id = serverID(req.id, lamp: r.lamp) else { return .drop("no lamp id") }
                req.id = id
                _ = try await api.close(CloseRequest(id: req.id, outcome: req.outcome, day: req.day))
            }
            return .settled
        } catch let e as APIFailure {
            switch e {
            case .offline: return .keep(offline: true, stop: true)
            case .server(.auth): return .keep(offline: false, stop: true)
            case .server(.lampNotFound): return .drop("lampNotFound")
            case .server(.notYet): return .drop("notYet")
            // A tend for a lamp the server has closed (409 lapsed, tied or returned, server 1eb0923): it tends no more.
            case .server(.unexpected(status: 409, code: let code)) where ["lapsed", "tied", "returned"].contains(code ?? ""):
                return .drop("closed")
            // The server will give the same answer to the same body: the record can never be delivered.
            case .server(.input): return .drop("input")
            case .server(.badJSON): return .drop("bad json")
            case .server(.tooLarge): return .drop("too large")
            case .server(.jsonOnly): return .drop("json only")
            default: return .keep(offline: false, stop: false)
            }
        } catch {
            return .keep(offline: false, stop: true)
        }
    }

    /// The server id a queued tend or close is sent with: its own, or its lamp's on the phone.
    private func serverID(_ own: String, lamp: UUID?) -> String? {
        if !own.isEmpty { return own }
        guard let lamp, let stored = phone?.get().lamp, stored.local == lamp else { return nil }
        return stored.id
    }

    /// A lightLamp answered: the phone's lamp and the queued records of that lamp get the server id.
    func registered(_ lamp: UUID?, id: String) {
        guard let lamp else { return }
        if let stored = phone?.get().lamp, stored.local == lamp, stored.id == nil {
            phone?.set { $0.lamp?.id = id }
        }
        var records = store.load()
        var changed = false
        for (k, r) in records.enumerated() where r.lamp == lamp {
            switch r.kind {
            case .tend:
                if var t = try? JSONDecoder().decode(TendBody.self, from: r.body), t.id.isEmpty {
                    t.id = id
                    records[k].body = WireCodec.encode(TendRequest(id: t.id, day: t.day))
                    changed = true
                }
            case .close:
                if var c = try? JSONDecoder().decode(CloseBody.self, from: r.body), c.id.isEmpty {
                    c.id = id
                    records[k].body = WireCodec.encode(CloseRequest(id: c.id, outcome: c.outcome, day: c.day))
                    changed = true
                }
            default: break
            }
        }
        if changed { store.save(records) }
    }

    // The request bodies read back (the contract's requests are Encodable only).
    private struct ProfileBody: Decodable { let mansion: Int; let guardian: GuardianKey }
    private struct TendBody: Decodable { var id: String; let day: DayKey }
    private struct CloseBody: Decodable { var id: String; let outcome: CloseOutcome; let day: DayKey }
    private struct LampBody: Decodable {
        let sealedDay: DayKey, door: Door, shadow: ShadowKey, block: Block, remedy: Remedy, lot: Int, grade: Grade
        let loosenNight: Int, matter: String?
        var request: LampRequest {
            LampRequest(sealedDay: sealedDay, door: door, shadow: shadow, block: block, remedy: remedy, lot: lot, grade: grade,
                        loosenNight: loosenNight, matter: matter)
        }
    }
}

/// The API the scripts call (FlowHost wraps Services.api in it): every call goes through unchanged, and after any
/// call that succeeds, the outbox is flushed in a tracked task when it holds records (5.4: "after any successful
/// call"). Events are not counted: they never say whether they arrived. The outbox itself calls the plain API. A tend
/// or close waits behind its lamp's queued records (merge review 10), and under `.open` a read of /api/me waits behind
/// the launch's session.
public final class FlushingAPI: StillburnAPI, @unchecked Sendable {
    public let inner: StillburnAPI
    let outbox: Outbox
    let spawn: (@escaping () async -> Void) -> Void
    /// Under `.open`, FlowHost's wait for the launch's session (SessionBootstrap.ensure): until it has ended, however
    /// it ended. Nil under `.invite`, where the launch sends nothing.
    var session: (@MainActor () async throws -> Void)?

    public init(_ inner: StillburnAPI, outbox: Outbox, spawn: @escaping (@escaping () async -> Void) -> Void) {
        self.inner = inner
        self.outbox = outbox
        self.spawn = spawn
    }

    private func succeeded() {
        guard !outbox.isEmpty else { return }
        let outbox = self.outbox
        spawn { await outbox.flush(force: true) }
    }

    private func pass<T>(_ body: () async throws -> T) async throws -> T {
        let v = try await body()
        succeeded()
        return v
    }

    public func health() async throws -> HealthResponse { try await pass { try await inner.health() } }
    public func join(invite: String?) async throws -> SessionResponse { try await pass { try await inner.join(invite: invite) } }
    public func me() async throws -> MeResponse? {
        try await behindTheSession()
        let m = try await inner.me()
        if m != nil { succeeded() }
        return m
    }
    public func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse { try await pass { try await inner.answerNotice(r) } }
    public func setProfile(_ r: ProfileRequest) async throws { try await pass { try await inner.setProfile(r) } }
    public func restate(_ r: RestateRequest) async throws -> RestateResult { try await pass { try await inner.restate(r) } }
    public func reading(_ r: ReadingRequest) async throws -> ReadingResult { try await pass { try await inner.reading(r) } }
    public func lightLamp(_ r: LampRequest) async throws -> LampLitResponse {
        try await behindTheCloses()
        return try await pass { try await inner.lightLamp(r) }
    }
    public func tend(_ r: TendRequest) async throws -> TendResult {
        try await behindItsLamp(r.id)
        return try await pass { try await inner.tend(r) }
    }
    public func close(_ r: CloseRequest) async throws -> CloseResponse {
        try await behindItsLamp(r.id)
        return try await pass { try await inner.close(r) }
    }

    /// A script's tend or close goes behind its lamp's queued records (merge review 10): the outbox sends them first,
    /// and while one is still queued this call is not sent. It fails as offline, so the script queues it behind them;
    /// sent first, it would land before an earlier night, which the server then refuses (400 input).
    @MainActor private func behindItsLamp(_ id: String) async throws {
        guard outbox.holds(lamp: id) else { return }
        await outbox.flush(force: true, wait: true)
        guard !outbox.holds(lamp: id) else { throw APIFailure.offline(.notConnectedToInternet) }
    }
    /// native: no-invite. Under `.open` a script's read waits behind the launch's session (the merge of B, 2026-12-11):
    /// the launch makes the account beside the boot, and a read sent before its join is answered finds none (401), so
    /// the boot would ask for an invitation, which `.open` never does. Once the session has ended, reads go at once.
    @MainActor private func behindTheSession() async throws {
        try await session?()
    }
    /// A script's lightLamp goes behind the queued closes (409 lit, the review of 2026-12-10): the server takes no lamp
    /// while another burns, and a lamp she let go burns there until its close lands. The outbox sends them first; while
    /// one is still queued, this call fails as offline, and the script queues it behind them.
    @MainActor private func behindTheCloses() async throws {
        guard outbox.holdsClose else { return }
        await outbox.flush(force: true, wait: true)
        guard !outbox.holdsClose else { throw APIFailure.offline(.notConnectedToInternet) }
    }
    public func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse {
        try await pass { try await inner.verifyPurchase(signedTransaction) }
    }
    public func record(_ e: FunnelEvent) async { await inner.record(e) }
    public func deleteAccount() async throws { try await inner.deleteAccount() }
    public func logout() async throws { try await inner.logout() }
    #if DEBUG
    public func giftLamp() async throws -> GiftResponse { try await pass { try await inner.giftLamp() } }
    #endif
}
