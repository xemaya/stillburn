import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import Flow
import StageUI

// Walks doors -> shadows headlessly and writes a PNG of the stage at every prompt (at the
// moment it is answered) plus a few in-between instants, at two phone sizes.

@MainActor
final class Quiet: Events { func event(_ name: String, _ props: [String: String]) {} }

@MainActor
func shoot(_ stage: Stage, at t: Double, _ name: String, size: CGSize, into dir: URL) {
    let view = StageView(stage: stage).environment(\.fixedStageTime, t).frame(width: size.width, height: size.height)
    let r = ImageRenderer(content: view)
    r.scale = 2
    guard let img = r.cgImage,
          let dest = CGImageDestinationCreateWithURL(dir.appendingPathComponent("\(name).png") as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { return print("failed \(name)") }
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(name).png  t=\(Int(t))")
}

@MainActor
func main() async {
    let dir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "shots")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let run = ScriptedRun(choices: ["love", "left"])
    let flow = Flow(stage: run.stage, api: Quiet())
    var n = 0
    run.checkpoint = { p in
        n += 1
        for (tag, size) in [("pro", CGSize(width: 402, height: 874)), ("se", CGSize(width: 375, height: 667))] {
            shoot(run.stage, at: run.clock.now, "0\(n)-" + String("\(p.ask)".prefix(while: { $0 != "(" })) + "-\(tag)", size: size, into: dir)
        }
    }
    let out = await run.run { _ = try await flow.shadows(try await flow.doors("work")) }
    print(out)
    for e in run.stage.transcript { print(e) }
}

await main()
