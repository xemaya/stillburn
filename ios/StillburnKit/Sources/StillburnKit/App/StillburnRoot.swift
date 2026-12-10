// The public entry for the app target (D; architecture.md 3.12): the stage at the screen's size and safe areas
// (Metrics), the bridge from the system's accessibility settings into `\.access` (R8), the item views' actions
// (`\.stageActions`, S0 review D2), the scene phase, the no-person line (chrome), the privacy cover and, in DEBUG, the
// panel. Fonts are registered before the first frame.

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
        GeometryReader { g in
            let m = Metrics(width: g.size.width, height: g.size.height, top: g.safeAreaInsets.top, bottom: g.safeAreaInsets.bottom)
            ZStack(alignment: .topLeading) {
                StageView(stage: model.host.stage)
                TimelineView(.animation) { _ in
                    DisclosureLine(stage: model.host.stage, t: model.host.stage.clock.now)
                }
                .allowsHitTesting(false)
                if model.covered { PrivacyCover() }
                #if DEBUG
                DebugCorner(model: model)
                #endif
            }
            .frame(width: m.width, height: m.height, alignment: .topLeading)
            .environment(\.metrics, m)
        }
        .ignoresSafeArea()
        .background(Palette.night)
        .environment(\.access, Access(reduceMotion: reduceMotion, increaseContrast: contrast == .increased, boldText: weight == .bold))
        .environment(\.stageActions, model.actions)
        .preferredColorScheme(.dark)
        .onChange(of: phase) { _, p in model.onScenePhase(p) }
        .onChange(of: reduceMotion) { _, on in model.reduceMotion(on) }
    }
}
