// /api/me against the phone, for contract A.3 (C; architecture.md 3.11). B's boot applies the plan at launch,
// FlowHost on .active.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public enum ReconcileAction: Equatable, Sendable {
    /// A lit lamp the phone lacks: adopt without her words (Q-adopt default). Also the phone's own lamp without a
    /// server id when the server's lit lamp is that one (a lost 201): it takes the server's id and keeps her words.
    case adopt(LampDTO)
    /// Lapsed, tied or returned on the server: close on the phone, never tend.
    case closeLocal(LampStatus)
    /// A phone lamp without a server id: queue lightLamp.
    case register(UUID)
    /// user.mansion is null but the phone has a chart.
    case resendProfile
}

public enum Reconcile {
    // native: reconcile
    /// The rows of contract A.3, in this order: the phone's lamp closed on the server is closed on the phone; a lit lamp
    /// on the server that the phone lacks is adopted (or, when it is the phone's own lamp without an id, its id taken);
    /// a phone lamp without an id is registered while the server can still take it (within two days of its sealed day,
    /// and no other lamp burning there); the chart is sent again when the server has none.
    public static func plan(phone: PhoneState, me: MeResponse, today: DayKey) -> [ReconcileAction] {
        var out: [ReconcileAction] = []
        var lamp = phone.lamp
        if let mine = lamp, let id = mine.id, let theirs = me.lamps.first(where: { $0.id == id }),
           [.lapsed, .tied, .returned].contains(theirs.status) {
            out.append(.closeLocal(theirs.status))
            lamp = nil
        }
        let lit = me.litLamp
        if let mine = lamp {
            if mine.id == nil {
                if let lit, same(mine, lit) {
                    out.append(.adopt(lit))
                } else if lit == nil, abs(DayKey.daysBetween(today, mine.reading.sealedDay)) <= 2 {
                    out.append(.register(mine.local))
                }
            }
        } else if let lit {
            out.append(.adopt(lit))
        }
        if me.user.mansion == nil, phone.chart != nil { out.append(.resendProfile) }
        return out
    }

    /// The lamp the server lit for this one: the same sealed day, door, shadow and lot (A.3, R04).
    public static func same(_ mine: StoredLamp, _ theirs: LampDTO) -> Bool {
        mine.reading.sealedDay == theirs.sealedDay && mine.reading.door == theirs.door && mine.reading.shadow == theirs.shadow
            && mine.reading.lot.number == theirs.lot
    }

    // native: reconcile
    /// Applies the plan to the phone and the outbox (S0 review C7): B's boot calls it at launch, FlowHost on .active.
    /// An adopted lamp gets a StoredReading built from the LampDTO (sealedDay, door, shadow, block, remedy, lot number
    /// and grade, loosen night), with empty strings for her words, nil for matter, mark, when, between, special and
    /// foretold, and plan .plain, as lamp.js:91 tolerates (`const rd = lamp.reading || {}`). A lamp whose close waits
    /// in the outbox is not adopted: row 1 is a lamp the phone lost, and this one it let go (merge review 8). A closed
    /// lamp is archived with its PastOutcome (lapsed included), and its queued tends and close are dropped.
    public static func apply(_ actions: [ReconcileAction], phone: PhoneStore, outbox: Outbox, day: DayClock) {
        for a in actions {
            switch a {
            case .closeLocal(let status):
                guard let lamp = phone.get().lamp else { continue }
                outbox.drop(lamp: lamp.local)
                phone.set { s in
                    s.lamp = nil
                    s.past = (s.past ?? []) + [PastLamp(day: lamp.reading.sealedDay, outcome: outcome(status))]
                }
            case .adopt(let dto):
                if let mine = phone.get().lamp {
                    guard mine.id == nil, same(mine, dto) else { continue }
                    outbox.drop(lamp: mine.local, kinds: [.lightLamp])
                    phone.set { $0.lamp?.id = dto.id }
                    outbox.registered(mine.local, id: dto.id)
                } else {
                    guard !outbox.closes(dto) else { continue }
                    let lamp = StoredLamp(id: dto.id, night: dto.night, lastDay: dto.lastDay, lastAt: noon(of: dto.lastDay, day: day),
                                          vow: nil, reading: reading(dto))
                    phone.set { $0.lamp = lamp }
                }
            case .register(let local):
                guard let lamp = phone.get().lamp, lamp.local == local, lamp.id == nil else { continue }
                let r = lamp.reading
                let req = LampRequest(sealedDay: r.sealedDay, door: r.door, shadow: r.shadow, block: r.block, remedy: r.remedy,
                                      lot: r.lot.number, grade: r.lot.grade, loosenNight: r.loosen.night, matter: r.matter)
                outbox.enqueue(OutboxRecord.lightLamp(req, lamp: local, at: day.now()), tried: false)
            case .resendProfile:
                guard let chart = phone.get().chart else { continue }
                outbox.enqueue(OutboxRecord.profile(ProfileRequest(mansion: chart.natal, guardian: chart.guardian), at: day.now()),
                               tried: false)
            }
        }
    }

    static func outcome(_ s: LampStatus) -> PastOutcome {
        switch s {
        case .lapsed: return .lapsed
        case .tied: return .tied
        case .returned: return .returned
        default: return .unknown
        }
    }

    /// What the phone keeps of a lamp it adopts: what the DTO says, nothing of her words. `loosen.kind` is a
    /// placeholder: only reading.js reads it, when the reading is composed; lamp.js reads `loosen.night` alone.
    static func reading(_ l: LampDTO) -> StoredReading {
        let lot = ReadingLot(number: l.lot, upper: 0, lower: 0, moving: 0, lines: [], grade: l.grade, name: "", poem: [],
                             gradeName: "", clause: "")
        let c = ComposedReading(sealedDay: l.sealedDay, dateLabel: "", line: "", lot: lot, block: l.block, blockName: "",
                                verdict: [], special: nil, still: false, loosen: Loosen(night: l.loosenNight, kind: .origin),
                                loosenText: "", when: nil, between: nil, remedy: l.remedy, foretold: nil, guardianLine: "",
                                bija: "", byChart: "", door: l.door, shadow: l.shadow, source: "")
        return StoredReading(c, plan: .plain, matter: nil, mark: nil)
    }

    /// Epoch ms of noon on a day in the phone's zone: an evening of that civil night (lamp.js counts evenings from it).
    static func noon(of d: DayKey, day: DayClock) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = day.zone
        let date = cal.date(from: DateComponents(year: d.y, month: d.m, day: d.d, hour: 12)) ?? day.now()
        return (date.timeIntervalSince1970 * 1000).rounded()
    }
}
