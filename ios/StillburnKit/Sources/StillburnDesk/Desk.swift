// The Desk's window and its modes (D; architecture.md 8.2). DEBUG only: the whole file is compiled out of Release.

#if DEBUG
import SwiftUI
import AppKit
import StillburnRules
import StillburnWire
import StillburnFlow
import StillburnKit
import StillburnTestSupport

enum Desk {
    struct Size {
        let name: String
        let metrics: Metrics
        static func named(_ n: String) -> Size {
            switch n {
            case "se": return Size(name: n, metrics: .se)
            case "max": return Size(name: n, metrics: .max)
            default: return Size(name: "pro", metrics: .pro)
            }
        }
    }

    static var size = Size.named("pro")
    static var walk: String?

    static func run(_ args: [String]) {
        var check = false
        var i = 1
        while i < args.count {
            switch args[i] {
            case "--size" where i + 1 < args.count: size = .named(args[i + 1]); i += 1
            case "--walk" where i + 1 < args.count: walk = args[i + 1]; i += 1
            case "--check": check = true
            default:
                FileHandle.standardError.write(Data("StillburnDesk: unknown option \(args[i])\n".utf8))
                exit(2)
            }
            i += 1
        }
        if check { exit((walk.map(Self.check(walk:)) ?? Self.check()) ? 0 : 1) }
        DeskApp.main()
    }

    /// The S0 world: no server (NullAPI), a fresh phone in memory, no App Store, the real day moved by the debug
    /// panel's time travel, on the live clock.
    static func liveModel() -> AppModel {
        let day = ShiftedDayClock(base: SystemDayClock())
        let api = NullAPI()
        let services = Services(api: api, tokens: MemoryTokenStore(), phone: MemoryPhoneStore(), outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day),
                                day: day, purchases: NoPurchases(), haptics: SilentHaptics(), links: RecordingLinks(),
                                storefront: FixedStorefront("USA"), languages: ["en-US"], session: .invite)
        let host = FlowHost(services: services, clock: LiveClock(pace: .normal), flags: FlowFlags())
        host.start()
        return AppModel(host: host)
    }

    /// The phone's safe areas around the app's own root, as the device gives them.
    static func phone(_ model: AppModel) -> some View {
        StillburnRoot(model: model)
            .safeAreaPadding(EdgeInsets(top: size.metrics.top, leading: 0, bottom: size.metrics.bottom, trailing: 0))
            .frame(width: size.metrics.width, height: size.metrics.height)
    }

    /// Headless: the live model starts, its first screen comes up on the live clock, one frame renders, and the
    /// stage's first item sits below the top safe area (the root read the insets the window gives it).
    static func check() -> Bool {
        _ = Faces.register()
        let model = liveModel()
        let deadline = Date().addingTimeInterval(4)
        while model.host.stage.screens.isEmpty && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        let probe = Probe()
        let view = phone(model).overlayPreferenceValue(ItemBoundsKey.self) { anchors in
            GeometryReader { g in
                let _ = probe.take(anchors.mapValues { g[$0] })
                Color.clear
            }
        }
        let r = ImageRenderer(content: view)
        r.proposedSize = ProposedViewSize(width: size.metrics.width, height: size.metrics.height)
        guard r.cgImage != nil else {
            FileHandle.standardError.write(Data("StillburnDesk: the window did not render\n".utf8))
            return false
        }
        let screens = model.host.stage.screens.count
        let top = probe.boxes.values.map(\.minY).min() ?? -1
        let ok = screens > 0 && top >= size.metrics.top
        FileHandle.standardError.write(Data("StillburnDesk: \(screens) screen(s), \(probe.boxes.count) item(s), first at y \(top): \(ok ? "ok" : "FAILED")\n".utf8))
        return ok
    }

    final class Probe {
        var boxes: [Int: CGRect] = [:]
        func take(_ b: [Int: CGRect]) -> Bool { boxes = b; return true }
    }

    /// A walk replayed in its world (WalkWorld: a web walk on its tape, an ios walk on FakeServer with its invitation)
    /// on its virtual clock, as the walks run: each prompt at rest, each answer and each named checkpoint drawn as it
    /// happens. The replay window shows them one by one; `--walk <id> --check` counts them.
    static func replay(_ walk: Walk) async -> (shots: [(caption: String, image: CGImage)], outcome: WalkOutcome) {
        let runner = WalkWorld.runner(for: walk)
        var shots: [(caption: String, image: CGImage)] = []
        let m = size.metrics
        // The clock, not the runner: the hook must not hold the runner that holds it (as StillburnSnapshots' walks).
        let clock = runner.clock
        runner.checkpoint = { prompt, stage, moment in
            let t = clock.now
            let view = StageView(stage: stage)
                .environment(\.stageTime, .fixed(t))
                .environment(\.metrics, m)
                .environment(\.renderMode, .snapshot)
                .frame(width: m.width, height: m.height)
            let r = ImageRenderer(content: view)
            r.scale = 2
            guard let img = r.cgImage else { return }
            let what: String
            switch moment {
            case .settled: what = "\(prompt.ask)"
            case .answering: what = "answering"
            case .named(let n): what = n
            }
            shots.append(("t=\(Int(t)) \(what)", img))
        }
        let result = await runner.run()
        runner.checkpoint = nil
        return (shots, result.outcome)
    }

    /// Headless: the walk replays as the window would replay it, and says how many moments it drew and how it ended.
    /// Passes when the replay comes to an end; whether the walk itself goes the whole way is the walk tests' to say.
    static func check(walk id: String) -> Bool {
        _ = Faces.register()
        guard let walk = try? Walk.load(id) else {
            FileHandle.standardError.write(Data("StillburnDesk: no walk \(id)\n".utf8))
            return false
        }
        final class Ended { var shots = 0; var outcome: WalkOutcome? }
        let ended = Ended()
        Task {
            let r = await replay(walk)
            ended.shots = r.shots.count
            ended.outcome = r.outcome
        }
        let deadline = Date().addingTimeInterval(120)
        while ended.outcome == nil && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        guard let outcome = ended.outcome else {
            FileHandle.standardError.write(Data("StillburnDesk: walk \(id) did not come to an end\n".utf8))
            return false
        }
        FileHandle.standardError.write(Data("StillburnDesk: walk \(id): \(ended.shots) moment(s), \(outcome)\n".utf8))
        return true
    }
}

struct DeskApp: App {
    @NSApplicationDelegateAdaptor(DeskDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup(Desk.walk.map { "Stillburn · \($0)" } ?? "Stillburn") {
            if let id = Desk.walk {
                ReplayView(id: id)
            } else {
                LiveView()
            }
        }
        .windowResizability(.contentSize)
    }
}

/// `swift run` starts a plain process: make it a regular app with a window in front.
final class DeskDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

struct LiveView: View {
    @State private var model = Desk.liveModel()

    var body: some View { Desk.phone(model) }
}

/// A walk replayed on its virtual clock, as the walks run; each prompt at rest, each answer and each named
/// checkpoint is drawn as it happens and shown here one by one.
struct ReplayView: View {
    let id: String
    @State private var frames: [(caption: String, image: CGImage)] = []
    @State private var index = 0
    @State private var status = "replaying"

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Palette.night
                if frames.indices.contains(index) {
                    Image(decorative: frames[index].image, scale: 2)
                } else {
                    Text(verbatim: status).font(Faces.mono(11)).foregroundStyle(Palette.pearlDim)
                }
            }
            .frame(width: Desk.size.metrics.width, height: Desk.size.metrics.height)
            HStack {
                Button("Back") { index = max(0, index - 1) }.keyboardShortcut(.leftArrow, modifiers: [])
                Spacer()
                Text(verbatim: frames.indices.contains(index) ? "\(index + 1)/\(frames.count)  \(frames[index].caption)" : status)
                    .font(Faces.mono(11))
                Spacer()
                Button("Next") { index = min(frames.count - 1, index + 1) }.keyboardShortcut(.rightArrow, modifiers: [])
            }
            .padding(10)
        }
        .task { await replay() }
    }

    private func replay() async {
        guard let walk = try? Walk.load(id) else {
            status = "no walk \(id)"
            return
        }
        let r = await Desk.replay(walk)
        frames = r.shots
        status = "\(id): \(r.outcome)"
    }
}
#endif
