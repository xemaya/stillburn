// PaperView (E; architecture.md 3.12, map-look 3.16): her line on a sheet of paper: at most 330 wide, padding 24 x 22,
// radius 6, a 1 pt paper@.3 border on paper@.045, Cormorant 22 / 1.35, centred.
//
// What it reads: the content (lines, one per line); the burn (BurnAct: the hold's progress cuts the paper away from
// the bottom up); the send-off (SendoffAct: dragged up with her finger, then `away` or a `fly` motion flies it off);
// `fadeTo` motions (the seal act's .35). In the seal act, on a stage without the flights layer (`\.sceneFlights`), it
// draws the seal flying onto it (SealAct). Answers `hold`
// (the burn) and `swipe` (the send-off: past 70 pt it goes; let go early and it snaps back). Her words:
// privacySensitive.

import SwiftUI
import StillburnFlow

struct PaperView: View, GestureScene {
    static let gestures = ["hold", "swipe"]

    let stage: Stage
    let item: Item
    let t: StageMS
    @Environment(\.metrics) private var metrics
    @Environment(\.sceneFlights) private var flights
    @State private var y0: Double?
    @State private var drag: Double?
    @State private var sent: PromptID?

    var body: some View {
        var lines: [String] = []
        if case .paper(let p) = item.content { lines = p.lines }
        let burn = BurnAct.burned(item, stage: stage, t: t)
        let send = SendoffAct.pose(stage: stage, item: item, t: t, live: drag, screenHeight: metrics.height)
        return PaperFace(lines: lines)
            .mask {
                GeometryReader { g in
                    Rectangle().frame(width: g.size.width, height: g.size.height * (1 - burn))
                }
            }
            .opacity(MotionLook.opacity(item, t: t))
            .overlay { flyingSeal }
            .rotationEffect(.degrees(send.degrees))
            .scaleEffect(send.scale)
            .offset(y: send.dy)
            .opacity(send.opacity)
            .contentShape(Rectangle())
            .holdGesture(stage: stage, item: item)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in swipe(v) }
                    .onEnded { _ in swipeEnded() },
                including: swipePrompt == nil ? .subviews : .all)
            .gestureAccess(stage: stage, item: item, t: t)
    }

    /// The seal of the seal act, from its place under the paper to the paper's centre, where the stage has no flights
    /// layer to draw it from the seal's own frame.
    @ViewBuilder private var flyingSeal: some View {
        if !flights, let seal = SealAct.seal(after: item, stage: stage),
           let from = SealAct.flightStart(seal: seal, stage: stage, t: t) {
            GeometryReader { g in
                let f = SealAct.flight(t: t, from: from, paperHeight: g.size.height)
                SealFace(spec: SealLook.spec(seal), box: SealLook.box, progress: seal.progress?.value ?? 0,
                         stamp: SealLook.stamp(of: seal, stage: stage), t: t)
                    .frame(width: SealLook.box, height: SealLook.box)
                    .scaleEffect(f.scale)
                    .position(x: g.size.width / 2, y: g.size.height / 2 + f.below)
            }
            .allowsHitTesting(false)
        }
    }

    private var swipePrompt: Prompt? {
        guard let p = stage.prompt(for: item), case .swipe = p.ask, stage.clock.now >= p.armAt, sent != p.id else { return nil }
        return p
    }

    /// clearing.js sendoff: the paper follows her finger up (never down); past the line it goes.
    private func swipe(_ v: DragGesture.Value) {
        guard let p = swipePrompt, case .swipe(_, let past) = p.ask else { return }
        let line = Double(past)
        if y0 == nil {
            y0 = v.startLocation.y
            stage.press(p.id, .down)
            if stage.clock.pace.holdsAreTaps { return finish(p) }
        }
        let dy = min(0, v.location.y - (y0 ?? v.location.y))
        drag = dy
        // Below 1: a full progress would read as a finished burn once the prompt has closed.
        stage.press(p.id, .progress(min(0.99, -dy / line)))
        if dy < -line { finish(p) }
    }

    private func finish(_ p: Prompt) {
        sent = p.id
        stage.answer(p.id, .done)
    }

    private func swipeEnded() {
        if let p = swipePrompt {
            drag = nil
            stage.press(p.id, .progress(0))
            stage.press(p.id, .up)
        }
        y0 = nil
    }
}

/// The paper and its words.
struct PaperFace: View {
    let lines: [String]

    var body: some View {
        Text(verbatim: lines.joined(separator: "\n"))
            .font(Faces.cormorant(22))
            .lineSpacing(22 * (1.35 - 1.211))   // line-height 1.35 over Cormorant's own 1.211
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.pearl)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .padding(.horizontal, 22)
            .background(RoundedRectangle(cornerRadius: 6).fill(Palette.paper.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.paper.opacity(0.3), lineWidth: 1))
            .frame(maxWidth: 330)
            .privacySensitive()
    }
}
