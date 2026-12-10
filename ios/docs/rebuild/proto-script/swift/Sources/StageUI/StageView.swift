import SwiftUI
import Flow

// Views are pure functions of (stage, stage time). Live: a TimelineView supplies the time.
// Snapshots: the time is fixed in the environment, so a render at t is the same every run.

// No @Entry: SwiftUI's macros (Entry, Preview, Previewable) need Xcode's SwiftUIMacros plugin.
private struct FixedStageTimeKey: EnvironmentKey { static let defaultValue: Double? = nil }
public extension EnvironmentValues {
    var fixedStageTime: Double? {
        get { self[FixedStageTimeKey.self] }
        set { self[FixedStageTimeKey.self] = newValue }
    }
}

enum Look {
    static let night = Color(red: 11 / 255, green: 12 / 255, blue: 14 / 255)
    static let pearl = Color(red: 234 / 255, green: 230 / 255, blue: 221 / 255)
    static func ease(_ x: Double) -> Double { let k = min(1, max(0, x)); return 1 - pow(1 - k, 3) }
}

public struct StageView: View {
    let stage: Stage
    @Environment(\.fixedStageTime) private var fixed
    public init(stage: Stage) { self.stage = stage }

    public var body: some View {
        ZStack {
            Look.night.ignoresSafeArea()
            if let fixed {
                screens(at: fixed)
            } else {
                TimelineView(.animation) { _ in screens(at: stage.clock.now) }
            }
        }
    }

    @ViewBuilder private func screens(at t: Double) -> some View {
        ZStack {
            ForEach(stage.screens) { s in
                ScreenView(stage: stage, screen: s, t: t)
                    .opacity(s.leftAt.map { 1 - Look.ease((t - $0) / 560) } ?? Look.ease((t - s.enteredAt) / 900))
            }
        }
    }
}

struct ScreenView: View {
    let stage: Stage
    let screen: Screen
    let t: Double

    var body: some View {
        VStack(spacing: 22) {
            if screen.kind == .top { Spacer().frame(height: 60) } else { Spacer() }
            ForEach(screen.items.filter { if case .hint = $0.content { return false }; if case .corner = $0.content { return false }; return true }) { item in
                ItemView(stage: stage, item: item, t: t)
                    .opacity(item.fade.map { 1 - (t - $0.at) / $0.ms } ?? 1)
            }
            Spacer()
            ForEach(screen.items.filter { if case .hint = $0.content { return true }; return false }) { item in
                if case .hint(let text) = item.content {
                    Text(text.uppercased()).font(.system(size: 10, design: .monospaced)).tracking(2)
                        .foregroundStyle(Look.pearl.opacity(0.5 * Look.ease((t - (item.showAt ?? .infinity)) / 900)))
                }
            }
            Spacer().frame(height: 40)
        }
        .padding(.horizontal, 28)
        .overlay(alignment: .topTrailing) {
            if screen.items.contains(where: { $0.content == .corner }) {
                Text("Privacy & help").font(.system(size: 11)).foregroundStyle(Look.pearl.opacity(0.4)).padding(.top, 70).padding(.trailing, 22)
            }
        }
    }
}

struct ItemView: View {
    let stage: Stage
    let item: Item
    let t: Double

    private var on: Double { item.flags[.on].map { Look.ease((t - $0) / 700) } ?? 0 }

    var body: some View {
        switch item.content {
        case .line(let style, let sentences):
            sentences.indices.reduce(Text("")) { acc, i in
                let k = Look.ease((t - (i < item.revealAt.count ? item.revealAt[i] : .infinity)) / 1200)
                return acc + Text(sentences[i] + " ").foregroundStyle(Look.pearl.opacity(k))
            }
            .font(.system(size: style.contains("small") ? 23 : 28, weight: .light, design: .serif))
            .multilineTextAlignment(.center)
        case .meta(let text):
            Text(text.uppercased()).font(.system(size: 10, design: .monospaced)).tracking(2.4).foregroundStyle(Look.pearl.opacity(0.66))
        case .note(let text, let plain):
            Text(text).font(.system(size: 12.5)).foregroundStyle(Look.pearl.opacity(plain ? 0.66 : 0.4)).opacity(on)
        case .doors(let doors):
            HStack(spacing: 16) {
                ForEach(doors, id: \.key) { d in
                    Button { answer(d.key) } label: {
                        VStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 30).strokeBorder(Look.pearl.opacity(item.picked == d.key ? 0.9 : 0.35), lineWidth: 1)
                                .background(RoundedRectangle(cornerRadius: 30).fill(Look.pearl.opacity(d.lit ? 0.10 : 0)))
                                .frame(width: 58, height: 92)
                            Text(d.label.uppercased()).font(.system(size: 10, design: .monospaced)).tracking(2).foregroundStyle(Look.pearl.opacity(0.66))
                        }
                    }
                    .buttonStyle(.plain)
                    .opacity(item.picked == nil || item.picked == d.key ? 1 : 0.12)
                }
            }
            .opacity(on)
        case .cards(let cards):
            VStack(spacing: 10) {
                ForEach(cards.filter { !item.hidden.contains($0.key) }, id: \.key) { c in
                    Button { answer(c.key) } label: {
                        Text(c.label).font(.system(size: 19, design: .serif)).foregroundStyle(Look.pearl)
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Look.pearl.opacity(item.picked == c.key ? 0.7 : 0.16)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .opacity(on)
        case .hint, .corner:
            EmptyView()
        }
    }

    /// Live: the view answers the pending choose() prompt for this element.
    private func answer(_ value: String) {
        guard let p = stage.prompts.first(where: { if case .choose(let id, _) = $0.ask { return id == item.id }; return false }) else { return }
        stage.answer(p.id, .value(value))
    }
}
