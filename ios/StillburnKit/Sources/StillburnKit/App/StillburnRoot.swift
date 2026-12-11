// The public entry for the app target (D; architecture.md 3.12): the stage at the screen's size and safe areas
// (Metrics), the bridge from the system's accessibility settings into `\.access` (R8), the item views' actions
// (`\.stageActions`, S0 review D2), the scene phase and the minute timer while active, the chrome (the menu entry
// after the first run and the no-person line), the privacy cover and, in DEBUG, the panel. Fonts are registered
// before the first frame.

import SwiftUI
import StillburnFlow

public struct StillburnRoot: View {
    let model: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight

    public init(model: AppModel) {
        self.model = model
        Faces.register()
    }

    public var body: some View {
        // The safe area is read here, where it is respected (a reader under `.ignoresSafeArea()` is told 0); the stage
        // itself spans the whole screen. The keyboard is not part of it: fields lift themselves (StageBody).
        GeometryReader { g in
            let inset = g.safeAreaInsets
            let m = Metrics(width: g.size.width + inset.leading + inset.trailing, height: g.size.height + inset.top + inset.bottom,
                            top: inset.top, bottom: inset.bottom)
            ZStack(alignment: .topLeading) {
                StageView(stage: model.host.stage)
                // The chrome, over the stage and outside it, on the stage's clock: only the menu entry takes taps.
                TimelineView(.animation) { _ in
                    let stage = model.host.stage
                    ZStack(alignment: .topLeading) {
                        DisclosureLine(stage: stage, t: stage.clock.now)
                            .allowsHitTesting(false)
                        ChromeCorner(stage: stage, t: stage.clock.now, ranOnce: ChromeMenu.ranOnce(model.host.services.phone.get()))
                    }
                }
                if model.covered { PrivacyCover() }
                #if DEBUG
                DebugCorner(model: model)
                #endif
            }
            .frame(width: m.width, height: m.height, alignment: .topLeading)
            .environment(\.metrics, m)
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .background(Palette.night.ignoresSafeArea())
        .environment(\.access, Access(reduceMotion: reduceMotion, increaseContrast: contrast == .increased, boldText: weight == .bold))
        .environment(\.stageActions, model.actions)
        .preferredColorScheme(.dark)
        .onChange(of: phase) { _, p in model.onScenePhase(p) }
        .task(id: phase) { if phase == .active { await model.ticking() } }
        .onChange(of: reduceMotion) { _, on in model.reduceMotion(on) }
    }
}
