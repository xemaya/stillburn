// TEMPORARY (B): stand-ins for C's back scripts (reading.js, clearing.js, mark.js, lamp.js), with C's signatures, so
// boot builds and the front walks run here before C's ports land on ios-rebuild. Each one parks. This file
// is deleted when B rebases onto C's merge; nothing else changes then.

import Foundation
import StillburnRules
import StillburnWire

/// C's: what turnAndRead resolves with.
nonisolated public enum ReadingOutcome: Equatable, Sendable {
    case reading(StoredReading)
    case crisis
    case decline(DeclineKind)
}

extension Flow {
    public func turnAndRead(chart: Chart, warm: Warm?, door: Door, shadow: ShadowKey, text: String, line: String,
                            plan: Plan, between: Between? = nil, matter: String?, sealed: DayKey? = nil,
                            ai: Bool = false) async throws -> ReadingOutcome {
        try await park()
    }

    public func clearing(_ remedy: Remedy, line: String, guardian: GuardianKey) async throws {
        try await park()
    }

    public func giveMark(_ mark: MarkGlyph, lampLit: Bool = false) async throws {
        try await park()
    }

    public func firstLamp(reading: StoredReading, warm: Warm?) async throws {
        try await park()
    }

    public func nightly(_ lamp: StoredLamp) async throws {
        try await park()
    }

    public func sanctuary() async throws {
        try await park()
    }
}
