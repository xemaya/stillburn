# Stream E: Scenes, effects & gestures

You are stream E of the native Swift rebuild of Stillburn. Your worktree is cut from `ios-rebuild` at the S0 skeleton.
Read [README.md](README.md) in this folder first: it holds the rules every stream shares.

## Read first

- `ios/docs/rebuild/architecture.md`: the header, §1, §3.8–3.9, §3.12, §6, §8, §9.6, §9.8 and §9.9.
- `ios/docs/rebuild/s0-report.md`: "What each stream must know → E" and "Review fixes → Stream E lens".
- `ios/README.md` and `ios/StillburnKit/README.md`.
- The maps: `map-look.md` §3–§5 and Appendix C (paths, the knot), and `map-flow-back.md` §2, §3 and §6 (the acts, the
  mark, the effects).

For the declarations of §3, the S0 code is authoritative.

## Your files

- `ios/StillburnKit/Sources/StillburnKit/{Scenes,FX,Models}/**` and `Sources/StillburnKit/Resources/Art/**`;
- `Tests/StillburnKitTests/{RingDrag,HazeGrid,Trace,Hold,Eyes,MarkImage,Particles,A11y}Tests.swift`;
- `ios/tools/vectors/**`.

## Inputs

- **Art.** `ios/docs/rebuild/ref/assets/`: seal-rings, seal-disc and grain-tile at @2x and @3x, in your worktree.
- **Web drawing code.** fx.js, mark.js, glyphs.js and the act modules in `web/`.
- **Trace vectors.** `.work-flow-back/mark-edge.mjs`, and mark.js giveMark (lines 216–262).
- **Old Swift.** The old `DustField.swift`, `WardScreen.swift`, `Ornaments.swift` and `GuardianPlate.swift`, from git
  history, for example `git show 10ea427:ios/StillburnKit/Sources/StillburnKit/Sanctuary/DustField.swift`.
- **Web reference screenshots.** These are only in the lead's main checkout (see "The web reference screenshots" in
  README.md).

## Build

- **Scenes.** The 11 E view stubs that ItemView calls: OrbView, LampView, SealView, HexagramView, SkyRing, PlateView,
  PaperView, KnotView, LightsView, MarkCanvas and GiftWords.
- **Acts.** `Scenes/Acts/{Burn,SealAct,Untie,Lamp,Sendoff,Callback}.swift`. Name it SealAct, never a second
  `Seal.swift`.
- **Effect layers.**
  - Ground, Dust, Particles (`.plusLighter`) and Grain (at .06);
  - plus Embers, Flare and TextSampler.
  - Particles gets every item's frame from `ItemBoundsKey`.
- **Gesture models.** `RingDrag`, `HazeGrid`, `TraceModel`, `HoldTracker`, `EyesModel` and `A11yReplies`.
- **MarkImage,** and the art resources.

## Acceptance (§9.6 and §9.9)

- **The models pass their vectors.**
  - Ring speed gives turns and duration. The spin math is S0's `RingSpin.plan` in StillburnFlow; `RingDrag` keeps
    only the drag.
  - Haze coverage reaches .55 on the 24×32 grid.
  - The trace matches the vectors you generate from the web into `ios/tools/vectors/`.
  - Hold accumulates and resets.
  - Eyes find the nearest within 64 pt.
- **Act frames.** Every act has frames at 0, .5 and 1. Render them from your tests into the ignored
  `ios/.snapshots/e/` until D's harness lands; after that they go in D's catalog.
- **MarkImage.**
  - It is 1080×1620 and matches its golden hash (birth 1994-03-02, sealed 2026-12-10).
  - `MarkImage.png(_:)` takes the R3 `MarkGlyph`.
  - It needs A's `Rules.mansionName` and `Compose.markOf`. Until A lands, its tests build the glyph by hand, and the
    golden is your own render, which the lead reviews.
- **Effects.**
  - Particles are deterministic with a seed.
  - Effects are capped at a 48 ms frame interval (about 21 fps).
  - Reduce Motion paths exist: the ring spins for 600 ms, and dust and grain are static.
- **Accessibility.** `A11yReplies` with `A11yTests`: every gesture `Ask` maps to the `Reply` the gesture would send,
  and every such view registers the accessibility action.
- **Whole suite.** `ios/test.sh` is green.

## S0 facts you build on

- The Models are stubs (`HazeGrid.need = 0.55`), and so is `Scenes/MarkImage.swift`.
- `FXRequest` is reshaped:
  - `FlareUse` and `DissolveStyle` carry their colours, radii and durations from map-look 4.5;
  - `FXPost`;
  - `FXQueue.take(since:)` blanks a dissolve's words once it has handed them over.
- StageFrame, in D's `Primitives/StageBody.swift`, stacks your layers in map-look 1.7's order. A change there goes to D
  through the lead.
- Use S0's `Palette` and `Faces` names. D refines their values and never renames them.
