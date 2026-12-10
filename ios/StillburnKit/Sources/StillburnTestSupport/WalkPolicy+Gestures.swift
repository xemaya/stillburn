// The gesture answers (B; architecture.md 5.1): hold, breath, take, dates, wipe, eyes, ring, trace, swipe, gather,
// keep, notice. Each returns its timed steps: the events the web's pointer listeners would see (press at +600,
// accumulating holds released and pressed again 500 ms apart, progress at the oracle's frames, a pick per lifted
// object or touched eye), then the reply, at the frame where the web resolves (S0 review SF1). `buy` is the runner's
// (S0 review C2). S0 stub: every gesture fails the walk with a clear message instead of trapping.

import Foundation
import StillburnRules
import StillburnFlow

extension WalkPolicy {
    static func gesture(_ p: Prompt, answer: WalkAnswer, stage: Stage) throws -> [WalkStep] {
        throw WalkPolicyError.notPorted(p.ask.kind)
    }
}
