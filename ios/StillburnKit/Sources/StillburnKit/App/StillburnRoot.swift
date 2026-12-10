// The public entry for the app target (D; architecture.md 3.12). S0 wrote a minimal root: the stage, the scene phase,
// the bridge from the system's accessibility settings into `\.access` (R8) and the item views' actions
// (`\.stageActions`, S0 review D2). D adds the chrome, the privacy cover (from `model.covered`), the debug panel and
// font registration.

import SwiftUI
import StillburnFlow

public struct StillburnRoot: View {
    let model: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        StageView(stage: model.host.stage)
            .environment(\.access, Access(reduceMotion: reduceMotion, increaseContrast: contrast == .increased,
                                          boldText: weight == .bold))
            .environment(\.stageActions, model.actions)
            .onChange(of: phase) { _, p in model.onScenePhase(p) }
    }
}
