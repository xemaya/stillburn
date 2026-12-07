import SwiftUI

/// III · Sanctuary. Why someone turns to this page: to be with their Guardian
/// for a moment, read the one sentence they promised themselves, and close the
/// day by holding the seal. So the page holds exactly that: the Guardian, the
/// vow, one quiet line saying where things stand, and the seal.
///
/// Dust is not part of the nightly ritual. It settles only when the page has
/// been left for days, and a wipe sets it right. Smoke rises as a consequence;
/// nothing here is tapped to "light".
///
/// Anything that must outlive a change of screen (the cleared dust, an unsealed
/// draft, words typed for tonight) lives in the store, not in view state.
public struct SanctuaryScreen: View {
    let store: AppStore

    enum Phase { case dust, noVow, draft, ready, kept }

    @State private var dustAmount: Double
    @State private var dustEpoch = 0
    @State private var flipped: Bool
    /// The sheet for writing the vow, or rewording the one already sealed.
    @State private var writing = false
    @State private var holding = false
    @State private var holdStart = Date()
    /// The finger slid off the seal; ignore the rest of this touch.
    @State private var slidOff = false
    /// Released after speaking; the recogniser is handing over its last words.
    @State private var settling = false
    @State private var nudge = false
    /// A finger is on the seal after tonight's keeping: it gives, but does nothing more.
    @State private var restingPress = false
    @State private var shortened = false
    @State private var askingVoice = false
    @State private var stampLanded: Bool
    @State private var grounding = false
    @State private var speech = SpeechListener()
    @State private var smoke = SmokeSystem()
    @GestureState private var touching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Height kept under the card for the vow and the seal. Everything else
    /// is the Guardian's.
    private static let below: CGFloat = 175
    /// A censer stands at each lower corner of the card, clear of the name.
    private static let censerWidth: CGFloat = 50
    private static let censerInset: CGFloat = 9
    /// How far the censers' feet come down past the card's edge.
    private static let censerHang: CGFloat = 6
    /// Smoke may drift this far past the card's sides.
    private static let smokeMargin: CGFloat = 40
    /// Incense burns on for as long as anyone is likely to stay on the page.
    private static let burnTime: TimeInterval = 180
    private static let sealRowHeight: CGFloat = 68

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
            // The Guardian is the page: the plate takes two thirds of the
            // screen and nearly its whole width; nothing sits above it.
            let cardH = max(248, min(geo.size.height - Self.below, (geo.size.width - 16) / 0.6))
            let card = CGSize(width: min(geo.size.width - 16, cardH * 0.75), height: cardH)
            // What is left for the words once the seal has its row. It is
            // fixed, so long words can never push the Guardian up under the
            // status bar.
            let wordsH = max(40, geo.size.height - cardH - Self.sealRowHeight)
            VStack(spacing: 0) {
                shrine(card: card)
                if askingVoice {
                    voicePrompt.padding(.horizontal, 30)
                        .frame(maxWidth: .infinity)
                        .frame(height: wordsH + Self.sealRowHeight, alignment: .top)
                } else {
                    vowArea.frame(height: wordsH, alignment: .top)
                    sealRow
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .onAppear {
            store.visitSanctuary()
            if store.keptTonight { smoke.rise(for: Self.burnTime, sparks: false) }
        }
        .onDisappear { speech.cancel() }
        .onChange(of: store.revision) { _, _ in resync() }
        .onChange(of: touching) { _, now in
            // A touch the system took away (an alert, a call) never reports an end.
            if !now { DispatchQueue.main.async { slidOff = false; restingPress = false; if holding { abandonHold() } } }
        }
        .sheet(isPresented: $writing) {
            WordsEditor(title: "Your vow", prompt: "One sentence, in your own words", limit: AppStore.vowLimit,
                        initial: store.hasVow ? store.vow : store.draft,
                        onDone: { text in writing = false; accept(text) },
                        onCancel: { writing = false })
        }
        .groundingCover(isPresented: $grounding)
    }

    /// The day turned, or the app came forward: after days away the dust has
    /// settled, and anything that belonged to last night is dropped.
    private func resync() {
        if !store.dustCleared {
            dustAmount = store.dustAmount
            dustEpoch += 1
            flipped = false
        }
        store.visitSanctuary()
        stampLanded = store.keptTonight
        if !store.keptTonight { smoke.stop() }
    }

    // MARK: Card, censers, smoke

    private func shrine(card: CGSize) -> some View {
        let lit = store.keptTonight || holding
        // The tips of the two sticks, in the smoke's own coordinates.
        let tipY = card.height + Self.censerHang - Self.censerWidth / ShrineArt.censerAspect + 1
        let tipX = Self.censerInset + Self.censerWidth / 2
        let tips = [CGPoint(x: Self.smokeMargin + tipX, y: tipY),
                    CGPoint(x: Self.smokeMargin + card.width - tipX, y: tipY)]
        return ShrineCard(guardian: store.guardian, index: GuardianLibrary.shared.index(of: store.guardian), size: card,
                          dustAmount: dustAmount, dustEpoch: dustEpoch, cleared: cleared, flipped: $flipped)
        .overlay(alignment: .bottom) {
            // Turning the card turns only the card: the censers stand where
            // they are, and the back keeps its lower corners free for them.
            ZStack(alignment: .bottom) {
                HStack(spacing: 0) {
                    CenserView(width: Self.censerWidth, lit: lit)
                    Spacer(minLength: 0)
                    CenserView(width: Self.censerWidth, lit: lit)
                }
                .padding(.horizontal, Self.censerInset)
                .frame(width: card.width)
                .offset(y: Self.censerHang)
                SmokeView(system: smoke, origins: tips)
                    .frame(width: card.width + Self.smokeMargin * 2, height: card.height)
            }
            .frame(width: card.width, height: card.height, alignment: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: Vow

    /// Under the card, in one voice: the vow in italic, and at most one
    /// quieter line saying where things stand or what the seal will do. If both
    /// do not fit, the vow stays. Nothing here moves when the card is turned.
    private var vowArea: some View {
        ViewThatFits(in: .vertical) {
            words(hint: true)
            words(hint: false)
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(.easeInOut(duration: 0.4), value: phase)
    }

    /// The seal is taking down spoken words right now.
    private var hearing: Bool { listening && (holding || settling) }

    /// The vow can be reworded at any time by touching it.
    private var vowIsEditable: Bool { phase == .draft || phase == .ready || phase == .kept }

    private func words(hint: Bool) -> some View {
        VStack(spacing: 0) {
            // With no vow yet, the suggestions speak for themselves; the line
            // appears only to show what is being heard.
            if !mainLine.isEmpty {
                Text(mainLine)
                    .font(SBFont.display(quiet ? 17 : 19, italic: true))
                    .foregroundStyle(Palette.paper.opacity(quiet ? 0.8 : 0.94))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(phase == .dust ? 0.5 : 1)
                    .contentTransition(.opacity)
                    .contentShape(Rectangle())
                    .onTapGesture { if vowIsEditable { writing = true } }
                    .accessibilityAddTraits(vowIsEditable ? .isButton : [])
                    .accessibilityHint(vowIsEditable ? "Changes the words" : "")
            }
            if hint, !subLine.isEmpty {
                quietText(subLine).contentTransition(.opacity)
            }
            if phase == .noVow, !hearing { choices.transition(.opacity) }
        }
        .padding(.top, 8)
    }

    private func quietText(_ text: String) -> some View { QuietLine(text) }

    /// With no vow yet: two the Guardian suggests, or the user's own.
    private var choices: some View {
        VStack(spacing: 0) {
            ForEach(store.guardian.sampleVows, id: \.self) { suggestion in
                Button { propose(suggestion) } label: {
                    Text(suggestion).font(SBFont.display(15.5, italic: true))
                        .foregroundStyle(Palette.paper.opacity(0.84))
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 26).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 18) {
                if listening { quietText("Hold the seal to say it") }
                textLink("Write your own") { writing = true }
                if speech.access == .unknown { textLink("Say it aloud") { askingVoice = true } }
            }
        }
        .padding(.top, 4)
    }

    private func textLink(_ title: String, action: @escaping () -> Void) -> some View {
        TextLink(title, action: action)
    }

    /// Shown only when the user asks to speak. The system's own prompts follow
    /// "Allow listening"; nothing is asked for before this.
    private var voicePrompt: some View {
        VStack(spacing: 0) {
            Text("Speak instead of writing").font(SBFont.display(19, italic: true)).foregroundStyle(Palette.paper.opacity(0.94))
                .padding(.top, 8)
            Text("While you hold the seal, your voice becomes words on this phone. Nothing is recorded and nothing leaves it.")
                .font(SBFont.display(16, italic: true)).lineSpacing(2).foregroundStyle(Palette.paper.opacity(0.84))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
            HStack(spacing: 30) {
                Button { askingVoice = false; speech.requestAccess() } label: {
                    Text("Allow listening").font(SBFont.display(17, italic: true)).foregroundStyle(Palette.paper)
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

    private var quiet: Bool { phase == .noVow }

    private var heardLine: String { speech.transcript.isEmpty ? "Listening…" : speech.transcript }

    /// The first line is always the user's own sentence: the vow, the one
    /// being drafted, or (with no vow yet) what the seal is hearing.
    private var mainLine: String {
        switch phase {
        case .dust: return store.hasVow ? "“\(store.vow)”" : ""
        case .noVow: return hearing ? heardLine : ""
        case .draft: return "“\(store.draft)”"
        case .ready, .kept: return "“\(store.vow)”"
        }
    }

    /// The second line says one thing: where things stand, or what the seal
    /// will do next.
    private var subLine: String {
        switch phase {
        case .dust: return "Wipe the dust away"
        case .noVow: return ""
        case .draft:
            if nudge { return "Keep holding a little longer" }
            return shortened ? "Shortened to fit. Hold the seal to make it yours" : "Hold the seal to make it yours"
        case .ready:
            if hearing { return heardLine }
            if nudge { return "Keep holding a little longer" }
            return listening ? "Hold the seal and say how today went" : "Hold the seal to keep your vow tonight"
        case .kept: return store.isEvening ? "Kept tonight. The seal rests until tomorrow" : "Kept today. The seal rests until tomorrow"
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

    /// Words came back from the writing sheet.
    private func accept(_ text: String) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard store.hasVow else {
            if words.isEmpty { store.draft = "" } else { propose(words) }
            return
        }
        // Rewording the sealed vow. Emptied on purpose, it is let go and the
        // page returns to choosing one.
        if words.isEmpty {
            store.releaseVow()
            stampLanded = false
            smoke.stop()
        } else if SafetyCheck.flags(words) {
            grounding = true
        } else {
            store.reviseVow(words)
        }
    }

    // MARK: Seal

    /// A hold of `sealHold` commits in these phases, so they show its progress.
    private var seals: Bool { phase == .draft || phase == .ready }

    private var sealRow: some View {
        let kept = phase == .kept
        let off = phase == .dust || kept
        return ZStack {
            if holding && !reduceMotion {
                Ripple(delay: 0)
                Ripple(delay: 0.8)
            }
            // The seal itself: carved cinnabar with the Guardian's syllable.
            // Kept, it has been pressed: it lands a little askew and stays.
            ZStack {
                if let seal = ShrineArt.seal {
                    Image(decorative: seal, scale: 1).resizable()
                } else {
                    Circle().fill(Palette.cinnabarDeep)
                }
                CentredGlyph(text: store.guardian.bijaDevanagari, size: 21, opacity: 0.92)
            }
            .frame(width: 56, height: 56)
            .shadow(color: .black.opacity(0.5), radius: 5, y: 3)
            .rotationEffect(.degrees(kept ? -7 : 0))
            .scaleEffect(kept ? (stampLanded ? (restingPress ? 0.93 : 1) : 1.7) : (holding ? 0.92 : 1))
            .opacity(kept ? (stampLanded ? 1 : 0) : (phase == .dust ? 0.35 : 1))
            .animation(.easeOut(duration: 0.25), value: holding)
            .animation(.easeOut(duration: 0.2), value: restingPress)

            if kept {
                // Pressed and done: the ring the hold drew stays closed.
                GiltRim(weight: 1.2, gap: 2.5)
                    .opacity(stampLanded ? 1 : 0)
            }
            if seals {
                Circle().trim(from: 0, to: holding ? 1 : 0)
                    .stroke(Palette.gilt, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(holding ? .linear(duration: Self.sealHold) : .easeOut(duration: 0.2), value: holding)
            }
        }
        .frame(width: 64, height: 64)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                guard !slidOff else { return }
                if !holding {
                    press()
                } else if hypot(value.location.x - 32, value.location.y - 32) > 74 {
                    slidOff = true
                    abandonHold()
                }
            }
            .onEnded { _ in
                restingPress = false
                if slidOff { slidOff = false } else { release() }
            })
        .accessibilityElement()
        .accessibilityLabel(sealLabel)
        .accessibilityHint(sealHint)
        .accessibilityAddTraits(off ? [] : .isButton)
        .accessibilityAction { sealWithoutHolding() }
        .frame(maxWidth: .infinity)
        .frame(height: Self.sealRowHeight, alignment: .top)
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
        case .dust: return "Wipe the dust away first"
        case .noVow: return "Opens a field to write your vow"
        case .draft: return "Binds the vow"
        case .ready: return "Keeps the vow for tonight"
        case .kept: return "Rests until tomorrow"
        }
    }

    private func press() {
        if phase == .kept {
            // Already kept: the seal answers the touch and the incense is
            // tended, but there is nothing left to do until tomorrow.
            guard !restingPress else { return }
            restingPress = true
            Haptics.tap()
            smoke.rise(for: Self.burnTime, sparks: false)
            return
        }
        guard phase != .dust, !askingVoice, !settling else { return }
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
                if heard.isEmpty { writing = true } else { propose(heard) }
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
                keep(saying: heard)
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
        case .noVow: writing = true
        case .draft:
            store.sealVow(store.draft)
            land()
        case .ready: keep(saying: "")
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
        smoke.rise(for: Self.burnTime, sparks: !reduceMotion)
    }
}

private struct Ripple: View {
    let delay: Double
    @State private var out = false

    var body: some View {
        Circle().stroke(Palette.cinnabar, lineWidth: 1)   // checker: a ripple, not a frame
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

            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Palette.paper.opacity(0.4)), axis: .vertical)   // checker: placeholder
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
                Text("In the United States").metaStyle(9, color: Palette.ink.opacity(0.74))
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
