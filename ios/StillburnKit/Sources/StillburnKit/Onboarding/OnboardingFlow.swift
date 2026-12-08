import SwiftUI

/// First run: birth date -> one question -> wipe the dust to reveal the
/// Guardian -> read the mirror. All of it is free; the offer comes after.
public struct OnboardingFlow: View {
    let store: AppStore

    enum Step { case birth, question, reveal }
    @State private var step: Step

    init(store: AppStore, start: Step = .birth) {
        self.store = store
        _step = State(initialValue: start)
    }

    public init(store: AppStore) {
        self.init(store: store, start: .birth)
    }

    /// Opens on the reveal, for snapshots and previews.
    public static func reveal(store: AppStore) -> OnboardingFlow { OnboardingFlow(store: store, start: .reveal) }

    public var body: some View {
        Group {
            switch step {
            case .birth: BirthStep(store: store) { step = .question }
            case .question: QuestionStep(store: store) { step = .reveal }
            case .reveal: RevealStep(store: store) { store.finishOnboarding() }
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
