import SwiftUI
import ImageIO

/// The sheet of paper the Ward is written on.
enum WardArt {
    static let paper: CGImage? = {
        guard let url = Bundle.module.url(forResource: "ward-paper", withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }()
}

/// The edge of the fire on a sheet of `size`. It starts under the bottom edge
/// and climbs past the top; it wanders, and the middle runs a little ahead.
struct BurnFront {
    let size: CGSize
    let progress: Double

    private static let reach: CGFloat = 20

    func y(at x: CGFloat) -> CGFloat {
        let u = Double(x / max(1, size.width)), p = progress
        let wander = sin(u * 9.2 + 1.3) * 0.42 + sin(u * 21.7 + 4.1 + p * 7) * 0.26 + sin(u * 47 + p * 13) * 0.12
        let lead = sin(u * .pi) * 0.5
        // wander - lead runs from -1.3 to 0.8: at 0 the whole edge is below the sheet, at 1 above it.
        let base = size.height + 1.3 * Self.reach - CGFloat(p) * (size.height + 2.1 * Self.reach)
        return base + Self.reach * CGFloat(wander - lead)
    }

    /// The burning edge, left to right.
    var line: Path {
        var path = Path()
        var x: CGFloat = 0
        path.move(to: CGPoint(x: 0, y: y(at: 0)))
        while x < size.width {
            x = min(size.width, x + 3)
            path.addLine(to: CGPoint(x: x, y: y(at: x)))
        }
        return path
    }

    /// The paper that is left: everything above the edge.
    var remaining: Path {
        var path = Path()
        path.move(to: .zero)
        var x: CGFloat = 0
        path.addLine(to: CGPoint(x: 0, y: min(size.height, max(0, y(at: 0)))))
        while x < size.width {
            x = min(size.width, x + 3)
            path.addLine(to: CGPoint(x: x, y: min(size.height, max(0, y(at: x)))))
        }
        path.addLine(to: CGPoint(x: size.width, y: 0))
        path.closeSubpath()
        return path
    }
}

/// Sparks thrown up from the burning edge. They glow, then cool to ash.
final class BurnSparks {
    private struct Spark { var x, y, vx, vy, r, life, phase: Double }
    private var sparks: [Spark] = []
    private var lastTick: Date?

    var isEmpty: Bool { sparks.isEmpty }

    func draw(in ctx: inout GraphicsContext, now: Date, emitAlong front: BurnFront?, origin: CGPoint) {
        let dt = min(0.1, lastTick.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        lastTick = now
        let t = now.timeIntervalSinceReferenceDate

        if let front {
            var due = dt * 46
            while due > 0 {
                if Double.random(in: 0...1) < due {
                    let x = CGFloat.random(in: 4...(front.size.width - 4))
                    let y = front.y(at: x)
                    if y > 0, y < front.size.height {
                        sparks.append(Spark(x: Double(origin.x + x), y: Double(origin.y + y), vx: .random(in: -16...16),
                                            vy: .random(in: -340 ... -170), r: .random(in: 0.6...1.7), life: 1, phase: .random(in: 0...6)))
                    }
                }
                due -= 1
            }
        }

        sparks = sparks.compactMap { s in
            var q = s
            q.x += (q.vx + sin(t * 2.4 + q.phase) * 15) * dt
            q.y += q.vy * dt
            q.vy *= 1 - 0.45 * dt
            q.life -= dt / 1.9
            return q.life > 0 ? q : nil
        }
        for s in sparks {
            let rect = CGRect(x: s.x - s.r, y: s.y - s.r, width: s.r * 2, height: s.r * 2)
            let colour = s.life > 0.6 ? Palette.ember.opacity(s.life) : Color(hex: 0x96928C).opacity(s.life * 0.75)
            ctx.fill(Path(ellipseIn: rect), with: .color(colour))
        }
    }
}

/// Screen II. One sheet of paper under the Guardian's seal: write the thing
/// that will not leave you tonight, and hold the paper until it has burned.
/// Nothing written here is stored anywhere.
public struct WardScreen: View {
    let store: AppStore
    let onward: () -> Void

    @State private var text: String
    @State private var editing = false
    /// Burned so far, not counting the hold in progress.
    @State private var burned: Double
    @State private var holdStart: Date?
    @State private var releasedAt: Date?
    @State private var lingering = false
    @State private var pressedAt: Date?
    @State private var armTask: Task<Void, Never>?
    @State private var burnTask: Task<Void, Never>?
    @State private var grounding = false
    @State private var sparks = BurnSparks()
    @GestureState private var touching = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Width to height of the sheet, as `ward-paper.png` is cut.
    private static let sheetRatio: CGFloat = 0.46
    /// A full hold burns the whole sheet in this long.
    private static let burnTime: TimeInterval = 4.2
    /// A touch shorter than this is a tap: it opens the paper for writing.
    private static let holdDelay: TimeInterval = 0.3

    public init(store: AppStore, onward: @escaping () -> Void) {
        self.store = store
        self.onward = onward
        _text = State(initialValue: store.wardDraft)
        _burned = State(initialValue: store.wardBurn)
    }

    private var done: Bool { store.wardSetDown }

    private func progress(at now: Date) -> Double {
        guard let holdStart else { return burned }
        return min(1, burned + max(0, now.timeIntervalSince(holdStart)) / Self.burnTime)
    }

    /// The one line under the paper. It says only what the next move is.
    private var hint: String {
        if done || editing || holdStart != nil { return "" }
        if text.isEmpty { return "Write it on the paper" }
        return burned > 0 ? "Keep holding" : "Hold the paper to burn it"
    }

    public var body: some View {
        GeometryReader { geo in
            let stageHeight = geo.size.height - 36 - 34 - 76
            let paperHeight = max(240, min(stageHeight - 14, 560, (geo.size.width - 110) / Self.sheetRatio))
            let paper = CGSize(width: paperHeight * Self.sheetRatio, height: paperHeight)
            VStack(spacing: 0) {
                Text(stillburnDateLine(store.clock())).metaStyle()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .frame(height: 36)

                stage(paper: paper)
                    .frame(maxWidth: .infinity)
                    .frame(height: max(0, stageHeight))

                Text(hint).font(SBFont.display(17, italic: true)).foregroundStyle(Palette.paper.opacity(0.6))
                    .frame(height: 34)
                    .animation(.easeInOut(duration: 0.3), value: hint)

                VStack(spacing: 0) {
                    if done {
                        QuietLink("Go to your Guardian", action: onward)
                        Button("Another paper") { anotherPaper() }
                            .buttonStyle(.plain)
                            .font(SBFont.display(15, italic: true))
                            .foregroundStyle(Palette.pearl.opacity(0.5))
                            .frame(minHeight: 30)
                    }
                }
                .frame(height: 76, alignment: .top)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                // A touch anywhere off the paper puts the pen down.
                Color.clear.contentShape(Rectangle()).onTapGesture { if editing { finishEditing() } }
            }
        }
        .animation(.easeInOut(duration: 0.9), value: done)
        .onChange(of: store.revision) { resync() }
        .onDisappear { leave() }
        .groundingCover(isPresented: $grounding)
    }

    // MARK: Stage

    private func stage(paper: CGSize) -> some View {
        TimelineView(.animation(paused: holdStart == nil && !lingering)) { timeline in
            let now = timeline.date
            let p = progress(at: now)
            let front = BurnFront(size: paper, progress: p)
            ZStack {
                if !done {
                    sheet(paper, front: front)
                        .compositingGroup()
                        .mask { front.remaining.fill(Color.black) }
                        .shadow(color: .black.opacity(0.55), radius: 22, y: 14)
                        .transition(.identity)
                }
                Canvas { ctx, size in
                    let origin = CGPoint(x: (size.width - paper.width) / 2, y: (size.height - paper.height) / 2)
                    draw(&ctx, front: front, origin: origin, now: now)
                }
                .allowsHitTesting(false)

                if done {
                    Text("It is set down.").font(SBFont.display(27, italic: true)).foregroundStyle(Palette.paper.opacity(0.9))
                        .transition(.opacity.animation(.easeIn(duration: 1.4).delay(0.9)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The heat of the edge: full while held, dying down once the finger lifts.
    private func heat(at now: Date) -> Double {
        if holdStart != nil { return 1 }
        guard let releasedAt else { return 0.16 }
        return max(0.16, 1 - now.timeIntervalSince(releasedAt) / 0.9)
    }

    private func draw(_ ctx: inout GraphicsContext, front: BurnFront, origin: CGPoint, now: Date) {
        let p = front.progress
        let burning = p > 0 && p < 1 && !done
        if burning {
            let heat = heat(at: now)
            let t = now.timeIntervalSinceReferenceDate
            let bounds = CGRect(origin: .zero, size: front.size).insetBy(dx: 3, dy: 0)

            // The ember line itself.
            var glow = ctx
            glow.translateBy(x: origin.x, y: origin.y)
            glow.clip(to: Path(bounds.insetBy(dx: 0, dy: -8)))
            glow.blendMode = .plusLighter
            var soft = glow
            soft.addFilter(.blur(radius: 7))
            soft.stroke(front.line, with: .color(Palette.ember.opacity(0.6 * heat)), lineWidth: 9)
            var x: CGFloat = 0
            var i = 0.0
            while x < front.size.width {
                let next = min(front.size.width, x + 5)
                let flicker = reduceMotion ? 0.8 : 0.55 + 0.45 * sin(i * 1.7 + t * 9 + sin(i * 0.4 + t * 3) * 2)
                var segment = Path()
                segment.move(to: CGPoint(x: x, y: front.y(at: x)))
                segment.addLine(to: CGPoint(x: next, y: front.y(at: next)))
                glow.stroke(segment, with: .color(Color(hex: 0xFFB060).opacity(heat * flicker)),
                            style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                x = next
                i += 1
            }
        }
        if !reduceMotion {
            sparks.draw(in: &ctx, now: now, emitAlong: burning && holdStart != nil ? front : nil, origin: origin)
        }
    }

    // MARK: The sheet

    /// The paper scorching just above the burning edge.
    private func scorch(_ front: BurnFront) -> some View {
        Canvas { ctx, _ in
            guard front.progress > 0, front.progress < 1 else { return }
            ctx.addFilter(.blur(radius: 3))
            for (width, colour) in [(76.0, Color(hex: 0x7A5330).opacity(0.22)), (44.0, Color(hex: 0x3A2413).opacity(0.5)),
                                    (20.0, Color(hex: 0x0E0906).opacity(0.92))] {
                ctx.stroke(front.line, with: .color(colour),
                           style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func sheet(_ size: CGSize, front: BurnFront) -> some View {
        let k = size.width / 250
        return ZStack {
            if let paper = WardArt.paper {
                Image(decorative: paper, scale: 1).resizable()
            } else {
                RoundedRectangle(cornerRadius: 2).fill(
                    LinearGradient(colors: [Palette.paper, Palette.paperShade], startPoint: .top, endPoint: .bottom))
            }
            VStack(spacing: 0) {
                Text(store.guardian.bijaDevanagari)
                    .font(SBFont.deva(20 * k))
                    .foregroundStyle(Palette.paper)
                    .frame(width: 44 * k, height: 44 * k)
                    .background(Palette.cinnabarDeep, in: RoundedRectangle(cornerRadius: 7 * k, style: .continuous))
                    .rotationEffect(.degrees(-4))
                    .padding(.top, 30 * k)
                Rectangle().fill(Palette.cinnabar.opacity(0.55)).frame(width: 26 * k, height: 1).padding(.top, 16 * k)
                Text(store.reading.wardQuestion)
                    .font(SBFont.display(17 * k, italic: true))
                    .foregroundStyle(Palette.ink.opacity(0.62))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14 * k)
                words(k)
                    .padding(.top, 16 * k)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24 * k)

            // Cut to the sheet's own torn edge, so nothing scorches the air beside it.
            if let paper = WardArt.paper {
                scorch(front).mask { Image(decorative: paper, scale: 1).resizable() }
            } else {
                scorch(front)
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(editing ? nil : DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { _ in if pressedAt == nil { press() } }
            .onEnded { _ in lift() })
        .onChange(of: touching) { _, now in if !now { lift() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(store.reading.wardQuestion) \(text.isEmpty ? "Nothing written yet." : text)")
        .accessibilityHint(text.isEmpty || burned > 0 ? "" : "Double tap to change the words.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if burned == 0 { beginEditing() } }
        .accessibilityAction(named: "Burn it") { burnWithoutHolding() }
    }

    @ViewBuilder private func words(_ k: CGFloat) -> some View {
        if editing {
            TextField("", text: $text, axis: .vertical)
                .font(SBFont.display(23 * k, italic: true))
                .foregroundStyle(Palette.ink)
                .tint(Palette.cinnabar)
                .multilineTextAlignment(.center)
                .lineLimit(1...5)
                .submitLabel(.done)
                .focused($focused)
                .onSubmit { finishEditing() }
                .onChange(of: text) { _, now in
                    if now.contains(where: \.isNewline) {
                        text = now.filter { !$0.isNewline }
                        finishEditing()
                    } else if now.count > AppStore.wardLimit {
                        text = String(now.prefix(AppStore.wardLimit))
                    }
                }
                .onChange(of: focused) { _, now in if !now && editing { finishEditing() } }
                .onAppear { focused = true }
        } else {
            Text(text)
                .font(SBFont.display(23 * k, italic: true))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .lineLimit(5).minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Writing

    private func beginEditing() {
        guard !done, burned == 0, holdStart == nil else { return }
        editing = true
    }

    private func finishEditing() {
        guard editing else { return }
        editing = false
        focused = false
        text = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        store.wardDraft = text
        if SafetyCheck.flags(text) { grounding = true }
    }

    // MARK: Burning

    private func press() {
        pressedAt = Date()
        guard !text.isEmpty, !done else { return }
        armTask?.cancel()
        armTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.holdDelay))
            if !Task.isCancelled, pressedAt != nil { beginBurn() }
        }
    }

    private func lift() {
        guard pressedAt != nil else { return }
        pressedAt = nil
        armTask?.cancel()
        if holdStart != nil {
            pauseBurn()
        } else {
            beginEditing()
        }
    }

    private func beginBurn() {
        guard holdStart == nil, !text.isEmpty, !done else { return }
        store.wardDraft = text
        lingering = true
        releasedAt = nil
        holdStart = Date()
        let remaining = (1 - burned) * Self.burnTime
        burnTask?.cancel()
        burnTask = Task { @MainActor in
            let end = Date().addingTimeInterval(remaining)
            while Date() < end {
                Haptics.tap()
                try? await Task.sleep(for: .milliseconds(230))
                if Task.isCancelled { return }
            }
            finishBurn()
        }
    }

    /// The finger lifted. The fire stops where it is; it never goes back.
    private func pauseBurn() {
        burnTask?.cancel()
        let now = Date()
        burned = progress(at: now)
        holdStart = nil
        releasedAt = now
        if burned >= 1 { return finishBurn() }
        store.burnWard(to: burned)
        settle()
    }

    private func finishBurn() {
        burnTask?.cancel()
        burned = 1
        holdStart = nil
        pressedAt = nil
        text = ""
        Haptics.seal()
        store.finishWard()
        settle()
    }

    /// Keep drawing until the last sparks have gone out.
    private func settle() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.6))
            if holdStart == nil { lingering = false }
        }
    }

    /// For VoiceOver and Switch Control: the paper burns through without a hold.
    private func burnWithoutHolding() {
        if editing { finishEditing() }
        guard !grounding else { return }
        beginBurn()
    }

    private func anotherPaper() {
        burned = 0
        text = ""
        store.newWardPaper()
    }

    private func resync() {
        guard holdStart == nil, !editing else { return }
        text = store.wardDraft
        burned = store.wardBurn
    }

    private func leave() {
        armTask?.cancel()
        if editing { finishEditing() }
        if holdStart != nil { pauseBurn() }
    }
}
