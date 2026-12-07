import SwiftUI

/// First run: birth date -> one question -> wipe the dust to reveal the
/// Guardian -> read the mirror -> the offer.
public struct OnboardingFlow: View {
    let store: AppStore

    enum Step { case birth, question, reveal, paywall }
    @State private var step: Step

    init(store: AppStore, start: Step = .birth) {
        self.store = store
        _step = State(initialValue: start)
    }

    public init(store: AppStore) {
        self.init(store: store, start: .birth)
    }

    /// Opens on the offer, for snapshots and previews.
    public static func offer(store: AppStore) -> OnboardingFlow { OnboardingFlow(store: store, start: .paywall) }

    /// Opens on the reveal, for snapshots and previews.
    public static func reveal(store: AppStore) -> OnboardingFlow { OnboardingFlow(store: store, start: .reveal) }

    public var body: some View {
        Group {
            switch step {
            case .birth: BirthStep(store: store) { step = .question }
            case .question: QuestionStep(store: store) { step = .reveal }
            case .reveal: RevealStep(store: store) { step = .paywall }
            case .paywall: PaywallStep(store: store)
            }
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.6), value: step)
    }
}

private struct BirthStep: View {
    let store: AppStore
    let next: () -> Void
    @State private var date = CivilDate(year: 1998, month: 3, day: 15).date(in: .current)

    private var range: ClosedRange<Date> {
        CivilDate(year: 1930, month: 1, day: 1).date(in: .current)...CivilDate(year: 2015, month: 12, day: 31).date(in: .current)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MetaRow(left: "Stillburn", right: "1 / 3").padding(.horizontal, -32)
            Spacer()
            Text("The day you arrived").metaStyle()
            Text("When were you born?").font(SBFont.display(32)).foregroundStyle(Palette.paper).padding(.top, 16)
                .minimumScaleFactor(0.8).lineLimit(1)
            Text("Your birth date gives you a sign among the moon’s twenty-seven mansions, and one of eight Guardians. Nothing else is asked of it.")
                .font(SBFont.body(13)).lineSpacing(7).foregroundStyle(Palette.paper.opacity(0.78)).padding(.top, 16)
                .fixedSize(horizontal: false, vertical: true)
            picker.padding(.top, 22)
            Spacer()
            HStack {
                Spacer()
                QuietLink("Continue") {
                    store.setBirth(CivilDate(date))
                    next()
                }
                Spacer()
            }
            .padding(.bottom, 56)
        }
        .padding(.horizontal, 32)
    }

    @ViewBuilder private var picker: some View {
        #if os(iOS)
        DatePicker("", selection: $date, in: range, displayedComponents: .date)
            .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
        #else
        DatePicker("", selection: $date, in: range, displayedComponents: .date).labelsHidden()
        #endif
    }
}

private struct QuestionStep: View {
    let store: AppStore
    let next: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MetaRow(left: "Stillburn", right: "2 / 3").padding(.horizontal, -32)
            Spacer()
            Text("One question").metaStyle()
            Text("What has hold of you right now?").font(SBFont.display(32)).foregroundStyle(Palette.paper).padding(.top, 16)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(Held.allCases, id: \.self) { held in
                    Rectangle().fill(Palette.paper.opacity(0.09)).frame(height: 1)
                    Button {
                        store.setHeld(held)
                        next()
                    } label: {
                        Text(held.line).font(SBFont.display(21)).foregroundStyle(Palette.paper.opacity(0.88))
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 20).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Rectangle().fill(Palette.paper.opacity(0.09)).frame(height: 1)
            }
            .padding(.top, 28)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
    }
}

private struct RevealStep: View {
    let store: AppStore
    let next: () -> Void
    @State private var cleared = false
    @State private var flipped = false
    @State private var hasRead = false

    var body: some View {
        GeometryReader { geo in
            let cardH = min(416, max(260, geo.size.height - 44 - 48 - 130))
            VStack(spacing: 0) {
                MetaRow(left: "Stillburn", right: "3 / 3")
                Spacer(minLength: 0)
                ShrineCard(guardian: store.guardian, index: GuardianLibrary.shared.index(of: store.guardian),
                           size: CGSize(width: cardH * 0.75, height: cardH), dustAmount: 0.92, cleared: $cleared, flipped: $flipped)
                Text(hint).font(SBFont.display(16.5, italic: true)).foregroundStyle(Palette.paper.opacity(0.74))
                    .frame(height: 22).padding(.top, 26)
                Spacer(minLength: 0)
                QuietLink("Continue") {
                    // The card was just cleaned here; the Sanctuary should not ask again tonight.
                    store.markDustCleared()
                    next()
                }
                .opacity(hasRead ? 1 : 0)
                .disabled(!hasRead)
                .accessibilityHidden(!hasRead)
                .padding(.bottom, min(56, geo.size.height * 0.05))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onChange(of: flipped) { _, now in if now { withAnimation { hasRead = true } } }
    }

    private var hint: String {
        if !cleared { return "Wipe the dust away" }
        return hasRead ? "" : "Turn the card"
    }
}

/// The offer. Purchasing is not wired yet: this is the layout only, and the
/// button simply enters the app. RevenueCat goes here, and with it the real
/// prices, Restore, and the Terms and Privacy pages.
private struct PaywallStep: View {
    let store: AppStore
    @State private var yearly = true

    private let offers: [(String, String, String)] = [
        ("I", "The Compass", "Your sign in the old sky, and each day read for it."),
        ("II", "The Ward", "Write what clings to you. Hold it to the flame."),
        ("III", "The Sanctuary", "One vow, kept each evening with your Guardian.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer(minLength: 0)
            Text("\(store.mansion.name) · \(store.guardian.name)").metaStyle()
                .lineLimit(1).minimumScaleFactor(0.7)
            Text("Keep what you have found").font(SBFont.display(32)).foregroundStyle(Palette.paper)
                .lineLimit(1).minimumScaleFactor(0.75)
            VStack(spacing: 0) {
                ForEach(offers, id: \.0) { offer in
                    Rectangle().fill(Palette.paper.opacity(0.08)).frame(height: 1)
                    HStack(alignment: .top, spacing: 16) {
                        Text(offer.0).font(SBFont.display(17)).foregroundStyle(Palette.pearl).frame(width: 22, alignment: .leading)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(offer.1).font(SBFont.display(19)).foregroundStyle(Palette.paper)
                            Text(offer.2).font(SBFont.body(12.5)).lineSpacing(3).foregroundStyle(Palette.paper.opacity(0.72))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)
                }
            }
            HStack(spacing: 10) {
                plan("Yearly", "$49.99", "a year", "3 days free first", selected: yearly) { yearly = true }
                plan("Weekly", "$6.99", "a week", "No free trial", selected: !yearly) { yearly = false }
            }
            Button { store.finishOnboarding() } label: {
                Text(yearly ? "Begin 3-day trial" : "Subscribe")
                    .font(SBFont.display(19)).foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Palette.paper, in: Capsule())
            }
            .buttonStyle(.plain)
            Text(yearly ? "3 days free, then $49.99 a year. Cancel anytime."
                        : "$6.99 a week, starting today. Cancel anytime.")
                .font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.78))
                .frame(maxWidth: .infinity)
            HStack(spacing: 0) {
                // Wired together with purchasing.
                legal("Restore") {}
                legal("Terms") {}
                legal("Privacy") {}
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 10)
    }

    private func legal(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).metaStyle(9.5, color: Palette.paper.opacity(0.62))
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func plan(_ name: String, _ price: String, _ period: String, _ note: String,
                      selected: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).metaStyle(9.5, color: Palette.pearl.opacity(0.75))
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(price).font(SBFont.display(26)).foregroundStyle(Palette.paper)
                    Text(period).font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.78))
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Text(note).font(SBFont.body(11.5)).foregroundStyle(Palette.paper.opacity(0.72))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Palette.pearl.opacity(selected ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.pearl.opacity(selected ? 0.8 : 0.22), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
