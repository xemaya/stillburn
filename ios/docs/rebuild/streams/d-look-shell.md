# Stream D: Look & shell

You are stream D of the native Swift rebuild of Stillburn. Your worktree is cut from `ios-rebuild` at the S0 skeleton.
Read [README.md](README.md) in this folder first: it holds the rules every stream shares.

## Read first

- `ios/docs/rebuild/architecture.md`: the header, §1, §2.4, §3.12, §6, §8, §9.5, §9.8, §9.9 and §10.
- `ios/docs/rebuild/s0-report.md`: "What each stream must know → D", and "Review fixes → Stream D lens" and
  "Stage-fidelity lens".
- `ios/README.md` and `ios/StillburnKit/README.md`.
- The maps: all of `map-look.md`, and §4 of `map-flow-front.md` (the screens table).

For the declarations of §3, the S0 code is authoritative.

## Your files

- `ios/StillburnKit/Sources/StillburnKit/{App,Theme}/**`;
- `Primitives/**`, except `StageView.swift` and `StageTime.swift` (`StageBody.swift` is yours);
- `Platform/{Haptics,ShareSheet}+System.swift`, `Platform/iOS/{Haptics,ShareController,FieldTraits}.swift` and
  `Platform/FieldTraits+System.swift`;
- `Sources/StillburnSnapshots/**` and `Sources/StillburnDesk/**`;
- `Tests/StillburnKitTests/{Layout,Theme,PaceView}Tests.swift`;
- `ios/Stillburn/**` except `Stillburn.storekit`, and `ios/Stillburn.xcodeproj/**`;
- `ios/make-icon.sh` and `ios/tools/lint/rules-look.mjs`.

## Reference material

- **Web reference renders.** The JSON layouts are in your worktree; the PNG screenshots are only in the lead's main
  checkout (see "The web reference screenshots" in README.md).
- **Old code.** The old `Theme.swift` and `StillburnSnapshots/main.swift` are in git history, for example
  `git show 10ea427:ios/StillburnKit/Sources/StillburnKit/Design/Theme.swift`.
- **Requirements.** `map-requirements.md` §2.6, §2.7 and §3.

## Build

- **App.** `AppModel` (the thin wrapper over `FlowHost`), `StillburnRoot` with the `\.access` bridge, `CornerView` in
  `App/Chrome.swift`, the privacy cover and the DEBUG panel; theme and metrics.
- **Views.** The 16 D view stubs that ItemView calls: SayView, MetaView, HintView, ButtonsView, FieldsView,
  DateWheels, DoorsView, CardsView, ObjectsView, ReadingView, PacksView, NoticeView, HelpView, LinksView, KeepingSheet
  and CornerView. Also `StageBody.swift`.
- **Snapshot harness (§6).** Catalog, contact sheets, pairs against the web refs, checks, and Vision OCR for Han. It
  writes to the ignored `ios/.snapshots/`.
- **StillburnDesk.**
- **App shell,** under `ios/Stillburn/`. `StillburnApp.swift` still calls the deleted `EveningReminder` and the old
  root: rewrite it per §2.4.
- **Icon.** `make-icon.sh`, with a Snapshots `--icon` option.
- **Lint.** `rules-look.mjs`: brand faces only, palette constants only, and the pearl opacity ladder of map-look 1.1.

## Acceptance (§9.5 and §9.9)

- **Views.** Every D `Content` case has its view, and no D placeholder remains. E replaces its own 11.
- **Layout.** Every screen family is within 2 pt of map-look's measured positions at pro and se
  (`layout-diff.json`), and `overflow.json` is empty.
- **Snapshots.**
  - Contact sheets exist for every walk there is: S01 now, B's walks as they land, and stages you build from the ref
    layouts.
  - The Reduce Motion, Increase Contrast and Bold Text variants render.
  - Every platform control has a snapshot face under `\.renderMode`. ImageRenderer draws TextField, TextEditor,
    Picker, ShareLink and Toggle as a yellow box and ScrollView as blank, so add a check that fails on that yellow.
  - `ios/test.sh --snapshots` is green.
- **Privacy.** `ShareSheet` exists. Her words carry `.privacySensitive()`, and staged copy uses `Text(verbatim:)`.
- **Builds.**
  - D's `Platform/iOS/*` pass `ios/test.sh --ios-typecheck`.
  - `StillburnDesk` builds in Release with a non-DEBUG stub and no TimeTravel symbol (`--release-check`).
  - The Desk window plays F02 by mouse once B's F02 exists, or you report it blocked with the reason.
- **Tests.**
  - `LayoutTests`: BalancedText widths and `Metrics.clamp`.
  - `ThemeTests`: palette values against map-look 1.1.
  - `PaceViewTests`: fades scale with the pace.
- **Lint.** The lint is green.

## S0 facts you build on

- S0 wrote real `Palette` values and `Faces` fallbacks, and E builds on those names. Add names; never rename one. A
  needed rename goes under LEAD REQUESTS.
- Register the fonts in `Resources/Fonts` for snapshots.
- Views may call only the `StageActions` (`openMenu`, `open`, `buy`, and `openMark`, added by the lead on 2026-12-10 for a button tagged `opens: .mark`) and `stage.answer`.
- Screens cross-fade over 550 stage ms on CSS `ease`.

## Report the sheets

Report the paths of your contact sheets and web pairs. The lead sends them to the product owner, who reviews the look
by eye.
