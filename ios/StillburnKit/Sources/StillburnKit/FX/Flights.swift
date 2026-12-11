// The flights layer (E; D's note on the seal act): what travels from one item to another, drawn from the items' own
// frames (ItemBoundsKey) over the screens and under the particles. Today that is the clearing's seal act: the seal
// leaves the place it stands in for the paper's centre (clearing.js: translate by centreOf(paper) - centreOf(seal),
// scale .8, .5 s on cubic-bezier(.4, 0, .2, 1)), stamps there and stays. It fades with its screen and with its own
// vanish, as the web's holder does inside the screen, and not with the paper's fade to .35.
//
// StageFrame applies it with `.sceneFlights(stage:t:)` before its particle overlay. The modifier also sets
// `\.sceneFlights`, so PaperView does not draw the flight itself; a stage without it gets PaperView's flight, which
// assumes the column's spacing (SealAct.fallbackGap).

import SwiftUI
import StillburnFlow

extension View {
    /// Draws the flights from the frames the items publish, and tells the items they need not draw them.
    func sceneFlights(stage: Stage, t: StageMS) -> some View {
        environment(\.sceneFlights, true)
            .overlayPreferenceValue(ItemBoundsKey.self) { bounds in
                GeometryReader { proxy in
                    Flights(stage: stage, t: t, frames: bounds.mapValues { proxy[$0] })
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

private struct SceneFlightsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True under `.sceneFlights`: the flights layer draws what travels between items.
    var sceneFlights: Bool {
        get { self[SceneFlightsKey.self] }
        set { self[SceneFlightsKey.self] = newValue }
    }
}

struct Flights: View {
    let stage: Stage
    let t: StageMS
    let frames: [Int: CGRect]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(SealFlight.all(stage: stage, t: t, frames: frames), id: \.seal.id) { f in
                SealFace(spec: SealLook.spec(f.seal), box: SealLook.box, progress: f.seal.progress?.value ?? 0,
                         stamp: SealLook.stamp(of: f.seal, stage: stage), t: t)
                    .frame(width: SealLook.box, height: SealLook.box)
                    .scaleEffect(f.scale)
                    .position(f.centre)
                    .opacity(f.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// The seal act's seal on its way to the paper, or landed on it.
struct SealFlight {
    let seal: Item
    let centre: CGPoint
    let scale: Double
    let opacity: Double

    /// Every seal in flight at `t` whose seal and paper have frames.
    static func all(stage: Stage, t: StageMS, frames: [Int: CGRect]) -> [SealFlight] {
        var out: [SealFlight] = []
        for screen in stage.screens {
            for paper in screen.items {
                guard case .paper = paper.content, let seal = SealAct.seal(after: paper, stage: stage),
                      let from = SealAct.flightStart(seal: seal, stage: stage, t: t),
                      let a = frames[seal.id], let b = frames[paper.id] else { continue }
                let f = SealAct.flight(t: t, from: from, start: CGPoint(x: a.midX, y: a.midY), to: CGPoint(x: b.midX, y: b.midY))
                let vanish = seal.fade.map { 1 - Ease.css((t - $0.at) / max($0.ms, 1)) } ?? 1
                let opacity = ScreenFade.opacity(enteredAt: screen.enteredAt, leftAt: screen.leftAt, t: t) * vanish
                out.append(SealFlight(seal: seal, centre: f.centre, scale: f.scale, opacity: opacity))
            }
        }
        return out
    }
}
