// The DEBUG panel (D; architecture.md 2.2, 8.2; design-script 3.10): nights forward, a set hour, the pace, restart
// and a fresh phone. In the app a long press on the top-left corner opens it; the Desk shows it beside the stage.
// DEBUG only: the Release build holds none of it (`ios/test.sh --release-check`).

#if DEBUG
import SwiftUI
import StillburnFlow

public struct DebugPanel: View {
    let model: AppModel
    @State private var note = ""

    public init(model: AppModel) { self.model = model }

    private var host: FlowHost { model.host }
    private var shifted: ShiftedDayClock? { host.services.day as? ShiftedDayClock }
    private var live: LiveClock? { host.stage.clock as? LiveClock }

    /// The card on screen comes up again with its light, then the petals fall around it (opening.js inviteGuardian's
    /// effects alone, to look at them on any screen with a card).
    @MainActor static func appear(_ host: FlowHost) -> String {
        let stage = host.stage
        guard let plate = stage.screens.last?.items.last(where: { if case .plate = $0.content { return true }; return false }),
              case .plate(let spec) = plate.content else { return "no card here" }
        stage.unset(plate, .awake)
        stage.unset(plate, .appearing)
        stage.unset(plate, .small)
        stage.fx.post(.flowersStop)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            stage.fx.post(.appear(item: plate.id, guardian: spec.guardian))
            try? await Task.sleep(for: .milliseconds(900))
            stage.set(plate, .appearing)
            try? await Task.sleep(for: .milliseconds(Int(FXRequest.appearMs(spec.guardian)) - 900))
            stage.set(plate, .awake)
            stage.fx.post(.flowers(avoid: [plate.id], count: 54))
        }
        return "appearing"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: "DEBUG").font(Faces.mono(10)).foregroundStyle(Palette.pearlDim)
            row("Night +1") { travel { $0.days += 1 } }
            row("At 21:30") { travel { $0.at = DateComponents(hour: 21, minute: 30) } }
            row("At 03:59") { travel { $0.at = DateComponents(hour: 3, minute: 59) } }
            row("Real time") { travel { $0 = TimeTravel() } }
            HStack(spacing: 8) {
                row("Normal") { live?.pace = .normal; note = "pace normal" }
                row("Reduced") { live?.pace = .reduced; note = "pace reduced" }
                row("Fast") { live?.pace = .fast; note = "pace fast" }
            }
            row("Appear") { note = Self.appear(host) }
            row("Restart") { Task { await host.restart() }; note = "restarted" }
            row("Fresh phone") {
                // What Erase everything wipes, in its order (Keeping.swift): the phone, the queue with its refusals,
                // the session. A queued call must never reach the next account (deviation erase-wipe; the review of
                // 2026-12-10, item 10).
                host.services.phone.clear()
                host.services.outbox.clear()
                host.services.tokens.clear()
                Task { await host.restart() }
                note = "phone cleared"
            }
            Text(verbatim: note).font(Faces.mono(9)).foregroundStyle(Palette.pearlDim)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.night.opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.hairline(Access()), lineWidth: 1))
    }

    private func row(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: label.uppercased()).font(Faces.mono(10)).tracking(1.2).foregroundStyle(Palette.pearl)
                .padding(.vertical, 6).padding(.horizontal, 10)
                .overlay(Capsule().strokeBorder(Palette.buttonBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func travel(_ change: (inout TimeTravel) -> Void) {
        guard let clock = shifted else { note = "no time travel on this clock"; return }
        change(&clock.travel)
        host.dayTick()
        note = "+\(clock.travel.days) nights" + (clock.travel.at.map { String(format: " at %02d:%02d", $0.hour ?? 0, $0.minute ?? 0) } ?? "")
    }
}

/// The corner that opens the panel in the app: a long press on the top-left 60 pt.
struct DebugCorner: View {
    let model: AppModel
    @State private var open = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: 60, height: 60)
                .contentShape(Rectangle())
                .onLongPressGesture(minimumDuration: 1.2) { open.toggle() }
                .accessibilityHidden(true)
                // STILLBURN_APPEAR=1 in the launch environment: the card on screen appears once, 2 s in (to look at
                // the light from a script, where a long press is unreliable).
                .task {
                    guard ProcessInfo.processInfo.environment["STILLBURN_APPEAR"] == "1" else { return }
                    try? await Task.sleep(for: .seconds(2))
                    _ = DebugPanel.appear(model.host)
                }
            if open {
                DebugPanel(model: model)
                    .padding(.top, 64)
                    .padding(.leading, 12)
            }
        }
    }
}
#endif
