# StillburnKit

The Swift package behind the iOS app (architecture.md 2). Everything here builds and tests on macOS with only the
Command Line Tools; the app target in `../Stillburn` only shows `StillburnRoot`.

## Targets

| Target | What | Isolation |
|---|---|---|
| `StillburnRules` | rules and words, generated from `web/js` plus hand ports (stream A) | nonisolated, Foundation only |
| `StillburnWire` | the server contract, `StillburnAPI`, the HTTP client (C) | nonisolated, Foundation only |
| `StillburnFlow` | the Stage, the clocks, the ported scripts (B), phone storage, outbox, FlowHost (C) | MainActor default |
| `StillburnKit` | SwiftUI: root, theme, primitives (D), scenes, effects, gesture models (E) | MainActor default |
| `StillburnTestSupport` | the walk runner, walk files, memory stores, NullAPI; tapes (B) and the fake server (C) | MainActor default |
| `StillburnWalk` | `swift run StillburnWalk <id> [--diff] [--structure]`: a walk's transcript, or its diff with the golden | |
| `StillburnSnapshots`, `StillburnDesk` | snapshots and the DEBUG window (D) | |
| `StillburnParity` | JavaScriptCore against the Swift rules (A) | |

Swift 5 language mode, tools 6.2. The Flow, Kit and test-support targets default to the main actor with
`NonisolatedNonsendingByDefault`; plain value types there are marked `nonisolated` so their conformances can be used
anywhere.

## Environment

Every shell that runs `swift` needs these first (Xcode's licence is not accepted on this Mac, and the 27.2 SDK breaks
the `@State` macro):

```sh
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
CLT=/Library/Developer/CommandLineTools
```

XCTest, `#Preview`, `@Previewable` and `@Entry` don't exist under the CLT: tests use swift-testing, environment
values use hand-written `EnvironmentKey`s.

## Build and test

`../test.sh` does all of this. By hand, from this folder:

```sh
swift build
swift test -Xswiftc -F -Xswiftc $CLT/Library/Developer/Frameworks -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing -Xlinker -F -Xlinker $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib
#   one suite: append  --filter StillburnFlowTests
swift build -c release --product StillburnDesk   # the Release check: no DEBUG-only code (TimeTravel) in it
```

In zsh, put the test flags in a POSIX sh script (as `../test.sh` does): zsh does not split `$TESTFLAGS`.

If the SDK or the toolchain changed, run `swift package clean` first. Two linker warnings are harmless: "search path
'.../Developer/Library/Frameworks' not found" (and `.../Developer/usr/lib`), and "unable to find Objective-C runtime
support library 'arclite'".

## Walks

A walk (`Tests/StillburnFlowTests/Walks/walks/<id>.json`, architecture.md 5.1) drives the flow with answers at fixed
dwell times on virtual time. Its transcript must equal the golden: `golden/<id>.txt` from the web oracle, or a
reviewed `ios/<id>.ios.txt` for a native deviation (`DEVIATIONS.json` lists them).

```sh
swift run StillburnWalk S01              # the transcript
swift run StillburnWalk S01 --diff       # against the golden; exit 1 on a difference
swift run StillburnWalk S01 --structure  # quoted text masked, until the generated words land
```

`S01` is the skeleton's walk: the doors then the shadows, ported from `asking.js`, then the run parks. Stream B
replaces it with F01a-p once `main.js` is ported. S0 runs walks on `NullAPI` (events kept, every other call
offline); B adds tapes, C the fake server.

`WalkTests` runs every walk against its golden; `KillTests` kills each walk at every prompt and relaunches it on the
same stores (architecture.md 5.5, 5.6).

An answer becomes timed steps (`WalkPolicy.steps`): a gesture's events (`Stage.press`: down, up, progress, a pick) and
then the reply, each scheduled by the runner, so the script's pointer listeners run at the web's times. A `sheet` step
opens the corner sheet through `FlowHost.openMenu()` and the prompt under it is answered once the menu's run has
ended; a `buy` is answered with what the purchases service returns; an `approve` step approves an Ask-to-Buy purchase.
A launch is parked when a `.parked` prompt is open and no answer is left, whatever buttons stay live beside it.
`WalkRunner.checkpoint` is called at three moments: a prompt at rest (arm + 400 ms), just before each answer, and at
the walk's named checkpoints. `--live` and `--all-live` go to `Sources/StillburnWalk/Live.swift` (C).

## The stage, drawn

`Primitives/StageView.swift` (S0) keeps `StageView` and `ItemView`, the one exhaustive switch from `Content` to a view
type. Every view it names has the init `(stage:item:t:)` and lives in its owner's file: D's in `Primitives/` and
`App/Chrome.swift`, E's in `Scenes/`. Each started as a stub drawing the `Placeholder`. The frame (map-look 1.7's
layers: `Ground`, `Dust`, the screens, `Particles` drawn additively, `Grain` at .06, the sheet) is D's `StageFrame` in
`Primitives/StageBody.swift`; the layers are E's, in `FX/`. Item views answer prompts with `stage.answer(_:_:)` and
reach the app only through `\.stageActions` (open the menu, open a link, buy a pack). `ItemBoundsKey` gives the particle
layer every item's frame. A Kit type may not share its name with a public type of Rules, Wire or Flow (the lint's
`type-names`): the links view is `LinksView`, not `Links`.

## Snapshots and the desk

`swift run StillburnSnapshots ...` and `swift run StillburnDesk` are placeholders until stream D writes them
(architecture.md 6). Snapshots go to `../.snapshots/`, which git ignores.

## Ownership

Who owns which file is in architecture.md 2.2 and 9. Changes to `Stage/Content.swift`, `Stage/Asks.swift`,
`Store/PhoneState.swift` and `Walks/DEVIATIONS.json` go through the lead.
