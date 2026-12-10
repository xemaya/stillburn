import SwiftUI
import F
import K
import TS
let host = FlowHost(api: TapeAPI(), clock: VirtualClock())
host.start()
await host.restart()
let r = ImageRenderer(content: Probe().environment(\.stageTime, .fixed(1200)).frame(width: 402, height: 200).background(Color.black))
r.scale = 2
print("snap", r.cgImage.map { "\($0.width)x\($0.height)" } ?? "nil", probeDebugFlag(), host.stage.lines)
