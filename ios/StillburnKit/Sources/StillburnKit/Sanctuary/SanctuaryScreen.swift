import SwiftUI

/// III · Sanctuary. Two gestures: wipe the dust, then hold the seal to keep the
/// one vow. Smoke rises as a consequence; nothing here is tapped to "light".
///
/// Anything that must outlive a change of screen (the cleared dust, an unsealed
/// draft, words typed for tonight) lives in the store, not in view state.
public struct SanctuaryScreen: View {
    let store: AppStore

    enum Phase { case dust, noVow, draft, ready, kept }

    enum Editor: String, Identifiable {
        case vow, tonight
        var id: String { rawValue }
    }

    @State private var dustAmount: Double
    @State private var dustEpoch = 0
    @State private var flipped: Bool
    @State private var editor: Editor?
    @State private var holding = false
    @State private var holdStart = Date()
    /// The finger slid off the seal; ignore the rest of this touch.
    @State private var slidOff = false
    /// Released after speaking; the recogniser is handing over its last words.
    @State private var settling = false
    @State private var nudge = false
    @State private var shortened = false
    @State private var askingVoice = false
    @State private var stampLanded: Bool
    @State private var grounding = false
    @State private var speech = SpeechListener()
    @State private var smoke = SmokeSystem()
    @GestureState private var touching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Height kept for everything that is not the card: the date line (36),
    /// the censer (26), the vow and its choices (146) and the seal (74).
    private static let chrome: CGFloat = 36 + 26 + 146 + 74

    /// Hold needed before a release counts as sealing.
    private static let sealHold: TimeInterval = 0.9
    /// Anything shorter is a stray touch and is ignored.
    private static let minHold: TimeInterval = 0.38

    public init(store: AppStore, startFlipped: Bool = false) {
        self.store = store
        _dustAmount = State(initialValue: store.dustAmount)
        _flipped = State(initialValue: startFlipped)
        _stampLanded = State(initialValue: store.keptTonight)
    }

    private var phase: Phase {
        if !store.dustCleared { return .dust }
        if store.keptTonight { return .kept }
        if store.hasVow { return .ready }
        return store.draft.isEmpty ? .noVow : .draft
    }

    private var cleared: Binding<Bool> {
        Binding(get: { store.dustCleared }, set: { if $0 { store.markDustCleared() } })
    }

    private var listening: Bool { speech.access == .granted }

    public var body: some View {
        GeometryReader { geo in
            // The Guardian is the screen: the card takes everything the words
            // and the seal do not strictly need, up to the full width.
            let cardH = min((geo.size.width - 32) / 0.75, max(248, geo.size.height - Self.chrome))
            let card = CGSize(width: cardH * 0.75, height: cardH)
            VStack(spacing: 0) {
                MetaRow(left: stillburnDateLine(store.clock()), right: store.guardian.signsLabel)
                    .frame(height: 36)
                shrine(card: card)
                vowArea
                sealRow
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear {
            if store.keptTonight { smoke.rise(for: 9, sparks: false) }
        }
        .onDisappear { speech.cancel() }
        .onChange(of: store.revision) { _, _ in resync() }
        .onChange(of: touching) { _, now in
            // A touch the system took away (an alert, a call) never reports an end.
            if !now { DispatchQueue.main.async { slidOff = false; if holding { abandonHold() } } }
        }
        .sheet(item: $editor) { which in
            WordsEditor(title: which == .vow ? "Your vow" : "Tonight",
                        prompt: which == .vow ? "One sentence, in your own words" : "How did it go today?",
                        limit: which == .vow ? AppStore.vowLimit : AppStore.spokenLimit,
                        initial: which == .vow ? store.draft : store.spokenDraft,
                        onDone: { text in editor = nil; accept(text, from: which) },
                        onCancel: { editor = nil })
        }
        .groundingCover(isPresented: $grounding)
    }

    /// The day turned, or the app came forward: let the dust settle again and
    /// drop anything that belonged to last night.
    private func resync() {
        if !store.dustCleared {
            dustAmount = store.dustAmount
            dustEpoch += 1
            flipped = false
        }
        stampLanded = store.keptTonight
        if !store.keptTonight { smoke.stop() }
    }

    // MARK: Card, censer, smoke

    private func shrine(card: CGSize) -> some View {
        VStack(spacing: 4) {
            ShrineCard(guardian: store.guardian, index: GuardianLibrary.shared.index(of: store.guardian), size: card,
                       dustAmount: dustAmount, dustEpoch: dustEpoch, cleared: cleared, flipped: $flipped,
                       vow: store.vow, lastSpoken: store.lastSpoken) {
                store.releaseVow()
                stampLanded = false
                smoke.stop()
                flipped = false
            }
            Censer().stroke(Palette.ivory.opacity(0.62), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .frame(width: 54, height: 22)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .bottom) {
            // Smoke would drift across the words on the back of the card.
            SmokeView(system: smoke).frame(width: card.width + 78, height: card.height + 90)
                .opacity(flipped ? 0 : 1)
                .animation(.easeInOut(duration: 0.5), value: flipped)
                .accessibilityHidden(true)
        }
    }

    // MARK: Vow

    private var vowArea: some View {
        VStack(spacing: 0) {
            if askingVoice {
                voicePrompt
            } else {
                Text(label).metaStyle(9.5, color: Palette.pearl.opacity(0.7)).frame(height: 14).padding(.top, 8)
                Text(mainLine)
                    .font(SBFont.display(quiet ? 17 : 19, italic: true))
                    .foregroundStyle(Palette.paper.opacity(quiet ? 0.74 : 0.94))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .opacity(phase == .dust ? 0.5 : 1)
                    .padding(.top, 5)
                    .onTapGesture { if phase == .draft { editor = .vow } }
                    .accessibilityAddTraits(phase == .draft ? .isButton : [])
                    .accessibilityHint(phase == .draft ? "Changes the words" : "")
                if !subLine.isEmpty {
                    Text(subLine).font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.7))
                        .multilineTextAlignment(.center).lineLimit(3).padding(.top, 6)
                }
                if !holding && !settling { choices }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var choices: some View {
        switch phase {
        case .noVow:
            VStack(spacing: 0) {
                ForEach(store.guardian.sampleVows, id: \.self) { suggestion in
                    Button { propose(suggestion) } label: {
                        Text(suggestion).font(SBFont.display(15.5, italic: true))
                            .foregroundStyle(Palette.paper.opacity(0.74))
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, minHeight: 28).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 22) {
                    textLink("Write it instead") { editor = .vow }
                    if speech.access == .unknown { textLink("Speak it instead") { askingVoice = true } }
                }
            }
            .padding(.top, 4)
        case .ready:
            HStack(spacing: 22) {
                textLink(store.spokenDraft.isEmpty ? "Add a few words" : "Change the words") { editor = .tonight }
                if speech.access == .unknown { textLink("Speak them instead") { askingVoice = true } }
            }
            .padding(.top, 2)
        default:
            EmptyView()
        }
    }

    private func textLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(SBFont.display(15, italic: true))
                .foregroundStyle(Palette.pearl.opacity(0.82))
                .frame(minHeight: 34).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Shown only when the user asks to speak. The system's own prompts follow
    /// "Allow listening"; nothing is asked for before this.
    private var voicePrompt: some View {
        VStack(spacing: 0) {
            Text("Speak instead of writing").metaStyle(9.5, color: Palette.pearl.opacity(0.7)).frame(height: 14).padding(.top, 8)
            Text("While you hold the seal, your voice becomes words on this phone. Nothing is recorded and nothing leaves it.")
                .font(SBFont.body(12.5)).lineSpacing(4).foregroundStyle(Palette.paper.opacity(0.78))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            HStack(spacing: 30) {
                Button { askingVoice = false; speech.requestAccess() } label: {
                    Text("Allow listening").font(SBFont.display(17)).foregroundStyle(Palette.paper)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                Button { askingVoice = false } label: {
                    Text("Not now").font(SBFont.display(15, italic: true)).foregroundStyle(Palette.pearl.opacity(0.75))
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private var quiet: Bool { phase == .noVow || (phase == .dust && !store.hasVow) }

    private var label: String {
        switch phase {
        case .dust: return store.hasVow ? "Clear the dust" : ""
        case .noVow: return "No vow yet"
        case .draft: return shortened ? "Shortened to fit · tap to change" : "Unsealed · tap the words to change them"
        case .ready: return "Your vow"
        case .kept: return store.isEvening ? "Kept tonight" : "Kept today"
        }
    }

    private var heardLine: String { speech.transcript.isEmpty ? "Listening…" : speech.transcript }

    private var mainLine: String {
        switch phase {
        case .dust: return store.hasVow ? "“\(store.vow)”" : "Clear the dust"
        case .noVow:
            guard listening else { return "Choose a vow, or write your own" }
            return holding || settling ? heardLine : "Hold the seal and speak your vow"
        case .draft: return "“\(store.draft)”"
        case .ready, .kept: return "“\(store.vow)”"
        }
    }

    private var subLine: String {
        switch phase {
        case .draft:
            return nudge ? "Keep holding a little longer" : "Hold the seal to bind it"
        case .ready:
            if listening && (holding || settling) { return heardLine }
            if nudge { return "Keep holding a little longer" }
            if !store.spokenDraft.isEmpty { return store.spokenDraft }
            return listening ? "Hold the seal and say how it went today" : "Hold the seal to keep it"
        case .kept: return store.spokenTonight
        default: return ""
        }
    }

    /// Take words the user picked, typed or spoke as the vow to be sealed.
    private func propose(_ text: String) {
        let fitted = AppStore.fitVow(text)
        guard !fitted.text.isEmpty else { return }
        if SafetyCheck.flags(text) { grounding = true; return }
        shortened = fitted.shortened
        store.draft = fitted.text
    }

    private func accept(_ text: String, from which: Editor) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch which {
        case .vow:
            if words.isEmpty { store.draft = "" } else { propose(words) }
        case .tonight:
            if SafetyCheck.flags(words) { grounding = true; return }
            store.spokenDraft = String(words.prefix(AppStore.spokenLimit))
        }
    }

    // MARK: Seal

    /// A hold of `sealHold` commits in these phases, so they show its progress.
    private var seals: Bool { phase == .draft || phase == .ready }

    private var sealRow: some View {
        let off = phase == .dust || phase == .kept
        return ZStack {
            ZStack {
                if holding && !reduceMotion {
                    Ripple(delay: 0)
                    Ripple(delay: 0.8)
                }
                Circle().fill(Palette.cinnabar.opacity(holding ? 0.16 : 0))
                Circle().stroke(Palette.cinnabar.opacity(seals ? 0.55 : 1), lineWidth: 1.5)
                if seals {
                    Circle().trim(from: 0, to: holding ? 1 : 0)
                        .stroke(Palette.cinnabar, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(holding ? .linear(duration: Self.sealHold) : .easeOut(duration: 0.2), value: holding)
                }
                if phase != .kept {
                    Text(store.guardian.bijaDevanagari).font(SBFont.deva(21)).foregroundStyle(Palette.cinnabar.opacity(0.8)).offset(y: 1)
                }
            }
            .frame(width: 62, height: 62)
            .scaleEffect(holding ? 0.93 : 1)
            .opacity(off ? 0.3 : 1)
            .animation(.easeOut(duration: 0.25), value: holding)

            if phase == .kept {
                // The seal, pressed: it lands inside the ring it was held in.
                Text(store.guardian.bijaDevanagari)
                    .font(SBFont.deva(18))
                    .foregroundStyle(Palette.paper)
                    .frame(width: 40, height: 40)
                    .background(Palette.cinnabarDeep, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .rotationEffect(.degrees(-7))
                    .scaleEffect(stampLanded ? 1 : 1.9)
                    .opacity(stampLanded ? 1 : 0)
            }
        }
        .frame(width: 62, height: 62)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                guard !slidOff else { return }
                if !holding {
                    press()
                } else if hypot(value.location.x - 31, value.location.y - 31) > 74 {
                    slidOff = true
                    abandonHold()
                }
            }
            .onEnded { _ in
                if slidOff { slidOff = false } else { release() }
            })
        .accessibilityElement()
        .accessibilityLabel(sealLabel)
        .accessibilityHint(sealHint)
        .accessibilityAddTraits(off ? [] : .isButton)
        .accessibilityAction { sealWithoutHolding() }
        .frame(maxWidth: .infinity)
        .frame(height: 74, alignment: .top)
    }

    private var sealLabel: String {
        switch phase {
        case .dust: return "Seal"
        case .noVow: return "Seal"
        case .draft: return "Seal your vow"
        case .ready: return "Keep your vow"
        case .kept: return store.isEvening ? "Vow kept tonight" : "Vow kept today"
        }
    }

    private var sealHint: String {
        switch phase {
        case .dust: return "Clear the dust first"
        case .noVow: return "Opens a field to write your vow"
        case .draft: return "Binds the vow"
        case .ready: return "Keeps the vow for tonight"
        case .kept: return ""
        }
    }

    private func press() {
        guard phase != .dust, phase != .kept, !askingVoice, !settling else { return }
        holding = true
        holdStart = Date()
        nudge = false
        Haptics.tap()
        if phase != .draft, listening { speech.start() }
    }

    /// The touch ended somewhere other than a deliberate release.
    private func abandonHold() {
        holding = false
        speech.cancel()
    }

    private func release() {
        guard holding else { return }
        let was = phase
        let held = Date().timeIntervalSince(holdStart)
        holding = false
        guard held >= Self.minHold else {
            speech.cancel()
            if seals { askToHoldLonger() }
            return
        }

        switch was {
        case .noVow:
            settling = true
            speech.finish { heard in
                settling = false
                if heard.isEmpty { editor = .vow } else { propose(heard) }
            }
        case .draft:
            speech.cancel()
            guard held >= Self.sealHold else { return askToHoldLonger() }
            store.sealVow(store.draft)
            land()
        case .ready:
            guard held >= Self.sealHold else {
                speech.cancel()
                return askToHoldLonger()
            }
            settling = true
            speech.finish { heard in
                settling = false
                keep(saying: heard.isEmpty ? store.spokenDraft : heard)
            }
        default:
            speech.cancel()
        }
    }

    private func keep(saying words: String) {
        if SafetyCheck.flags(words) { grounding = true; return }
        store.keepVow(spoken: words)
        land()
    }

    /// The same outcomes for someone who cannot press and hold.
    private func sealWithoutHolding() {
        switch phase {
        case .noVow: editor = .vow
        case .draft:
            store.sealVow(store.draft)
            land()
        case .ready: keep(saying: store.spokenDraft)
        default: break
        }
    }

    private func askToHoldLonger() {
        nudge = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { nudge = false }
    }

    private func land() {
        Haptics.seal()
        nudge = false
        stampLanded = false
        withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .timingCurve(0.2, 0.9, 0.3, 1, duration: 0.7)) { stampLanded = true }
        smoke.rise(for: 26, sparks: !reduceMotion)
    }
}

private struct Ripple: View {
    let delay: Double
    @State private var out = false

    var body: some View {
        Circle().stroke(Palette.cinnabar, lineWidth: 1)
            .scaleEffect(out ? 2.3 : 1)
            .opacity(out ? 0 : 0.7)
            .onAppear {
                withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false).delay(delay)) { out = true }
            }
    }
}

/// A small sheet for writing: the vow (one sentence) or tonight's words. Text
/// is written here rather than in the screen so the keyboard never has to push
/// the card and the seal around.
private struct WordsEditor: View {
    let title: String
    let prompt: String
    let limit: Int
    let onDone: (String) -> Void
    let onCancel: () -> Void

    @State private var text: String
    @FocusState private var focused: Bool

    init(title: String, prompt: String, limit: Int, initial: String,
         onDone: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.title = title
        self.prompt = prompt
        self.limit = limit
        self.onDone = onDone
        self.onCancel = onCancel
        _text = State(initialValue: initial)
    }

    private var left: Int { limit - text.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(action: onCancel) {
                    Text("Cancel").font(SBFont.display(17, italic: true)).foregroundStyle(Palette.pearl.opacity(0.75))
                        .frame(minWidth: 56, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                Spacer()
                Text(title).metaStyle(9.5, color: Palette.pearl.opacity(0.7))
                Spacer()
                Button { onDone(text) } label: {
                    Text("Done").font(SBFont.display(18)).foregroundStyle(Palette.paper)
                        .frame(minWidth: 56, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)

            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Palette.paper.opacity(0.4)), axis: .vertical)
                .lineLimit(2...6)
                .font(SBFont.display(21, italic: true))
                .foregroundStyle(Palette.paper)
                .textFieldStyle(.plain)
                .tint(Palette.pearl)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { onDone(text) }
                .padding(.top, 18)
                .onChange(of: text) { _, now in
                    // Return finishes; a vow is one sentence, not a paragraph.
                    if now.contains(where: \.isNewline) {
                        text = String(now.filter { !$0.isNewline }.prefix(limit))
                        onDone(text)
                    } else if now.count > limit {
                        text = String(now.prefix(limit))
                    }
                }
            Rectangle().fill(Palette.pearl.opacity(0.3)).frame(height: 1).padding(.top, 10)
            Text(left <= 20 ? "\(left) left" : " ").metaStyle(9, color: Palette.pearl.opacity(0.7))
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 8)
                .accessibilityHidden(left > 20)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.urushiRaised.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onAppear { focused = true }
    }
}

extension View {
    /// The grounding view takes the whole screen and is left only by its own
    /// "Return": it must not be flicked away by accident.
    @ViewBuilder func groundingCover(isPresented: Binding<Bool>) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented) {
            // Paper is light: without this the clock and battery would be white on it.
            GroundingView { isPresented.wrappedValue = false }.preferredColorScheme(.light)
        }
        #else
        sheet(isPresented: isPresented) {
            GroundingView { isPresented.wrappedValue = false }.interactiveDismissDisabled()
        }
        #endif
    }
}

/// The grounding view: calm paper, a breath, and where to reach a person.
/// Shown when words the user wrote or spoke match the on-device safety list.
public struct GroundingView: View {
    let onClose: () -> Void

    public init(onClose: @escaping () -> Void) { self.onClose = onClose }

    public var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("Pause here").font(SBFont.display(30)).foregroundStyle(Palette.ink)
            Text("Breathe in for four. Hold for four. Out for six.\nYou do not have to carry this alone tonight.")
                .font(SBFont.body(14)).lineSpacing(6).multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink.opacity(0.78))
            VStack(spacing: 4) {
                Text("In the United States").metaStyle(9, color: Palette.ink.opacity(0.62))
                HStack(spacing: 14) {
                    reach("Call 988", "tel:988")
                    reach("Text 988", "sms:988")
                }
                Text("Suicide & Crisis Lifeline, any hour").font(SBFont.body(12.5)).foregroundStyle(Palette.ink.opacity(0.7))
                reach("Text HOME to 741741", "sms:741741&body=HOME").padding(.top, 10)
                Text("Crisis Text Line").font(SBFont.body(12.5)).foregroundStyle(Palette.ink.opacity(0.7))
            }
            .padding(.top, 10)
            Spacer()
            Button(action: onClose) {
                Text("Return").font(SBFont.display(18, italic: true)).foregroundStyle(Palette.ink.opacity(0.78))
                    .frame(minWidth: 88, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.paper.ignoresSafeArea())
    }

    /// A way to reach a person, as something that can be pressed.
    @ViewBuilder private func reach(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                Text(title).font(SBFont.display(21)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 46)
                    .overlay(Capsule().stroke(Palette.ink.opacity(0.45), lineWidth: 1))
                    .contentShape(Capsule())
            }
        }
    }
}
