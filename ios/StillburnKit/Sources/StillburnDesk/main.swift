// StillburnDesk (D; architecture.md 8.2): a DEBUG window with StageView, the debug panel and walk replay, best
// effort. S0 placeholder. The Release build must hold no DEBUG-only code: `ios/test.sh --release-check` builds this
// product with `-c release` and fails if `nm` finds TimeTravel in it.

import Foundation
import StillburnFlow
import StillburnKit
import StillburnTestSupport

#if DEBUG
let travel = TimeTravel(days: 0)
FileHandle.standardError.write(Data("StillburnDesk: not built yet (stream D); time travel \(travel.days) days\n".utf8))
#else
FileHandle.standardError.write(Data("StillburnDesk: DEBUG builds only\n".utf8))
#endif
exit(1)
