# S0 report: the skeleton of the native rebuild

Repo `games/stillburn`, branch `ios-rebuild`, on design commit 2cbf5b2. Everything is uncommitted in the working
tree, for the lead to commit. I made no commit, push, branch switch, stash or reset.

## Status

S0 is done and every acceptance check passes.

- `ios/test.sh` is green.
- `ios/test.sh --release-check --ios-typecheck` is green:
  - the Release `StillburnDesk` builds;
  - `nm` finds no `TimeTravel` symbol in it (the debug binary has 45, so the check really discriminates);
  - `lint --release` is clean;
  - `Platform/iOS` type-checks for Mac Catalyst / iOS 17.
- `Package.swift` equals the 2.1 code block byte for byte (checked with node).
- Every type (203) and function name (183) declared in section 3's code blocks is declared in `Sources/`.
- The doors -> shadows walk `S01` passes in `WalkTests` (render and structure modes) and in `KillTests` (killed at each
  of its 4 prompts, then relaunched).
- The last run was from a clean build: `swift package clean`, then `ios/test.sh --release-check --ios-typecheck`.
  - It exited 0.
  - All 54 warnings are the toolchain's (below).
  - There are no Swift warnings and no errors.
  - There is no "ambiguous for type lookup".
- `node ios/tools/lint/index.mjs` is clean, both plain and with `--release`.
- `node ios/tools/sync.mjs --check` is clean, with A's and B's generators reported as pending.

## Acceptance output

### `swift package clean`, then `ios/test.sh --release-check --ios-typecheck`: the summary lines

The plain `ios/test.sh` was also green before this run. The lines below are in log order; the target names in
parentheses are mine.

```
sync: check: 1 ran, clean; pending: exports (A: waits for Tables.generated.swift), words (A: tools/make-words.mjs), fixtures (A: tools/fixtures/make-fixtures.mjs), script-map (B: tools/script-map.mjs); walks skipped (--walks)
lint: 118 files, 12 rules (core): clean; COPY-PENDING lines: 0 (fail only under --release)
Build complete! (17.91s)
Build complete! (3.73s)
✔ Test run with 3 tests in 0 suites passed after 0.001 seconds.    (StillburnWireTests)
✔ Test run with 7 tests in 0 suites passed after 0.001 seconds.    (StillburnRulesTests)
✔ Test run with 2 tests in 0 suites passed after 0.001 seconds.    (StillburnKitTests)
...
✔ Test everyPromptOfEveryWalk() passed after 0.033 seconds.
✔ Test liveClockKeepsTimeAcrossAPaceChange() passed after 0.040 seconds.
✔ Test liveClockSleepsAtThePace() passed after 0.077 seconds.
✔ Test liveClockPausesStageTime() passed after 0.077 seconds.
✔ Test run with 40 tests in 0 suites passed after 0.077 seconds.   (StillburnFlowTests)
Build complete! (20.41s)          (swift build -c release --product StillburnDesk; then the nm check)
lint: 118 files, 12 rules (core): clean          (lint --release)
(the Catalyst typecheck prints nothing on success)
exit 0
```

Warnings in that log, counted with `grep 'warning:' | sort | uniq -c`:

```
  28 search path '/Library/Developer/CommandLineTools/Developer/Library/Frameworks' not found
  13 search path '/Library/Developer/CommandLineTools/Developer/usr/lib' not found
  13 unable to find Objective-C runtime support library 'arclite'; pass '-no-link-objc-runtime' to silence this warning
ambiguous for type lookup: 0      error: 0
```

### The nm check and the Catalyst typecheck, run by hand as well

```
release bin: .build/out/Products/Release
release StillburnDesk: 3452144 bytes, TimeTravel symbols: 0
debug StillburnDesk: TimeTravel symbols: 45
$ swiftc -typecheck -swift-version 5 -sdk "$SDKROOT" -target arm64-apple-ios17.0-macabi \
    -Fsystem "$SDKROOT/System/iOSSupport/System/Library/Frameworks" -I "$SDKROOT/System/iOSSupport/usr/lib/swift" \
    Sources/StillburnKit/Platform/iOS/*.swift      -> exit 0
```

### Walk, lint, sync

```
$ swift run StillburnWalk S01 --diff            -> StillburnWalk: S01 matches its golden (parked)   exit 0
$ swift run StillburnWalk S01 --diff --structure -> StillburnWalk: S01 matches its golden (parked)
$ node ios/tools/lint/index.mjs --release       -> lint: 118 files, 12 rules (core): clean
$ node ios/tools/sync.mjs --check               -> sync: check: 1 ran, clean; pending: exports, words, fixtures, script-map   exit 0
```

I also ran the Flow tests 5 times in a row; all 5 passed. `liveClockPausesStageTime` now polls for the timer (up to 2 s)
instead of sleeping a fixed 80 ms, so a loaded machine makes it slower, never red.

### Warnings left, all from the toolchain

These are not from our code, and none can be fixed in the package:

- `ld: warning: search path '/Library/Developer/CommandLineTools/Developer/Library/Frameworks' not found`, and the
  `.../Developer/usr/lib` variant. architecture.md 8.2 already calls this harmless.
- `warning: unable to find Objective-C runtime support library 'arclite'`. The CLT ships no arclite. It is harmless
  for a macOS 14 deployment target.

## Files

### Deleted (the 2.4 S0 rows; plain `rm`, never `git rm`)

- `ios/check-screens.py`
- Old library sources:
  - `Book/{BookCover,BookPage,PageCurlBook}.swift`
  - `Compass/{CompassScreen,SkyChart}.swift`
  - `Core/{Almanac,AppStore,AppStoreSubscriptions,EveningReminder,Evenings,Guardian,Mansions,Membership,Readings}.swift`
  - `Design/{AppIconArt,Ornaments,Theme}.swift`
  - `Keeper/{KeeperScreen,KeeperSheets}.swift`
  - `Onboarding/{OfferScreen,OnboardingFlow}.swift`
  - `Sanctuary/{DustField,GuardianPlate,SanctuaryScreen,ShrineArt,ShrineCard,Smoke,SpeechListener}.swift`
  - `Shell/AppShell.swift`
  - `Ward/WardScreen.swift`
- `Resources/{Book,Compass,Sanctuary,Ward}/*` (7 images)
- `Tests/StillburnKitTests/{CoreTests,MembershipTests}.swift`

That is 39 files under `ios/StillburnKit` plus `check-screens.py`: 40 in all.

### Modified

- `.gitignore`: added `ios/.snapshots/`, `ios/.live/`, `ios/StillburnKit/.build/`.
- `ios/README.md`: rewritten. It points to `StillburnKit/README.md` and describes the CLT-only workflow.
- `ios/test.sh`: section 8.3 verbatim, extracted from architecture.md with node. 67 lines, chmod +x.
- `ios/StillburnKit/Package.swift`: section 2.1 verbatim.
- `ios/StillburnKit/Sources/StillburnSnapshots/main.swift`: replaced by D's placeholder (see departure 18).

### Kept untouched

- `Resources/Fonts/**`, `Resources/Plates/*.jpg`, `Resources/guardians.json`.
- `ios/Stillburn/**` and `ios/Stillburn.xcodeproj/**` (D's).
- `ios/make-icon.sh` (D's).
- `ios/docs/**`.
- An untracked local launch config (outside `ios/`) predates S0 and was not touched.

### Created: StillburnRules (A owns all but Keys)

- **S0's own:** `Keys/Keys.swift`. It holds lines 1-100 of `ios/docs/rebuild/swift/StillburnAPIContract.swift` (the
  shared keys), unchanged apart from `DayKey: Comparable`, then the keys S0 adds and `Plan`, made Codable.
- **Stubs:**
  - `JS/{JS,JSRegex}.swift`
  - `Days/{Civil,Lunar,FoundationLunar}.swift`
  - `Rules/{Rules,Lot,Doors,Nights,Between,Compose,NativeRules}.swift`
  - `Safety/{Safety,Bounds}.swift`
  - `Where/Where.swift`
- **Words:**
  - `Words/Words.generated.swift`: an S0 placeholder, with the real `ASK` strings the port needs.
  - `Words/{Copy+Functions,InlineWords.generated,NativeWords}.swift`

### Created: StillburnWire

- **S0's own:** `Contract.swift` and `StillburnAPI.swift`.
- **C's files, with an S0 body:** `RequestLog.swift`. It has the minimum the walk runner needs.
- **C stubs:** `HTTPStillburnAPI.swift`, `Tokens.swift`.

### Created: StillburnFlow

- **Real (S0):**
  - `Stage/{Clock,DayClock,Screen,Item,Content,Asks,Line,Spawned,FX,Transcript,Stage}.swift`
  - `Flow.swift`, `Services.swift`
  - `Store/{PhoneState,PhoneStore}.swift`
  - `Host/FlowHost.swift`: the skeleton.
- **C stubs:** `Store/{FilePhoneStore,Outbox,Reconcile,SessionBootstrap,PurchaseCoordinator}.swift`.
- **B's scripts:**
  - `Scripts/Asking.swift`: the port of `doors` and `shadows`, with `// js:` markers.
  - `Scripts/Keeping.swift`: `keepingEntry`, with a marker, and the `openKeeping` stub.
  - `Scripts/Boot.swift`: the placeholder `boot()`.

### Created: StillburnKit

- **Real:**
  - `Primitives/StageTime.swift`
  - `Primitives/StageView.swift`: the dispatcher, which draws a placeholder per Content.
  - `Theme/Metrics.swift`
  - `App/{AppModel,StillburnRoot}.swift`: minimal.
- **Stubs:**
  - `Theme/{Palette,Faces}.swift`
  - `Primitives/ShareSheet.swift`
  - `Models/{RingDrag,HazeGrid,TraceModel,HoldTracker,EyesModel,A11yReplies}.swift`
  - `Scenes/MarkImage.swift`
  - `Platform/iOS/Haptics.swift`
- `Resources/Art/.gitkeep`

### Created: StillburnTestSupport

- **Real (S0):** `Walk.swift`, `WalkRunner.swift`, `WalkPolicy.swift`, `WalkDayClock.swift`, `MemoryStores.swift`,
  `Nulls.swift`.
- **B stubs:** `WalkPolicy+Gestures.swift` (throws `notPorted`), `Tape.swift`, `TapeAPI.swift`, `StringChecks.swift`,
  `Invariants.swift`.
- **C stubs:** `FakeServer.swift`, `FakePurchases.swift`.

### Created: executables

- `StillburnWalk/main.swift`: works on NullAPI; supports `--diff` and `--structure`.
- `StillburnDesk/main.swift`, `StillburnParity/main.swift`: placeholders that exit 1.

### Created: tests

- **`StillburnFlowTests`:**
  - `StageTests.swift`, `ClockTests.swift`, `WalkTests.swift`, `KillTests.swift`.
  - `Harness.swift`: a small virtual-time driver for the Stage and clock tests.
- **`StillburnFlowTests/Walks/`:**
  - `walks/S01.json`
  - `ios/S01.ios.txt`: the golden.
  - `DEVIATIONS.json`: the full section 7 register, 25 entries.
  - `golden/.gitkeep`, `tapes/.gitkeep`
- **`StillburnRulesTests`:** `KeysTests.swift`, plus `Fixtures/README.md` (keeps the `.copy("Fixtures")` folder in git).
- **`StillburnWireTests`:** `WireSkeletonTests.swift`, plus `Contract/README.md` (same reason).
- **`StillburnKitTests`:** `LayoutTests.swift` (Metrics; D grows it).

### Created: shell, docs and tools

- `ios/StillburnKit/README.md`
- `ios/tools/README.md`
- `ios/tools/sync.mjs`
- `ios/tools/lint/index.mjs`, `ios/tools/lint/rules-core.mjs`

## The tests (52; all green)

- **Rules (7):**
  - DayKey: parsing only real days, calendar order, `daysBetween`, string coding.
  - Plan: normalisation and the JS-keyed JSON.
  - JS key names; lenient enums.
- **Wire (3):**
  - MemoryTokenStore.
  - RequestLog: append and observe.
  - Event props kept by the server's whitelist, and the exact event JSON.
- **Kit (2):** Metrics sizes, `vw` and `clamp`.
- **Flow (40):**
  - Clock:
    - virtual wake order, with ties in creation order;
    - time never goes back;
    - cancelled timers;
    - the ledger;
    - two runs are identical;
    - `Pace.stage(raw:)`;
    - `Deadline.stage` against `.unscaled` at every pace;
    - the reading race (1.2 s, 21 s, 30 s latencies);
    - an unscaled deadline at fast pace;
    - LiveClock pause/resume (polled, so not flaky), its sleep at the pace, and a pace change.
  - Stage:
    - `Sentences.split` against the web regex;
    - say timings: reveal at 60 + k*stagger, done +800, `before:`;
    - the screen cross-fade: `leftAt`, removal at +560;
    - tap arming at a raw 350 ms at normal and fast pace, and the hint removed;
    - hold: progress, the hint removed, the `hold 1500` line;
    - vanish: fade stamp, a group of items, all nil means no wait;
    - flags logged once, and not when off stage;
    - choose: value, `picked`, `values`;
    - the event line, with props sorted;
    - a shielded commit outlives its cancelled caller;
    - park waits until cancelled;
    - Transcript render, normalisation and mask.
  - Walk:
    - S01 against its golden, in render and structure modes;
    - deterministic across runs;
    - the staged strings;
    - the events sent;
    - `api` lines when a RequestLog is given;
    - every walk file reads;
    - every WalkAnswer form decodes and round-trips;
    - two keys are refused;
    - failure messages (mismatch, not offered, stuck, wrong `until`);
    - choosing by `#n`;
    - `run(toPrompt:)`;
    - WalkDayClock: stage time x pace, `advance(days:at:)`, `tick`.
  - Kill:
    - `everyPromptOfEveryWalk`: every k, with no dangling prompt, task or timer;
    - the relaunch restarts at the doors and then follows the golden line for line;
    - the phone stays fresh;
    - killing a parked run.

## The S01 golden against the prototype's hand golden

I kept the times of `proto-script/js/asking.transcript.txt` exactly. Only the line forms changed, to fit the 5.4
grammar:

- **Corner entry:** `+ button.corner` became `+ button.corner "Privacy & help"`. A signature carries its text.
- **Item references:** `on #div.doors`, `chosen #div.cards`, `vanish p.voice 400` and the like became `on #3`,
  `chosen #3`, `vanish #2 400`. Section 5.4 refers to an item by its number on its screen, in order of appearance.
- **Hint:** `+ div.hint "Tap to go on"` became `hint "Tap to go on" @12700`, the 5.4 form with the time it shows.
- **Removed hint:** a new `13600  remove #5` line records ui.js tap's `clear()` of its hint.
- **End of run:** `-> love/left`, the prototype's result line, became `park`. `boot()` parks after shadows, as
  `resting` will.

## Departures from architecture.md, and why

1. **`Scripts/Main.swift` is `Scripts/Boot.swift`.**
   - SwiftPM treats a file named `main.swift`, in any letter case on APFS, as an executable entry point. With
     `Main.swift`, StillburnFlow became an executable target: `_main` was undefined and every dependent target failed
     to resolve the module.
   - Section 2.2 and B's ScriptMapTests should say `Boot.swift`.
2. **Plain value types in the MainActor-default targets are `nonisolated`.** This covers Flow, Kit and TestSupport:
   - `TimerID`, `Pace`, `Deadline`, `TimeTravel`;
   - `ScreenKind`, `ScreenTag`, `Slot`, `Region`, `Sheet`;
   - `Flag`, `Fade`, `Motion`, `MotionRun`, `StageProgress`;
   - every Content payload;
   - `PromptID`, `Prompt`, `Ask`, `Reply`;
   - `FXRequest`, `FlareColor`, `TranscriptLine`, `HapticKind`, `SignedPurchase`, `BuyOutcome`, `FlowFlags`,
     `LifecyclePhase`;
   - the PhoneState types, `OutboxRecord`, `ReconcileAction`, `VerifyOutcome`;
   - the walk file types, `WalkOutcome`, `WalkPolicyError`;
   - `Access`, `RenderMode`, `StageTimeSource`, `Metrics`;
   - the internal `StageError`.

   Without it, their Equatable and Codable conformances are main-actor-isolated and warn when used off the main
   actor. The first build warned for `Reply`. The README states the rule. In exchange, `Walk.directory`, `load`,
   `all` and `golden()` are `@MainActor`, because the directory is a mutable static.
3. **The Ledger has idle turns.**
   - Both WalkRunner's loop and the test Harness give up to 50 `Task.yield()`s before they call a quiet stage
     "parked" or "stuck".
   - The reason: a cancelled parked task resumes through a main-actor hop (`Task { @MainActor in ... }`), so for a
     few turns the ledger can look quiet with nothing to wake.
4. **The transcript grammar choices, where 5.4 is silent:**
   - Times are JS `Math.round`, half up.
   - Every line ends in a newline.
   - Numbers use `JSNumber.format` (850, 0.5, Infinity).
   - A sub-button state (`door.open`, `card.on`) is `Item.picked`, not a line.
   - `display:none` is `Item.hidden`, not a line.
   - `store <keys>` lists the changed top-level keys in PhoneState order.
   - `relaunch` is logged on every `FlowHost.restart`, including an `advance` launch.
   - `api` lines come from the RequestLog observer. NullAPI writes `POST /api/event ... -> 204` only when it is given a
     log, and S01 runs without one.
5. **API additions beyond section 3,** each needed to compile or to drive walks:
   - `Prompt.buttons` and `.values`;
   - `Ask.kind` and `.item`;
   - `Item.order`;
   - `ScreenTag.reading` and `.notice`;
   - `Sheet` raw values;
   - public inits on every payload;
   - `Content.strings` and `buttonLabel`;
   - `Stage.staged` and `Transcript.masked`;
   - `FlowHost(record:)`, plus `main`, `flow`, `services`, `flags`, `cancel()` and `stop()`;
   - `Flow.flags`;
   - `RequestLog` `append`, `observe` and the `Entry` init;
   - on WalkRunner: `requestLog:`, `posted`, `relaunch(answers:until:)`, `clock` and `day`;
   - `WalkResult.staged`;
   - the Walk helpers: `directory`, `load`, `all`, `golden`, `timeZone`, `startDate`, `stagePace`, `initialPhone`;
   - `WalkDayClock.tick` and `time`;
   - `NullAPI.events` and `NullAPI(log:)`;
   - `NoPurchases`, `RecordingLinks`, `FixedStorefront`;
   - `LoggedPhoneStore` (internal);
   - `FilePhoneStore(directory:)`.

   The inits of Outbox, SessionBootstrap and PurchaseCoordinator store their parts rather than trap, so `Services`
   can be built before C lands.
6. **`boot()` is an S0 placeholder in B's `Scripts/Boot.swift`.**
   - The guess is fixed at `.work` until `Rules.guessDoor` and B's port of main.js exist.
   - The placeholder tables are private enums with S0-only names, `S0Words` (doors, door names, shadows, the 16
     shadow lines) and `S0Keeping` (the corner entry), so they never collide with A's generated `DOORS`, `SHADOWS`,
     `KEEPING` and so on.
7. **Where the doors screen puts things:** the hint and the screen content go to `el.main`, the corner entry to
   `el.corner`.
8. **Walk dwell rules not spelled out in 5.1:**
   - `clicked` answers `.done` at +1200.
   - `choose` takes the walk's value (`love`, from `Stage.walkName`: the raw value) or `#<index>`.
9. **Lenient walk JSON:**
   - `hold` takes `{}`, an array or `{presses}`;
   - `ring` takes a number or `{degPerMs}`;
   - `keep` takes `{}`, meaning true;
   - `sheet` takes `"keeping"` or `{"open": "keeping"}`;
   - `text` takes null.
10. **`commit` is a shielded wait.** It counts as blocked in the ledger, so virtual time moves while it waits.
11. **The FlowHost skeleton has no C steps** (bootstrap, flush, purchases, night check, disclosure timer).
    - `scene` logs `phase <p>`, sets `covered` and pauses or resumes a LiveClock.
    - `dayTick` logs `tick HH:mm` in the day clock's zone.
12. **`StoredReading.plan` decodes to `.plain`** when the key is missing.
13. **WalkDayClock** runs the day as start + stage ms x pace factor + the advances, like the web oracle's virtual Date.
14. **The S01 walk stands in for the prototype's "hand golden",** as the `ios` golden `ios/S01.ios.txt` (see above).
    B replaces it with F01a-p.
15. **Lint scope.** Where section 9.1 is silent, I chose what keeps every stream able to pass:
    - **`han`:** every `.swift` file, raw or as a `\u{...}` escape (generated files included).
      - A's JSON fixtures are not linted: `fixtures-preview` safety, bounds and lots hold Han test inputs from the
        server corpora.
      - Walk JSON and goldens are left to StringChecks.
    - **`logging` (print/NSLog/os_log/Logger):** shipping code only (the four libraries and the app target), outside
      `#if DEBUG`. The CLIs (`StillburnWalk`, `Parity`), TestSupport and tests never ship and must write output.
    - **Zodiac and `signsLabel`:** shipping code only, except `Rules/Mansions.swift` (named in section 1, absent from
      2.2).
      - `branch`: shipping code outside `StillburnRules/Rules/` (`branchOf`, `LotInput.yearBranch` live there).
      - TestSupport is exempt, because the 5.5 invariant is named `NoZodiac`.
    - **`url`:** allows `<PLACEHOLDER>` hosts, `apple.com`, `findahelpline.com` (in copy.js's help lines), the
      loopback, `tel:` and `sms:` (copy.js's text lines need sms).
      - `mailto:` and other schemes are refused.
      - Licence texts (`OFL-*.txt`) are skipped.
    - **"Any model SDK import" is an allowlist** of Apple frameworks, Testing and our modules, because naming
      providers in a public repo is not allowed.
    - **Scripts bans:** also `Task.detached` and the throwing and discarding task groups.
    - **Comments and strings:** Swift code is checked with comments and strings blanked, so a comment that names a
      ban is not a finding.
16. **Two built-in sync checks:**
    - `deviations` (S0): the register parses and every `// native: <id>` is registered.
    - `exports` (A's, R20): the "sync checks 49 = functions + tables" requirement.
      - Every rules.js export (29 functions and 20 consts) must have a Swift declaration of the same name.
      - `EXPORT_HOMES` maps `civilOf` to `Civil.night(of:in:)` and `lunarOf` to `Lunar.of`.
      - It stays pending until `Tables.generated.swift` exists. Run today, it reports only the 14 tables.
17. **Test file names outside 2.2's lists:** `KeysTests.swift` (Rules: Keys are S0's), `WireSkeletonTests.swift` and
    `Harness.swift`. I also added `Fixtures/README.md` and `Contract/README.md` so the `.copy` resource folders exist
    on a fresh checkout. I wrote the first version of `LayoutTests.swift` (D's name).
18. **`StillburnSnapshots/main.swift` is a placeholder that exits 1** (2.4 makes the rewrite D's). The old one could not
    compile against the new package. The new `StillburnDesk` and `StillburnParity` are placeholders that exit 1 too.
19. **The `NativeWords.swift` header now reads "the copy-pending marker"** instead of the literal marker. A comment that
    quoted the marker made `lint --release` fail.
20. **`RequestLog.swift` (C's file) has S0's minimal body,** because the walk runner needs it. `Tokens.swift` is a C stub.
21. **KillTests relaunch on the same runner** (same phone store, outbox store, clocks, day) with the launch's full answer
    list: S0 writes no phone state, so the 3.8 resume policy is "start again at the doors". B and C add phone-state
    resumes, outbox and server agreement, single charging and kept purchases.

## What each stream must know

### A (Rules & Words)

- **Stubs to fill:**
  - Every StillburnRules function except Keys traps with `fatalError("stream A")`.
  - `Rules.mansions` and `mansionStars` use the `static let x: T = { fatalError() }()` form.
  - `Rules.branchOf` is internal.
  - `civilOf` is `Civil.night(of:in:)`; `lunarOf` is `Lunar.of`.
- **Words.** `Words.generated.swift` is an S0 placeholder:
  - `ASK` has its 15 real strings.
  - `AI_NOTICE.version` is `"ai-2026-12-09"` and `unset` is `"[LLM_PROVIDER_NAME]"`.
  - `BREATH` has its 5 entries.
  - `GUARDIANS` traps.

  Your generator overwrites it. Keep the shapes B's scripts use: `ASK.bring`, `.hit`, `.miss`, `.shadow`.
- **Your generators are already registered in `ios/tools/sync.mjs`:**
  - `tools/make-words.mjs --check` and `tools/fixtures/make-fixtures.mjs --check`, with `--update` passing no
    arguments.
  - Create the tools at those paths. `--full` is passed through.
  - The `exports` check turns on once `Rules/Tables.generated.swift` exists. Today it lacks only the 14 tables.
- **Your lint file.** Add `ios/tools/lint/rules-words.mjs`, exporting `rules` (see `tools/README.md`). The core `han`
  rule already reads `\u{...}` escapes.
- **Fixtures.** `Tests/StillburnRulesTests/Fixtures/README.md` keeps the folder alive; replace it or keep it.
  `KeysTests.swift` is S0's; leave it or fold it in.

### B (Flow & oracle)

- **Boot.** main.js goes in `Scripts/Boot.swift`, not `Main.swift` (departure 1). The placeholder `boot()` runs doors
  (guess `.work`), then shadows, then park.
- **Asking.** `doors` and `shadows` are ported with markers:
  - `asking.js#doors 2c287550`, `#shadows ab1f3504`, `keeping.js#keepingEntry b26d0c6b`.
  - The hash is sha256 of the function text, from `async`/`function` with `export` dropped, whitespace collapsed;
    the first 8 hex.
  - Swap `S0Words`/`S0Keeping` for A's generated tables and delete them.
- **Replacing S01.**
  - When F01a-p land, delete `walks/S01.json` and `ios/S01.ios.txt`.
  - Adapt `WalkTests` and `KillTests`: S0 runs every walk on NullAPI, so web walks need TapeAPI.
  - `everyPromptOfEveryWalk` covers single-launch walks only, with a "start again" resume.
- **Walk runner.** Read `WalkRunner.swift` before changing the policy:
  - control steps (`sheet`, `phase`, `tick`) apply at the next prompt;
  - a `sheet` defers the prompt under it until the sheet closes;
  - a parked prompt consumes only controls;
  - the dwell rules are in `WalkPolicy.swift`.
  - `WalkPolicy+Gestures.swift` throws `notPorted` until you write it.
- **Transcript.** Item numbering is `#<order on its screen>`. Chosen buttons and hidden cards are state, not lines.
  The `hint` line carries `@<show time>`.
- **Registered in sync:** `tools/script-map.mjs --check` and `tools/walk/run.mjs --check` (`--update` runs
  `--all`; it is slow, so it runs only with `--walks`).
- **Lint.** It bans in `Scripts/`: `Task {`, `Task.detached`, `async let`, task groups, `DispatchQueue`, `Date()`,
  `Calendar.current`, `print(`, and a bare `catch {}`. Use `spawn`, `value(of:within:)`, `first` and `s.day`.
- **Test helper.** `Harness.swift` in FlowTests drives the Stage on virtual time.

### C (Platform, server & store)

- **FlowHost** is a skeleton you take over. It has start, restart (cancel, await, clear, `relaunch`, new Flow),
  scene, dayTick, openMenu, cancel and stop. Add bootstrap, flush, unfinished purchases, the night check and the
  disclosure timer.
- **Stubs that keep their parts.** The inits of Outbox, SessionBootstrap and PurchaseCoordinator store their parts and
  their methods trap. `Outbox.backoff`, `Outbox.maxAge` and `FinishRule.finishReasons` are real.
- **Wire.**
  - `RequestLog` has S0's `append` and `observe`; WalkRunner turns each entry into an `api` line. Keep that hook.
  - `HTTPStillburnAPI` and `Tokens` are stubs.
  - `FilePhoneStore(directory:)` is declared.
- **Placeholders and S0 tests.** `Tests/StillburnWireTests/Contract/README.md` holds the folder; copy the fixtures in.
  `WireSkeletonTests.swift` is S0's.
- **Phone-store lines.** `LoggedPhoneStore` (TestSupport, internal) writes the `store <keys>` lines; `clear()` writes
  `store clear`.

### D (Look & shell)

- **Placeholders to replace:**
  - `StillburnSnapshots/main.swift` and `StillburnDesk/main.swift` exit 1. Desk shows the `#if DEBUG` TimeTravel
    wiring; the Release nm check depends on it staying DEBUG-only.
  - `make-icon.sh` fails until Snapshots has `--icon`.
- **The app target.** `ios/Stillburn/StillburnApp.swift` still calls the deleted `EveningReminder` and the old
  `StillburnRoot()`. It will not build in Xcode until you rewrite it per 2.4.
- **StageView** is the S0 dispatcher: an exhaustive switch where every case draws `Placeholder` and names your view in
  a comment. Keep the switch and replace the bodies.
- **Kit files from S0:**
  - `StageTime.swift`: the environment keys, hand-written, no `@Entry`.
  - `Metrics.swift`: real.
  - `Palette.swift`, `Faces.swift`: stubs.
  - `AppModel`, `StillburnRoot`: minimal.
  - `Platform/iOS/Haptics.swift`: a placeholder, there so `--ios-typecheck` has a file. Its header names
    `Platform/Haptics+System.swift`, your adapter in 2.2, which S0 did not create.
- **Your lint file.** Add `ios/tools/lint/rules-look.mjs`. `#if os(iOS)` is allowed only under
  `Sources/StillburnKit/Platform/`.

### E (Scenes, effects & gestures)

- The Models are stubs (`HazeGrid.need = 0.55`), and so is `Scenes/MarkImage.swift`.
- `Resources/Art/.gitkeep` keeps the `.process` folder alive.

### The lead

- **Commit.** Commit the deletions and additions together (2.4: "S0 deletes in one commit").
- **Doc fix.** Update section 2.2 for `Boot.swift`.
- **Register.** `DEVIATIONS.json` is yours, with 25 entries.
  - Each entry has `kind` (view/tooling), `transcript`, `walks` and `pending` (Q13, Q45, Q5/14/39/40).
  - Section 7 puts the register at `Walks/DEVIATIONS.json`; this is that file.
- **Toolchain.**
  - Every script that runs swift must export `DEVELOPER_DIR` and `SDKROOT` itself, as `test.sh` does.
  - The new swift-build backend puts products under `.build/out/Products/{Debug,Release}`.
  - `swift build -c release --show-bin-path` reports them correctly, so the nm line works unchanged.

## Incidents

- **An empty python3 call.** Early in the build I ran an empty `python3 - <<'EOF'` without `DEVELOPER_DIR`.
  - It printed Xcode's licence warning and ran nothing.
  - No licence was accepted, and python3 has not been used since. Every tool is node.
- **CJK characters in `rules-core.mjs`.**
  - The `han` rule's regex held its ranges as literal CJK characters, not as `\uXXXX` escapes. The lint checks Han in
    Swift files only, so nothing flagged it.
  - My final non-ASCII scan of every changed file found it. I rewrote that line as numeric code-point ranges and re-ran
    the probe: raw and escaped Han in Swift are still caught.
  - No changed file now holds a Han character. Every non-ASCII character left is a typographic one (an ellipsis, the
    section sign, a middle dot, curly quotes, a dash) inside a Swift doc comment.
- **Public repo:**
  - No hostnames, deploy details, provider names or keys in any changed file; I scanned for them.
  - The only address is 127.0.0.1.
  - There are no URLs: only the lint's host allowlist (Apple's, the help directory, the loopback) and a
    `https://<API_BASE_URL>` placeholder in a lint comment.

## Review fixes

All 52 reviewer findings (`fix/findings.json` 0-51) were checked against the code and architecture.md. Labels are
by lens: A1-A7 (0-6), B1-B8 (7-14), C1-C10 (15-24), D1-D7 (25-31), E1-E10 (32-41), H1-H7 (42-48), SF1-SF3 (49-51).

- **Verdict:** 51 are real; C8 is partly real (its premise missed `ScreenKind.err`). None is rejected.
- **Where the fix lives:** 45 are fixed in the working tree. Seven are plan or doc problems (C1, C10, E4, E7, E8, E9,
  H6); each has an amendment below, plus code or comment support where that helps. A4 also has a doc half
  (REMEDY_KEYS).
- **Overlaps:** several findings are one problem seen from different lenses, and share one fix: B5/E2/SF1/D3 (the
  gesture channel), B7/E3 (effects), D1/E1 (the dispatcher), C9/D4 (platform stubs), A2/H7 (han scope).
- **Scope:** every change is in S0's files or the stubs S0 created. Nothing in web/, server/, docs/, AGENTS.md or
  the local agent folder was edited, and nothing was committed.

### Stream A lens

- **A1 (0) Help lines: fixed.**
  - `HelpLine` is `{what, service, href}`, as CRISIS.lines holds them: three are `sms:` links with a body, and
    `other` points at the help directory.
  - `Where.emergency(for:)` returns CRISIS.emergency. The first number is the one the call row dials; the list is
    empty for `other`.
  - The content is `.helpLines(country:lines:emergency:)`, and `LinkTarget.href(String)` opens a line as written.
- **A2 (1) Han in generated files: fixed.** `han` now covers:
  - Swift;
  - generated and test data: `*.generated.*` and `StillburnKit/Tests/**`;
  - shipping text: `Stillburn/`, the Xcode project, and the Kit's resources (the OFL font licences excepted).
  - The lint also reads `.strings`, `.xcstrings` and `.stringsdict`. A planted probe confirms each.
- **A3 (2) The photos usage string: fixed.** DEVIATIONS.json gains `photos-add` (view, no transcript, no walks), so
  A's `// native: photos-add` in NativeWords passes sync. The register now has 26 entries.
- **A4 (3) The sync exports check: fixed.** It now accepts `func|let|var|case|enum|struct|class|typealias`, so a
  table emitted as a caseless enum with a subscript passes. REMEDY_KEYS missing from 4.1's list is a doc amendment.
- **A5 (4) Han ranges against the JS tests: fixed.** Two rules now:
  - Ideographs and kana are banned everywhere, raw or escaped.
  - The ideographic space, CJK punctuation and fullwidth forms may appear only as escapes (`\u{...}`, `\uXXXX`, or
    decoded surrogate pairs). They are allowed in `StillburnRules/JS`, `StillburnRules/Safety` and the rules tests,
    where the JS whitespace set and the safety normalisation are tested. Raw, never.
- **A6 (5) DayKey: fixed.** It now follows rules.js parseDayKey with Date.UTC:
  - the format is exactly `dddd-dd-dd` in ASCII digits;
  - the year is 100...9999, because Date.UTC maps years 0-99 to 1900+;
  - month lengths follow the proleptic Gregorian calendar;
  - `epochDay` (days from 1970-01-01) drives `daysBetween`;
  - no Foundation calendar is used.
  - The new test `dayKeysParseAsTheWebDoes` has 14 cases, each checked in node.
- **A7 (6) Glyphs facade: fixed.** `StillburnRules/Glyphs/Glyphs.generated.swift` is a placeholder for make-words.mjs.
  It declares `Glyph`, `GlyphCircle`, `OBJECT_SVG[WarmObject]` and `SEAL`, with glyphs.js's values, so D and E compile
  before A lands. A regenerates it.

### Stream B lens

- **B1 (7) The sheet step: fixed.**
  - `{"sheet": "keeping"}` opens the corner sheet through `FlowHost.openMenu()`. That call now returns the menu's
    `Spawned<Void>`, and reuses a menu that is still running.
  - The prompt under the sheet is answered only after the menu's run ends, with its dwell counted from then.
  - `openKeeping` has an S0 placeholder with a Close button. Other sheets fail to decode as a step.
  - Test: `aSheetStepWaitsForTheSheetToClose`.
- **B2 (8) A restart ends the launch: fixed.**
  - `FlowHost.restarting` is set for the whole of `restart()`, and a second `requestRestart` is ignored.
  - `stop()` takes `main` and `menu` out first, then cancels and awaits both.
  - While restarting, the runner does not read main's end as the launch's end.
  - Test: `aRestartIsNotTheEndOfALaunch` (one relaunch, two parks).
- **B3 (9) kill() and the sheet: fixed.** `kill()` now:
  - cancels the runner's timers and drops the deferred prompt and the sheet run;
  - calls `host.cancel()` (main and menu) and the new `stage.cancelAll()`;
  - awaits `host.stop()`, then yields until the ledger has no live or blocked task.
  - Test: `aKillWithTheSheetOpenLeavesNothing`.
- **B4 (10) Park beside resting's button: fixed.** A launch is parked when a `.parked` prompt is open, no answer is
  left and nothing waits on the sheet, whatever buttons stay live beside it. Test: `aParkBesideAStandingButtonIsAtRest`.
- **B5 (11) Gestures took one reply: fixed** (together with SF1, E2 and D3).
  - The Stage has a gesture channel. `GestureEvent` is `{down, up, progress(Double), pick(Int)}`, and
    `Stage.press(_:_:)` hands each event to the prompt's handler.
  - `hold(_:ms:accumulate:hint:onDown:onUp:onProgress:)` and `ask(_:onEvent:)` take handlers. `HoldHint` is a class
    with `down`, `up` and `clear`.
  - `WalkPolicy.steps` returns `[WalkStep]`: events, then exactly one reply. The runner schedules each step at its
    time.
- **B6 (12) Content and Flag: fixed.** One pass against the web's element inventory:
  - `Stage.update(_:to:)` is logged as `update #n <signature>`, only when the signature changes.
  - New flags: has-lift, taken, closeup, flicker, idle, glint, done, lifted, tonight.
  - LampLook is split into orb, meta and `.nights(lit:)`.
  - `.guardianName(name:deva:)` is separate from the seal's bija.
  - FieldSpec gains `initial` and `minWords`; Voice gains `.matter`.
- **B7 (13) Effects: fixed** (together with E3).
  - `.flare(item:use:star:at:)`: each `FlareUse` names a web call site with its colour, radius and duration (the
    cinnabar stamps, the gold vow, eye, gift, star and so on).
  - `.dissolve(item:words:to:at:style:)`: `DissolveStyle` is plain, gift or vow, each with its colour, its duration
    (2200, 1900, 2000 ms) and its stagger.
  - `.spin`, `.zoom` and `.knot` carry ms. `lifetime` lets scripts wait where the web awaits.
  - Test: `effectsAreNamedTimedAndForgotten`.
- **B8 (14) Transcript numbers: fixed.** `JSNumber.format` implements ECMAScript Number::toString: shortest
  round-trip digits, exponent form from 1e21 up and below 1e-6, `e+`/`e-`, and -0 written as 0. Test: 21 values checked in node.

### Stream C lens

- **C1 (15) C's gate cannot be met before B: real, a plan fix.** The amendment below splits C's gate. Code that lets
  C land its own part on S0:
  - the walk's buy and approve steps;
  - `Services.verify`;
  - `Live.swift`;
  - the runner's API factory.
- **C2 (16) Purchases in walks: fixed.**
  - `WalkAnswer.Buy` is `{product, outcome}`; a bare outcome string still means pack one.
  - The runner answers `.buy` by calling `purchases.buy(product, account: me.accountToken)` in a tracked task, and
    replies `.bought(outcome)` at +1200.
  - The `{"approve": {}}` step calls `FakePurchases.approvePending()` (a C stub).
  - `Services.verify: (SignedPurchase) async -> VerifyOutcome` defaults to keep ("no verifier").
  - `buy` is off B's gesture list.
  - Tests: `aBuyGoesThroughThePurchases` and `walkBuysNameAPackAndOnlyKeepingOpensFromAStep`.
- **C3 (17) A lapsed lamp: fixed.** `PastLamp.outcome` is now a `PastOutcome` (`returned`, `tied`, `lapsed`,
  `unknown`), decoded leniently, with `init(CloseOutcome)`. CloseOutcome stays for CloseRequest.
- **C4 (18) Live walks: fixed.** `Sources/StillburnWalk/Live.swift` (C's) declares:
  - `LiveWalks.all`: F02, F07, F14, N02, P01;
  - `main(_:)`, which takes `--live` and `--all-live` (on S0 it prints "not built yet" and exits 2);
  - `walkAPI(for:day:clock:log:)`, which returns NullAPI on S0.
  - main.swift dispatches to it first and builds every walk's API through it.
- **C5 (19) FakeServer construction: fixed.** `WalkRunner(walk:makeAPI:phone:outbox:purchases:tokens:requestLog:)`
  calls `makeAPI(day, clock)` with the runner's own day and clock. The `api:` init remains as a convenience.
- **C6 (20) Outbox: fixed.** `Outbox.attach(phone:)`, and FlowHost.init calls it. The doc comment says Services built
  without a FlowHost must attach it themselves.
- **C7 (21) Reconcile: fixed as a stub.** `Reconcile.apply(_:phone:outbox:day:)`, marked `// native: reconcile`. Its
  doc comment describes the adopted lamp's StoredReading: the DTO fields copied, her words empty, the rest nil, plan
  `.plain`. A lapsed lamp is archived.
- **C8 (22) err-retry: partly real.**
  - The error screen is already known by its kind, `ScreenKind.err`, so no copy matching is needed.
  - But no named signal existed for FlowHost. `Stage.showsError` now says whether the top screen is `.err` and has not
    left. Test: `theErrorScreenIsKnown`.
- **C9 (23) Platform adapters: fixed** (together with D4). Stubs with the inits App/Live.swift calls; each body traps
  with "stream C":
  - `StoreKitPurchases()`, under `#if canImport(StoreKit)`;
  - `KeychainTokenStore()`;
  - `SystemLinks(base: URL)`;
  - `SystemStorefront()`;
  - `Platform/iOS/OpenURL`.
- **C10 (24) The ReadingSlotsDTO rename: real, no code change.** It is departure 24 below and a §2.2/§3.6 amendment.

### Stream D lens

- **D1 (25) Who owns each dispatcher case: fixed** (together with E1).
  - StageView.swift keeps only `StageView` (the time source) and `ItemView`, the exhaustive Content-to-view switch.
  - Each case names a view with the init `(stage:item:t:)`, in its owner's file. S0 created all 27 view stubs (16 D,
    11 E); each draws the Placeholder.
  - The frame moved to D's `Primitives/StageBody.swift`: StageFrame, ScreenView, ScreenFade, Ease and Placeholder.
- **D2 (26) Actions a view may call: fixed.**
  - `\.stageActions` holds `StageActions`: `openMenu`, `open(LinkTarget)`, and `buy(ProductID) async -> BuyOutcome`.
    The defaults are no-ops, for snapshots and Desk.
  - AppModel fills it. `open` calls `services.links.open`. `buy` calls `services.purchases.buy` with
    `me.accountToken`, and returns `.failed` when there is no account.
  - StillburnRoot injects it, and CornerView uses it.
- **D3 (27) The checkpoint hook: fixed.**
  - The hook is `checkpoint: ((Prompt, Stage, WalkMoment) -> Void)?`. `WalkMoment` is `settled`, `answering` or
    `named(String)`.
  - `settled` comes at arm + 400 ms (for a park, posted + 400). `answering` comes just before each reply. `named`
    comes at the walk's named checkpoints, with progress set to the checkpoint's value and then restored.
  - Parked prompts are included. `Stage.setProgress` is unlogged.
  - Test: `snapshotsAreCalledAtRestAndBeforeEachAnswer`, which also checks that the hook leaves the transcript as it
    was.
- **D4 (28) App/Live.swift cannot compile alone: fixed.** The same change as C9.
- **D5 (29) Kit names that shadow Flow: fixed.**
  - Kit views carry a `View` suffix where the bare name would shadow, for example `LinksView`. The dispatcher's
    comments name the types.
  - `type-names` now flags, in the Kit and the app target, any type named like a top-level public type of Rules,
    Wire or Flow. The list is collected from the sources.
  - `Theme/Motion.swift` must not declare `Motion` (doc amendment).
- **D6 (30) The ShareSheet platform switch: fixed.** `Platform/ShareSheet+System.swift` (D's) holds the
  `#if os(iOS)` switch in `SystemShare`. `Primitives/ShareSheet.swift` draws `SystemShare(png:done:)`.
- **D7 (31) The privacy cover: fixed.** `AppModel.covered` is `public private(set)`. It is set in init and after every
  `host.scene(_)` call, so SwiftUI sees the change.

### Stream E lens

- **E1 (32) No slot for scenes, layers or positions: fixed** (together with D1).
  - StageFrame stacks map-look 1.7's layers: Ground, Dust, the screens, Particles (`.plusLighter`), Grain at .06, and
    the sheet. The layer stubs are in `FX/`.
  - `ItemBoundsKey` publishes every item's frame. The particle layer receives them as `[Int: CGRect]`.
- **E2 (33) Progress, the hold hint, act checkpoints: fixed.** The same changes as B5 and D3.
- **E3 (34) Effect parameters: fixed.** The same change as B7. FlareUse and DissolveStyle carry map-look 4.5's
  colours, radii and durations, and the flare takes a star or a point.
- **E4 (35) Two Seal.swift files: real, a doc fix.** S0 created only `Scenes/Seal.swift` (SealView). Its header sends
  the act to `Scenes/Acts/SealAct.swift`.
- **E5 (36) Theme stubs trap: fixed.**
  - Palette now has named values for the tokens, the ground gradient, the sheet, and the light colours (orb, star,
    door, gold, glint, flare, vow light, ash, knot line, haze).
  - Faces falls back to system faces until D registers the fonts.
  - Nothing in the theme traps.
- **E6 (37) RingDrag.spin: fixed.**
  - The spin is now `RingSpin.plan(fromDeg:target:velocity:reduced:)` in StillburnFlow, so the flow and SkyRing share
    it. It implements fx.js's spin math; `theRingSpinsAsTheWebSpins` checks five vectors taken from fx.js.
  - `Reply.velocity(degPerMs:releaseDeg:)` and `Motion.spin(fromDeg:toDeg:)` carry its inputs and result.
  - RingDrag keeps only the drag.
- **E7 (38) MarkImage needs A: real, a doc fix.** MarkImage's header now says it needs A (`Rules.mansionName` and
  `Compose.markOf`). Until A lands, its tests build the glyph by hand. The golden is E's own reviewed render.
- **E8 (39) No trace vectors: real, a doc fix.** tools/README lists `vectors/` (E's) for vectors generated from the
  web, such as the trace (mark.js giveMark, lines 216-262).
- **E9 (40) A11yTests outside E's glob: real, a doc fix.**
- **E10 (41) Gift words stay in memory: fixed.**
  - FXQueue numbers its posts, and drops finished ones at each post and each take. Of the lasting kinds, it keeps only
    the latest of each.
  - `take(since:)` blanks a dissolve's words once it has handed them to the particle layer.

### Hygiene lens

- **H1 (42) Flaky test: fixed.** Every StillburnAPI requirement is now `nonisolated(nonsending)`. Calls run on the
  caller's actor up to their first suspension, so they keep their order.
  - Before: about one run in seven failed.
  - After: 40 suite runs in a row passed, and every test.sh run since.
- **H2 (43) imports: fixed.** An access level (`public import`, `internal import`) no longer hides a banned SDK.
- **H3 (44) ip-literal: fixed.** It now catches an address followed by a full stop, and `::`-compressed IPv6.
  `::1` and `::` are allowed.
- **H4 (45) key-shaped: fixed.** It flags a long value given to anything named like a key, secret, token or password,
  typed or not.
  - In code, the value must be a string literal. In config files, a bare value counts.
  - UUIDs are excluded.
- **H5 (46) scripts-concurrency: fixed.** It now also bans `Task(priority:)`, `Task<...> {`, `Task.sleep`, `Date.now`
  and `Calendar.autoupdatingCurrent`.
- **H2-H5 probe:** the planted-violation probe gives 24 findings across six rules: han 7, scripts-concurrency 5,
  key-shaped 4, ip-literal 4, type-names 2, imports 2. Its allowed cases (loopback, UUIDs, permitted escapes) stay
  clean.
- **H6 (47) Commit hygiene: real, a process fix for the lead.**
  - Stage only S0's paths: `git add -A -- ios .gitignore`, then check `git diff --cached --stat`.
  - I did not add the optional ignore line. The folder's name is a model name, and the public-repo rule keeps model
    names out of every file. I added it once and reverted it, so `.gitignore` holds only S0's five lines.
  - To hide the folder, put it in the local, untracked `.git/info/exclude`.
- **H7 (48) Han in non-Swift UI strings: fixed.** The same change as A2.

### Stage-fidelity lens

- **SF1 (49) Hold and its hint: fixed, as ui.js does it** (together with B5).
  - `down` removes the hint at the press (+600).
  - `up` puts a new hint up 1400 ms after an early release. Without `accumulate`, it also puts progress back to 0.
  - The reply comes at the completion frame: `hold ms` is logged then, and progress becomes 1.
  - The script calls `hint.clear()` where the web calls `hl.clear()`.
  - Tests: `holdRemovesItsHintAtThePressAndEndsAtItsFrame`, `anEarlyReleaseBringsTheHintBack` and
    `askHandsTheScriptItsEvents`.
- **SF2 (50) The screen cross-fade: fixed.** Screens fade in and out over 550 stage ms on CSS `ease`
  (cubic-bezier .25, .1, .25, 1). Item fades use the same curve. `PaceViewTests` (D's file) holds S0's first case,
  `screensFadeOverTheWebsTimeOnItsCurve`, with values taken from node.
- **SF3 (51) Sentence trimming: fixed.**
  - `say` trims with the JS whitespace set: WhiteSpace and LineTerminator, so U+FEFF is trimmed and U+0085 is kept.
  - The set is written numerically. It switches to A's `JS.trim` once A lands.
  - Test: `sentencesTrimAsJSTrims`.

### Doc amendments for the lead (architecture.md, which I did not edit)

- **§2.2 (the file tree).** Add these files:
  - `StillburnRules/Glyphs/Glyphs.generated.swift` (A's; the S0 placeholder);
  - `Primitives/StageBody.swift` (D's). StageView.swift keeps only StageView and ItemView;
  - the view files and type names:
    - D, in `Primitives/`: SayView, Meta (MetaView), HintView, Buttons (ButtonsView), Fields (FieldsView),
      DateWheels, Doors (DoorsView), Cards (CardsView), Objects (ObjectsView), ReadingView, Packs (PacksView),
      NoticeView, HelpView, Links (LinksView), KeepingSheet;
    - D, in `App/Chrome.swift`: CornerView;
    - E, in `Scenes/`: Orb (OrbView), LampView, Seal (SealView), Hexagram (HexagramView), SkyRing, Plate (PlateView),
      Paper (PaperView), Knot (KnotView), Lights (LightsView), MarkCanvas, GiftWords;
    - E, in `FX/`: Ground, Dust, Grain and Particles;
  - `Platform/ShareSheet+System.swift` (D's);
  - `Platform/iOS/OpenURL.swift` (C's);
  - `StillburnWalk/Live.swift` (C's).
- **§2.2 (corrections).**
  - `Scenes/Acts/SealAct.swift` replaces `Scenes/Acts/Seal.swift`.
  - `Theme/Motion.swift` must not declare a type named `Motion`.
  - `Contract.swift` is not unchanged: it declares `ReadingSlotsDTO`.
- **§3.1** DayKey follows parseDayKey with Date.UTC: ASCII `dddd-dd-dd`, years 100-9999, the proleptic Gregorian
  calendar, and `epochDay`.
- **§3.4 and §4.1** Add REMEDY_KEYS to make-words' list (14 tables). Tables may be caseless enums with a subscript.
- **§3.5**
  - `HelpLine {what, service, href}`.
  - `Where.emergency(for:)`.
  - `.helpLines(country:lines:emergency:)`.
  - `LinkTarget.href`.
- **§3.6** Every StillburnAPI requirement is `nonisolated(nonsending)`. A conformer in a module without
  NonisolatedNonsendingByDefault marks its methods too. Note `ReadingSlotsDTO`.
- **§3.8 (the Stage).** Add these:
  - `GestureEvent`, `Stage.press`, `ask(_:onEvent:)`, `hold(_:ms:accumulate:hint:onDown:onUp:onProgress:)`, and the
    `HoldHint` class;
  - `update(_:to:)`, `setProgress`, `cancelAll` and `showsError`;
  - `Motion.spin(fromDeg:toDeg:)` and `Reply.velocity(degPerMs:releaseDeg:)`;
  - the Content and Flag changes listed under B6, and `LinkTarget.href`.
- **§3.9 (effects).** `FXRequest` as reshaped, plus `FlareUse`, `DissolveStyle`, `RingSpin`, `FXPost`, and
  `FXQueue.take(since:)` with its pruning.
- **§3.10**
  - `Services.verify`.
  - `FlowHost.menu`.
  - `openMenu() -> Spawned<Void>`, which reuses a running menu.
  - `restarting`.
  - `stop()` takes main and menu out first.
- **§3.11**
  - `PastLamp.outcome: PastOutcome`.
  - `Outbox.attach(phone:)`. FlowHost.init calls it; Services built elsewhere must attach it themselves.
  - `Reconcile.apply(_:phone:outbox:day:)` and the adopted lamp's StoredReading.
- **§3.12 (the Kit).**
  - The rule for views: they may call only the three StageActions, plus `stage.answer`.
  - The view names, `ItemBoundsKey`, and StageFrame's layer order.
  - The Palette names and the Faces fallbacks.
  - The platform inits: `StoreKitPurchases()`, `SystemLinks(base:)`, `SystemStorefront()` and
    `KeychainTokenStore()`.
  - `AppModel.covered`.
  - RingDrag keeps no spin.
- **§3.13 (the walk runner).**
  - `WalkStep` and `WalkPolicy.steps`.
  - `WalkMoment` and the checkpoint's signature.
  - The `makeAPI:` init.
  - `WalkAnswer.Buy {product, outcome}` and the `approve` step.
  - A sheet step opens the keeping sheet only.
  - `buy` is off B's gesture list.
  - The parked rule.
- **§5.1** The walk JSON forms: `{"buy": "pending"}` or `{"buy": {"product", "outcome"}}`, `{"approve": {}}`, and
  `{"sheet": "keeping"}`. Gesture events are timed (the press at +600, the hold's reply at its completion frame). The
  parked rule.
- **§5.2 against §6.** The checkpoint fires at three moments. §5.2's one call before the answer is the `answering`
  moment.
- **§5.4** Add the `update #n <signature>` line and the `fx` line formats, and say that numbers are written as JS
  Number::toString writes them.
- **§5.8 and §8.2** The `--all-live` set is F02, F07, F14, N02 and P01, dispatched through Live.swift.
- **§7** The register adds `photos-add` (26 entries).
- **§9 (ownership).**
  - Split C's gate:
    - at C's landing: fixtures and error map, headers, LiveTests, the FinishRule, Outbox and Reconcile tests,
      ConformanceTests on FakeServer, HostTests on the S0 boot, and PhoneStateDecodeTests on seeds and web-shaped
      JSON;
    - at the B merge: P01-P07, R01-R06, F24b, N12b, N17, "FakeServer matches every tape", the oracle dumps, and the
      live walks.
  - Add A to E's dependencies, for MarkImage.
  - Add A11y to E's test glob.
  - Give `Platform/ShareSheet+System.swift` to D and `Platform/iOS/OpenURL.swift` to C.
  - Point §9.6's trace vectors at mark.js:216-262, and give E `ios/tools/vectors/`.
- **§9.1 (the lint).** Record the changes: the han scope and its escape policy, scripts-concurrency, ip-literal,
  key-shaped, type-names shadowing, and imports with an access level. Fixtures must write U+3000 and the CJK and
  fullwidth punctuation escaped, and may contain no ideographs. tools/README already says this.

### New departures (they continue the list of 21 above)

22. StillburnAPI requirements are `nonisolated(nonsending)`.
23. The Stage has a gesture channel and ui.js's hold semantics: the hint goes at the press, and the reply comes at
    the completion frame.
24. Contract.swift's `ReadingSlotsDTO` rename. It came from S0 itself, but was not recorded before.
25. The Stage gains `update` (a new transcript line), `setProgress`, `cancelAll` and `showsError`.
26. The effects are reshaped: FlareUse, DissolveStyle, RingSpin in Flow, FXQueue serials and pruning,
    `Motion.spin(fromDeg:toDeg:)`, and `Reply.velocity(degPerMs:releaseDeg:)`.
27. The Content and Flag pass (B6): LampLook is gone.
28. HelpLine is a triple, and `Where.emergency` exists. DayKey uses no Foundation calendar.
29. `Glyphs.generated.swift` exists as a placeholder.
30. Transcript numbers go through JSNumber, and `say` trims as JS trims.
31. FlowHost gains `menu`, `restarting` and a new `stop()` order. Also new: `Services.verify`, `Outbox.attach`,
    `Reconcile.apply` and `PastOutcome`.
32. The walk runner has timed steps, three checkpoint moments, the `makeAPI:` init, buy and approve, keeping-only
    sheets and the parked rule. `WalkPolicy+Gestures` returns steps.
33. StillburnWalk dispatches `--live` and `--all-live` to Live.swift.
34. The Kit split described under D1: S0's dispatcher, D's StageBody, 27 view stubs, 4 FX stubs, ItemBoundsKey,
    StageActions, `AppModel.covered`, the platform stubs, ShareSheet+System and OpenURL. RingDrag keeps no spin.
35. Palette values and the Faces fallbacks are written in D's files by S0, so nothing in the theme traps.
36. The lint rules and the sync exports regex changed, and tools/README and StillburnKit/README describe them.
37. DEVIATIONS.json gains `photos-add`.
38. Tests: S0 wrote the first case in `PaceViewTests.swift` (D's name). It added cases to StageTests, WalkTests,
    KillTests and KeysTests, and Harness can schedule gesture events. The total is 70 (Wire 3, Rules 8, Kit 3,
    Flow 56), up from 52.

**Ambiguity choices**, each made so that every stream still compiles alone:

- **Files a stream owns.** I wrote into stub files that streams own: D's theme and StageBody, C's platform stubs, E's
  FX stubs and RingDrag, B's WalkPolicy+Gestures, C's FakePurchases and Live.swift. These are S0 stubs, so S0 may
  write them.
- **Files the lead owns.** I changed Content, Asks, PhoneState and DEVIATIONS.json; each needs the lead's review at
  commit.
- **The Placeholder's replies.** It answers `.done` for a `clicked` prompt and `.index` for a `choose`.
- **The ignore line.** The local agent folder stays out of `.gitignore` (H6).

### Final command output

All four commands ran with `DEVELOPER_DIR` and `SDKROOT` exported. Each exited 0.

```
$ ios/test.sh                                                   exit 0
sync: check: 1 ran, clean; pending: exports (A: waits for Tables.generated.swift), words (A: tools/make-words.mjs), fixtures (A: tools/fixtures/make-fixtures.mjs), script-map (B: tools/script-map.mjs); walks skipped (--walks)
lint: 159 files, 12 rules (core): clean; COPY-PENDING lines: 0 (fail only under --release)
Build complete! (2.24s)
Build complete! (3.83s)
✔ Test run with 3 tests in 0 suites passed after 0.001 seconds.    (StillburnWireTests)
✔ Test run with 8 tests in 0 suites passed after 0.001 seconds.    (StillburnRulesTests)
✔ Test run with 3 tests in 0 suites passed after 0.001 seconds.    (StillburnKitTests)
✔ Test run with 56 tests in 0 suites passed after 0.085 seconds.   (StillburnFlowTests)

$ ios/test.sh --release-check --ios-typecheck                   exit 0
(the same lines as above, then)
Build complete! (5.18s)          (swift build -c release --product StillburnDesk; the nm check found no TimeTravel)
lint: 159 files, 12 rules (core): clean          (lint --release)
(the Catalyst typecheck of Platform/iOS/*.swift prints nothing; run by hand: exit 0)

$ node ios/tools/lint/index.mjs                                 exit 0
lint: 159 files, 12 rules (core): clean; COPY-PENDING lines: 0 (fail only under --release)

$ node ios/tools/sync.mjs --check                               exit 0
sync: check: 1 ran, clean; pending: exports (A: waits for Tables.generated.swift), words (A: tools/make-words.mjs), fixtures (A: tools/fixtures/make-fixtures.mjs), script-map (B: tools/script-map.mjs); walks skipped (--walks)

$ swift run StillburnWalk S01 --diff   -> StillburnWalk: S01 matches its golden (parked)   exit 0
$ swift run StillburnWalk S01 --live   -> StillburnWalk: live walks are not built yet (stream C, architecture.md 5.8)   exit 2
```

Warnings in both logs come only from the toolchain:

- 22 `search path '.../Developer/Library/Frameworks' not found`;
- 12 for the `.../Developer/usr/lib` variant;
- 12 `arclite`.

The code itself produces no warnings and no errors. The one test literal that drew a warning,
`123456789012345680000`, now uses its exact double, `123456789012345683968`.

**Final scan of the 135 changed files:**

- No Han characters.
- No provider name, no IP address other than 127.0.0.1, and no URL; the lint's `url`, `ip-literal` and `key-shaped` rules are clean too.
- The non-ASCII characters left are typographic: the section sign, an em dash, ellipses, middle dots and curly
  quotes, all in doc comments.
