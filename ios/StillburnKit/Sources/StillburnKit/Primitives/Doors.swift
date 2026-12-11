// DoorsView (D; architecture.md 3.12, map-look 3.11): the four doors, 16 apart. Each is an arch 58 x 142 (radius 29
// at the top, 3 at the sill) in a pearl .28 hairline with a faint light rising from its foot, and its name under it
// (mono 10, pearl-dim), 12 below. The door the guardian guessed is lit: a warm spill at its foot breathing between .55
// and .3 every 3.6 s (still under Reduce Motion). The chosen door opens (a warm border, its glow, the light inside) and
// the others go to .12 over .7 s.

import SwiftUI
import StillburnRules
import StillburnFlow

struct DoorsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access

    var body: some View {
        if case .doors(let doors) = item.content {
            HStack(alignment: .top, spacing: 16) {
                ForEach(doors.indices, id: \.self) { i in
                    Button { choose(i) } label: { door(doors[i], i) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: doors[i].label))
                        .opacity(dimmed(i))
                }
            }
        }
    }

    private var chosenAt: StageMS? { item.flags[.chosen] }

    /// `.doors.chosen .door:not(.open)`: .12 over .7 s.
    private func dimmed(_ i: Int) -> Double {
        guard let at = chosenAt, let picked = item.picked, picked != i else { return 1 }
        return Transition.mix(1, 0.12, Transition.rise(from: at, t: t, ms: Tempo.door))
    }

    private func door(_ d: DoorButton, _ i: Int) -> some View {
        let open = item.picked == i ? Transition.rise(from: chosenAt ?? item.at, t: t, ms: Tempo.doorFrame) : 0
        let arch = UnevenRoundedRectangle(topLeadingRadius: 29, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 29)
        return VStack(spacing: 12) {
            ZStack {
                arch.fill(LinearGradient(colors: [Palette.doorFoot, Palette.doorFoot.opacity(0)], startPoint: .bottom, endPoint: .top))
                // `.frame::after`: the spill (lit) and the open door's inner light.
                Rectangle()
                    .fill(EllipticalGradient(colors: [Palette.doorLight.opacity(0.55), Palette.doorLight.opacity(0)],
                                             center: UnitPoint(x: 0.5, y: 1), startRadiusFraction: 0, endRadiusFraction: 0.47))   // 70 % x 60 %, clear at 72 %
                    .opacity(d.lit ? spill : 0)
                    .opacity(1 - open)
                Rectangle()
                    .fill(EllipticalGradient(colors: [Palette.doorInner, Palette.doorLight.opacity(0)],
                                             center: UnitPoint(x: 0.5, y: 0.8), startRadiusFraction: 0, endRadiusFraction: 0.72))   // 90 % x 90 %, clear at 80 %
                    .opacity(open)
            }
            .clipShape(arch)
            .overlay(arch.strokeBorder(Palette.doorFrame, lineWidth: 1).opacity(1 - open))
            .overlay(arch.strokeBorder(Palette.doorLight.opacity(0.9), lineWidth: 1).opacity(open))
            .background(arch.fill(Palette.doorLight.opacity(0.22)).blur(radius: 22).opacity(open))
            .frame(width: 58, height: 142)
            RoleText(text: d.label, role: .doorLabel, color: Palette.pearlDim)
                .fixedSize()
        }
        .contentShape(Rectangle())
    }

    /// `.door.lit .frame::after`: .55, breathing to .3 every 3.6 s.
    private var spill: Double {
        access.reduceMotion ? 0.55 : Transition.loop(start: item.at, t: t, period: Tempo.spill, rest: 0.55, peak: 0.3)
    }

    private func choose(_ i: Int) {
        let ref = ButtonRef(item: item.id, index: i)
        guard let p = stage.prompts.last(where: { $0.buttons.contains(ref) }) else { return }
        stage.answer(p.id, .index(p.buttons.firstIndex(of: ref) ?? i))
    }
}
