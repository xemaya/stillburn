// /api/me against the phone, for contract A.3 (C; architecture.md 3.11). S0 stub: the declarations.

import Foundation
import StillburnRules
import StillburnWire

nonisolated public enum ReconcileAction: Equatable, Sendable {
    /// A lit lamp the phone lacks: adopt without her words (Q-adopt default).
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
    public static func plan(phone: PhoneState, me: MeResponse, today: DayKey) -> [ReconcileAction] { fatalError("stream C") }

    // native: reconcile
    /// Applies the plan to the phone and the outbox (S0 review C7): B's boot calls it at launch, FlowHost on .active.
    /// An adopted lamp gets a StoredReading built from the LampDTO (sealedDay, door, shadow, block, remedy, lot number
    /// and grade, loosen night), with empty strings for her words, nil for matter, mark, when, between, special and
    /// foretold, and plan .plain, as lamp.js:91 tolerates (`const rd = lamp.reading || {}`). A closed lamp is archived
    /// with its PastOutcome (lapsed included).
    public static func apply(_ actions: [ReconcileAction], phone: PhoneStore, outbox: Outbox, day: DayClock) { fatalError("stream C") }
}
