# Stillburn iOS rebuild: the architecture

Lead decision, 2026-12-10. This is the document every iOS sub-session follows.

- **What the app copies:** the web prototype in `web/`, on branch `move-star` (commit `10ea427` or later). The web is the oracle for behaviour, copy and timing.
- **Inputs read:** the six maps and the three designs in this folder:
  - maps: `map-flow-front.md`, `map-flow-back.md`, `map-logic-words.md`, `map-look.md`, `map-requirements.md`, `map-server-contract.md`;
  - designs: `design-script.md`, `design-native.md`, `design-shared.md`.
- **Prototypes used:** `proto-script/`, `tools-proposal/`, `fixtures-preview/`, `contract-fixtures/`, `swift/`, `ref/`.
- **Nothing in the repository was changed** to write this.
- **Placeholders only:** `<API_BASE_URL>`, `<LOCAL_URL>` and `<PUBLIC_SITE_URL>`. The repository is public, so no host, IP address, key, model-provider detail or deploy detail goes into code, commits, fixtures, tapes or docs.

Order of authority when documents disagree:

1. this document;
2. the maps;
3. the designs;
4. everything else.

`AGENTS.md`, `docs/v1-core-framework.md` and `docs/product-and-ui-spec.md` describe the old product. Use them only to understand the old iOS code. Two exceptions still hold from `AGENTS.md`:

- the language rules: no Chinese characters, and English renderings rather than pinyin;
- the material rules: Devanagari seed syllables, the palette and the four fonts.

**S0 has landed (2026-12-10).** The skeleton is committed on `ios-rebuild`. From now on:

- For every declaration of §3, the S0 source is authoritative. §3's code blocks are the plan it grew from, and several types grew in review (the gesture channel, effects, help lines, the walk runner's steps).
- `s0-report.md` in this folder lists S0's 38 departures, what each stream must know, and the review fixes. Read your stream's section of it before you start.
- §2.2 and §9 below are amended for S0. Where any section still disagrees with the S0 code or with `s0-report.md`, the code and the report win. Tell the lead, who fixes this document.

---

## 0. Verdict

### 0.1 Scores

Each criterion is scored 1–10, higher is better. For "Risk", 10 means the lowest delivery risk.

| Design | Fidelity | Testability | Split | Native | Maintainability | Risk | Total |
|---|---|---|---|---|---|---|---|
| **design-script** | 9 | 9 | 7 | 6 | 9 | 7 | **47** |
| design-native | 6 | 8 | 8 | 9 | 6 | 6 | 43 |
| design-shared | 7 | 7 | 8 | 7 | 7 | 6 | 42 |

**design-script**
- It ports the web's async scripts nearly line by line onto a Stage, a data model of what is on screen, with timestamps.
- A prototype under the Command Line Tools (CLT) has proved the core: a Swift transcript identical byte for byte to the web's, timestamps included, under a virtual clock.
- Copy is generated, and a script map flags stale ports, so the port keeps up with a web that the user is still editing. That is the highest fidelity and maintainability of the three.
- Its weaknesses:
  - a heavy spine, which includes a Node oracle of about 900 lines;
  - an in-process server oracle that is unproven;
  - a stage-time network deadline that shrinks under Reduce Motion;
  - a risk of a "web page in SwiftUI" feel.

**design-native**
- It is a reducer plus per-family `@Observable` models that run Beats. This gives the best native feel: unscaled network budgets, replay on background, and explicit invariants.
- It has the strongest server test kit: a local server with a fake model and minted App Store transactions.
- But no mechanical check ties its flow to the web. Each web edit has to be found and ported again by hand, and the new architecture is unproven.

**design-shared**
- Generated data, hand-ported verbs and JavaScriptCore as a differential judge give the best rules parity.
- Its flow is hand-ported with no oracle.
- It diverges from the web in places:
  - a 64×64 haze grid instead of the web's 24×32;
  - showing the notice again on a version mismatch;
  - finishing purchases only on a 200 answer.
- Reaching private tables with `node:vm` and the regex rewrite rules are fragile.

### 0.2 Base

**design-script.** The flow is about 2,200 lines of timed async JavaScript, and the user keeps editing the web while testing it. The only approach that stays right under that churn is to port the scripts mechanically and compare transcripts with the running web. Native quality is recovered with the grafts below:

- view-level native work, kept outside the transcripts;
- unscaled deadlines;
- commits shielded from cancellation;
- accessibility actions;
- haptics.

### 0.3 Grafts

| # | Graft | From | Lands in |
|---|---|---|---|
| G1 | Network budgets are never scaled by pace. The 16 s reading deadline is real time (deviation `deadline-unscaled`) | native | §3.7 `Deadline`, §7 |
| G2 | `serve-local.mjs` replaces `local-server.sh`. It runs the real `createApp` on 127.0.0.1 with a fake or absent model, and the repo's stand-in App Store (`testStore`). A `/mint` port signs test transactions. Limits are raised. One invite with 10,000 seats | native | §8.4, stream C |
| G3 | The `finish()` table splits 400 by reason (contract §4.5) and keeps 403 `account` unfinished (E6) | native, contract | §3.11 `FinishRule` |
| G4 | Named invariants run over every walk: `WordsOnlyWithConsent`, `GiftNeverLeaves`, `BirthDateNeverLeaves`, `TextNeverStored`, `PriceOnlyInShop`, `NoHanAnywhere`, `NoZodiac`, `OneLitLampOnServer`, `StepAlwaysAnswerable` | native | §5.5 |
| G5 | `aiAllowed` also needs the bundled `AI_NOTICE.version` to equal the server's, and a non-empty provider in Release | native, contract S1 | §3.10 |
| G6 | A Release build checked with `nm` for any `TimeTravel` symbol (DEBUG-only code) | native | §8.3 |
| G7 | `StillburnDesk`: a macOS window, DEBUG only, that plays the flow with the mouse on this Mac (best effort) | native | §2, stream D |
| G8 | An OCR pass over the snapshots (Vision, en-US plus zh-Hans) that fails on any Han glyph | native | §6 |
| G9 | `// COPY-PENDING` on native-only copy; `lint --release` (`ios/test.sh --ship`) fails while any remains; `--release-check` checks only the Release build (2026-12-10) | native | §4.1, §8.3 |
| G10 | `StoredLamp.local: UUID`, so the outbox and the pending lamp refer to a lamp before the server gives it an id | native | §3.11 |
| G11 | `Reconcile.plan(phone:me:today:)`: a pure function for contract A.3 | native | §3.11 |
| G12 | A conformance suite of API behaviour, run against `FakeServer` always and against the live local server with `STILLBURN_LIVE` | native | §5.8 |
| G13 | `StillburnParity`: JavaScriptCore differential fuzzing of the pure functions, 100,000 cases each. It is a tool, not a gate | shared | §4.3 |
| G14 | `Flow.commit { }`: the server-then-phone steps (`lightLamp`, `tend`, `close`, verify-then-finish) are shielded from cancellation | shared | §3.10 |
| G15 | `Where.helpCountry(storefront:zone:languages:)`: storefront first, then zone and languages (deviation `help-storefront`) | shared | §3.5 |
| G16 | Snapshot `texts.json` (every visible string per frame) and a named catalogue mapped to the 68 web reference renders | shared | §6 |
| G17 | The harness is a first-class part of the plan. The oracle sits in stream B, with an acceptance gate on day 1, so the skeleton stays small | shared | §9 |
| G18 | The lunar calendar has one entry point, `Lunar.of`, backed by a bundled table made from JavaScriptCore. Foundation's calendar is a test-only cross-check | native, words §4.4 | §3.3 |
| G19 | `test.sh` stays POSIX `#!/bin/sh` with a flag string (zsh does not word-split), and the lint is Node, not python3 | native | §8.3 |

### 0.4 Conflicts settled here (lead decisions; product decisions are not reopened)

| Topic | Decision | Why |
|---|---|---|
| Flow model | A line-by-line async script port onto `Stage`. Each script file is `extension Flow` | A mechanical web oracle, and a proven prototype |
| Lunar calendar | The app reads `LunarTable.generated.swift` (2,489 rows, 1900–2100, made by JavaScriptCore). A test walks all 73,414 days against Foundation, so an iOS ICU change is noticed. The web is unchanged unless the user decides (open question Q2) | Today's answers match Safari and the Hong Kong Observatory, and a future OS cannot move a user's mansion |
| Network deadline | `Deadline.unscaled(16_000)` for the reading. The request timeout is 20 s, above the server's 15 s model timeout | Reduce Motion must not cut the model's time in half |
| Background | `.inactive`: privacy cover, and the `LiveClock` pauses. `.background`: touches are cancelled and nothing else. `.active`: resume, flush the outbox, resend unfinished purchases, read `/api/me` and reconcile. Restart only if the civil night changed while the script was parked (the main screen, the lamp lit until tomorrow night), or when the 04:00 timer fires while parked | Same as the web mid-flow; the app re-routes overnight |
| Session token | `TokenStore`, default a file (D3 a). `KeychainTokenStore` exists but is not wired | Matches the privacy page |
| Notice-version mismatch | The AI counts as off. The notice is not shown again | Her words are never sent under a notice she was not shown |
| `finish()` | 200 → yes. 400 `purchase` with reason `bundle`, `environment`, `product`, `quantity` or `format` → yes. Any other 400 reason (`root`, `chain`, `intermediate`, `leaf`, `expired`, `key`, `signature`, `der`) → no. 403 `account` → no, retried at most daily, until server change #6. 409 `owned` → yes. 401 → no: rejoin, then retry. 429, 503, other 5xx and offline → no | Contract §4.5 for 400; E6 for 403 |
| Haze | A 24×32 sample grid, need .55, brush max(26, 10% of the width) | Web parity |
| `guardians.json` | Stays at its path, because `data/guardians.json` links to it. It is excluded from the bundle (`exclude:`) and never read by Swift, because it carries the zodiac fields. `sync.mjs` checks copy.js `GUARDIANS` bija and IAST against it | The canonical file stays, and the zodiac never ships |
| Menu everywhere (E12) | Drawn by the Kit's chrome, outside the Stage, so transcripts still equal the web's | Keeps parity |
| Tools version | swift-tools 6.2 with `.defaultIsolation(MainActor.self)` on Flow, Kit, TestSupport and the executables, in the **Swift 5 language mode** (critic R1). Rules and Wire are nonisolated | Verified today under the CLT (see §8.1, `probe-contracts/`) |
| Words | Generated Swift from copy.js; the 33 functions are hand-ported and checked by fixtures. Native-only copy lives in `NativeWords.swift` | Copy-only web edits need no Swift edit |
| Help country | Storefront first, then where.js on zone and languages | where.js says the app will use the storefront |

---

## 1. Rules every stream follows

**Hard rules, and where each is enforced:**

| Rule | Enforced by |
|---|---|
| No Chinese characters anywhere in the UI | `StringChecks` over every staged string in every walk (§5.5); lint over all Swift sources and generated words; OCR over the snapshots |
| The zodiac animal is never shown | `branchOf` is `internal` (only `chartOf` reads it); the lint bans `zodiac`, `signsLabel` and `branch` outside `Rules/Mansions.swift`; `StringChecks` has an animal-word list with a short allowlist of set phrases (§5.5) |
| The model is never called from the app | The only network client is `HTTPStillburnAPI` to `<API_BASE_URL>`; the lint rejects any other URL literal and any model SDK import |
| 18+ only | `Rules.isAdult(birth:today:)` to the day (deviation `age-day`); the year list stops at this year − 18 |
| AI consent before her words are sent | `restate` and `reading` run only when `flow.aiAllowed`; invariant `WordsOnlyWithConsent` |
| The night's words never leave the phone | The gift text is a script local only; invariant `GiftNeverLeaves` over every tape, request and `PhoneState` |
| The birth date stays on the phone | `ProfileRequest` encodes exactly `{mansion, guardian}`; invariant `BirthDateNeverLeaves` |

**Decided product rules (do not reopen):**
- definite answers, including timing;
- no daily reading;
- pay per lamp, never a subscription;
- one matter is one lamp;
- the first lamp is free;
- returning the vow is a free closing ritual, and the shop appears only then;
- night 7 not given is a free closing with no shop;
- the stars and the lot give the verdict, never the guardian;
- English renderings, never pinyin;
- modern skin over traditional bones.

**Scope:**
- Streams never edit `web/`, `server/` or `docs/`. A needed change goes to the lead as a written request: S-items, the lunar table, copy.
- The web is the only source of copy. Copy changes are made in `copy.js` by the user or the lead, never in Swift. The exception is `NativeWords.swift` (§4.1).

**Toolchain:**
- Every command runs with `DEVELOPER_DIR=/Library/Developer/CommandLineTools` and `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk` (§8).
- Xcode 27.2 is installed. Its licence was not accepted when this was written (`swift`, `git`, `python3` and `xcrun` then exited 69 without `DEVELOPER_DIR`); the user accepted it on 2026-12-10 (§10 status).
- Never run `sudo`, `xcodebuild` or `xcodebuild -runFirstLaunch`, and never download a simulator runtime. These wait for the user (§10). The iPhoneOS SDK is used only through `ios/test.sh --ios-build`.

**Git:**
- The integration branch is `ios-rebuild`, cut from `move-star`.
- Each stream works in its own worktree on `ios/<stream>`, such as `ios/a-rules-words`.
- Only the lead merges, in the order of §9.7.
- Commit messages carry no setup details, and end with the attribution line the harness gives.

---

## 2. Package, files and tools

### 2.1 `ios/StillburnKit/Package.swift` (S0 writes it; verbatim)

```swift
// swift-tools-version: 6.2
import PackageDescription

// Stillburn's logic, flow, look and harness. Builds and tests on macOS with only the
// Command Line Tools (see ios/test.sh); the iOS app target in ios/Stillburn is a thin shell.
let main: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "StillburnKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StillburnKit", targets: ["StillburnKit"]),
    ],
    targets: [
        // Pure rules and words, generated from web/js plus hand-ported functions. Foundation only, nonisolated.
        .target(name: "StillburnRules"),
        // The server contract and the HTTP client. Foundation only, nonisolated.
        .target(name: "StillburnWire", dependencies: ["StillburnRules"]),
        // The Stage, the clocks, the ported scripts, phone storage, outbox, reconcile. No SwiftUI.
        .target(name: "StillburnFlow", dependencies: ["StillburnRules", "StillburnWire"], swiftSettings: main),
        // SwiftUI: root, theme, primitives, scenes, effects, gesture models, platform adapters.
        .target(
            name: "StillburnKit",
            dependencies: ["StillburnFlow"],
            exclude: ["Resources/guardians.json"],
            resources: [.copy("Resources/Fonts"), .copy("Resources/Plates"), .process("Resources/Art")],
            swiftSettings: main
        ),
        // Walk runner, tape and fake server, fake purchases, memory stores, checks.
        .target(name: "StillburnTestSupport", dependencies: ["StillburnFlow"], swiftSettings: main),
        .executableTarget(name: "StillburnWalk", dependencies: ["StillburnFlow", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnDesk", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnParity", dependencies: ["StillburnRules"]),
        .testTarget(name: "StillburnRulesTests", dependencies: ["StillburnRules"], resources: [.copy("Fixtures")]),
        .testTarget(name: "StillburnWireTests", dependencies: ["StillburnWire", "StillburnTestSupport"],
                    resources: [.copy("Contract")], swiftSettings: main),
        .testTarget(name: "StillburnFlowTests", dependencies: ["StillburnFlow", "StillburnTestSupport"],
                    resources: [.copy("Walks")], swiftSettings: main),
        .testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
    ],
    // Swift 5 language mode (critic R1): the brief's rule, and the app target is SWIFT_VERSION 5.0 too.
    // Default isolation and NonisolatedNonsendingByDefault work in this mode (probe-contracts/).
    swiftLanguageModes: [.v5]
)
```

Checked on this Mac today with a scratch package, `_verify62/` in this folder:

- tools 6.2 with `.defaultIsolation(MainActor.self)` and `NonisolatedNonsendingByDefault`;
- `.copy` resources, plus an `exclude:` that kept the excluded JSON out of the bundle;
- an executable rendering a SwiftUI view through `ImageRenderer`;
- swift-testing with the CLT flags.

All four work. One linker warning, "search path ... not found", is harmless.

Checked again by the critic in **Swift 5 language mode** (`probe-contracts/`, the same target graph and settings in
miniature): it builds; swift-testing runs; a test starts `node` through `Process` (`/usr/bin/env node`, PATH
inherited); `Flow.commit`'s shielded task finishes after its caller is cancelled; `ImageRenderer` runs inside a test;
`swift build -c release` drops every `#if DEBUG` symbol (`nm` finds 16 `TimeTravel` symbols in debug, 0 in release),
and a release executable keeps unreferenced public symbols, so the `nm` check of §8.3 is meaningful. In Swift 5 mode
concurrency mistakes are warnings, so the rules in 3.6 (nonisolated conformers) and the `Scripts/` bans carry that
weight.

Not verified: a SwiftUI window launched by `swift run` (StillburnDesk). It is best effort, and nothing depends on it.

### 2.2 Sources

The owner is in brackets: S0 is the skeleton; A to E are the streams of §9. "gen" marks a generated file, never edited by hand.

```
ios/StillburnKit/
  README.md                                   [S0] how to build, test, walk, snapshot on this Mac; no hosts
  Package.swift                               [S0]
  Sources/
    StillburnRules/
      Keys/Keys.swift                         [S0] enums + DayKey + LenientEnum, moved out of the contract file (3.1)
      JS/JS.swift                             [A]  JS string and number semantics (3.2)
      JS/JSRegex.swift                        [A]  JS RegExp (no u flag) on NSRegularExpression
      Days/Civil.swift                        [A]  civilOf, local clock fields, never Calendar.current
      Days/Lunar.swift                        [A]  Lunar.of: the only door to the Chinese calendar
      Days/LunarTable.generated.swift         [A gen] packed 2,489-row month table, 1900-2100
      Days/FoundationLunar.swift              [A]  cross-check only (tests, StillburnParity)
      Rules/Rules.swift                       [A]  facade: the 49 rules.js exports (3.3)
      Rules/Lot.swift, Rules/Nights.swift, Rules/Between.swift, Rules/Moon.swift, Rules/Doors.swift  [A]
      Rules/Compose.swift                     [A]  reading.js compose, actNight; asking.js markFor; mark.js markOf (pure)
      Rules/NativeRules.swift                 [A]  // native: age-day  isAdult, birthYears
      Rules/Tables.generated.swift            [A gen] every rules.js table export by its JS name (R20): MANSIONS, MANSION_STARS,
                                                   GUARDIAN_KEYS, KIND_NAMES, TRIGRAMS, GRADES, DOORS, DOOR_NAMES, SHADOWS, BLOCK_NAMES,
                                                   REMEDY_KEYS, OBJECT_REMEDY, ACT_NIGHTS, GOOD_BETWEEN; sync checks 49 = functions + tables
      Words/Words.generated.swift             [A gen] every copy.js export as typed Swift (3.4)
      Words/Copy+Functions.swift              [A]  the 33 copy functions, hand-ported, `// js:` marked
      Words/InlineWords.generated.swift       [A gen] literals from the screen modules (map-flow-front App. B)
      Words/NativeWords.swift                 [A]  copy the web lacks; each entry `// native: <id>`, `// COPY-PENDING` until approved
      Safety/Safety.swift                     [A]  flagsCrisis, normalised
      Safety/SafetyPatterns.generated.swift   [A gen]
      Safety/Bounds.swift                     [A]  declineOf
      Safety/BoundsPatterns.generated.swift   [A gen]
      Where/Where.swift                       [A]  countryOf, helpCountry, help lines
      Glyphs/Glyphs.generated.swift           [A gen] OBJECT_SVG paths, seal geometry, eye points, syllables
    StillburnWire/
      Contract.swift                          [S0] swift/StillburnAPIContract.swift from UserDTO on; declares ReadingSlotsDTO (S0 departure 24)
      StillburnAPI.swift                      [S0] protocol, APIFailure, TokenStore, SessionPolicy, ClientInfo (3.6)
      HTTPStillburnAPI.swift                  [C]
      Tokens.swift                            [C]  FileTokenStore, SessionToken helpers (MemoryTokenStore is S0's, in StillburnAPI.swift)
      RequestLog.swift                        [C]
    StillburnFlow/
      Stage/Clock.swift                       [S0] StageClock, Ledger, LiveClock, VirtualClock, Pace, Deadline (from the prototype)
      Stage/DayClock.swift                    [S0] DayClock, SystemDayClock, TimeTravel/ShiftedDayClock (#if DEBUG)
      Stage/Stage.swift                       [S0] the Stage (from the prototype, grown to 3.8)
      Stage/Screen.swift, Stage/Item.swift    [S0]
      Stage/Content.swift                     [S0] every Content case + signature (3.9); changes only through the lead
      Stage/Asks.swift                        [S0] Ask, Reply, Prompt, PromptID; changes only through the lead
      Stage/Line.swift, Stage/Spawned.swift, Stage/Transcript.swift, Stage/FX.swift   [S0]
      Flow.swift                              [S0] Flow context, forwarding primitives, me cache, aiAllowed, background, commit
      Host/FlowHost.swift                     [S0 skeleton, then C]  lifecycle without SwiftUI: start, restart, scene, dayTick (3.10, R5)
      Services.swift                          [S0] Services, Haptics, Links, Storefront, Purchases + value types (3.10)
      Store/PhoneState.swift                  [S0] PhoneState and its parts (3.11); changes only through the lead
      Store/PhoneStore.swift                  [S0] protocol; [C] FilePhoneStore below it in the same folder
      Store/FilePhoneStore.swift              [C]
      Store/Outbox.swift                      [C]
      Store/Reconcile.swift                   [C]
      Store/SessionBootstrap.swift            [C]
      Store/PurchaseCoordinator.swift         [C]  FinishRule, verify loop
      Scripts/Boot.swift                      [B]  main.js (never Main.swift: SwiftPM makes a target holding any main.swift an executable)
      Scripts/Opening.swift                   [B]  opening.js
      Scripts/Asking.swift                    [B]  asking.js
      Scripts/Consent.swift                   [B]  consent.js
      Scripts/Paywall.swift                   [B]  paywall.js
      Scripts/Help.swift                      [B]  help.js
      Scripts/Reading.swift                   [B]  reading.js (flow parts; compose is in Rules)
      Scripts/Clearing.swift                  [B]  clearing.js
      Scripts/Mark.swift                      [B]  mark.js (flow parts; drawing is in Kit)
      Scripts/Lamp.swift                      [B]  lamp.js
      Scripts/Keeping.swift                   [B]  keeping.js
      Scripts/Native.swift                    [B]  every deviation function, `// native: <id>`
    StillburnKit/
      App/StillburnRoot.swift                 [D]  public entry for the app target
      App/AppModel.swift                      [D]  thin wrapper: ScenePhase -> FlowHost.scene, menu (3.12, R5)
      App/PrivacyCover.swift, App/Chrome.swift (menu entry everywhere), App/DebugPanel.swift (#if DEBUG)   [D]
      App/Live.swift                          [D]  builds the live Services (HTTP, files, StoreKit, system clock)
      Theme/Palette.swift, Theme/Faces.swift, Theme/Metrics.swift, Theme/Motion.swift   [D]  (Motion.swift declares no type named Motion)
      Primitives/StageView.swift              [S0] only StageView (time source) and ItemView, the exhaustive switch Content -> named view
      Primitives/StageBody.swift              [D]  StageFrame (map-look 1.7 layers), ScreenView, ScreenFade, Ease, Placeholder
      Primitives/StageTime.swift              [S0] environment keys: stageTime, metrics, access, renderMode (R8, R9)
      Primitives/{SayView,BalancedText,HintView,Buttons,Fields,DateWheels,NoticeView,HelpView,ReadingView,
                  KeepingSheet,Doors,Cards,Objects,Packs,Links,Meta,ShareSheet}.swift   [D]  snapshot faces under \.renderMode (R9)
      Scenes/{SkyRing,Plate,Orb,LampView,Seal,CentredGlyph,Hexagram,Knot,Lights,Paper,GiftWords,MarkCanvas,
              MarkImage}.swift               [E]
      Scenes/Acts/{Burn,SealAct,Untie,Lamp,Sendoff,Callback}.swift   [E]  (SealAct, not Seal: one target cannot hold two Seal.swift)
      FX/{Particles,Dust,Grain,Ground,Embers,Flare,TextSampler}.swift   [E]
      Models/{RingDrag,HazeGrid,TraceModel,HoldTracker,EyesModel,A11yReplies}.swift   [E]  pure, unit-tested
      Platform/StoreKitPurchases.swift        [C]  #if canImport(StoreKit)
      Platform/KeychainTokenStore.swift       [C]  D3 (b), not wired
      Platform/SystemLinks.swift, Platform/SystemStorefront.swift   [C]
      Platform/Haptics+System.swift           [D]  adapts Platform/iOS/Haptics.swift; SilentHaptics elsewhere
      Platform/iOS/Haptics.swift, Platform/iOS/ShareController.swift, Platform/iOS/FieldTraits.swift   [D]  #if os(iOS), Apple imports only (R16)
      Platform/FieldTraits+System.swift       [D]  keyboard, capitalisation, content type on iOS; nothing on macOS
      Platform/iOS/OpenURL.swift              [C]  #if os(iOS) UIApplication.open for SystemLinks (R16)
      Platform/ShareSheet+System.swift        [D]  the #if os(iOS) switch behind ShareSheet (SystemShare)
      Resources/Fonts/**                      [kept in place] 5 TTF + 4 OFL texts (served by the server too)
      Resources/Plates/*.jpg                  [kept in place] 8 plates (served by the server too)
      Resources/guardians.json                [kept in place, excluded from the bundle]
      Resources/Art/{seal-rings,seal-disc,grain-tile}@2x.png, @3x.png   [E] from ref/assets in this folder
    StillburnTestSupport/
      WalkRunner.swift                        [S0] the prototype's ScriptedRun grown to 3.13
      Walk.swift                              [S0] the walk JSON model (5.1)
      WalkPolicy.swift                        [S0] dispatch + tap/choose/clicked/text; [B] WalkPolicy+Gestures.swift
      WalkPolicy+Gestures.swift               [B]  hold, breath, take, dates, wipe, eyes, ring, trace, swipe, gather, keep, buy
      TapeAPI.swift, Tape.swift               [B]
      FakeServer.swift, FakePurchases.swift   [C]
      MemoryStores.swift                      [S0] MemoryPhoneStore, MemoryOutboxStore
      Nulls.swift                             [S0] NullAPI (events logged, everything else offline), NoPurchases
      WalkDayClock.swift                      [S0]
      StringChecks.swift, Invariants.swift    [B]
    StillburnWalk/main.swift                  [B]  `swift run StillburnWalk <id> [--diff] [--structure]`; [C] Live.swift adds --live
    StillburnSnapshots/                       [D]  main.swift, Catalog.swift, Sheet.swift, Pairs.swift, Checks.swift, OCR.swift
    StillburnDesk/main.swift                  [D]  DEBUG window: StageView + DebugPanel + walk replay (best effort)
    StillburnParity/                          [A]  main.swift, JSOracle.swift (JavaScriptCore), Generators.swift
  Tests/
    StillburnRulesTests/                      [A]  CalendarTests, KindsTests, LotTests, NightsTests, TonightTests,
                                                   ReadingTests, CopyTests, CivilTests, MoonTests, SafetyTests,
                                                   BoundsTests, WhereTests, GlyphsTests, JSTests, JSON.swift
      Fixtures/                               [A gen] the 14 files of 4.2
    StillburnWireTests/                       [C]  DecodeTests, ErrorMapTests, HeaderTests, TokenTests, FinishTests,
                                                   OutboxTests, ReconcileTests, ConformanceTests, LiveTests
      Contract/                               [C]  the 54 contract fixtures + INDEX.json, copied from contract-fixtures/
    StillburnFlowTests/                       [B]  WalkTests, KillTests, PrivacyTests, ScriptMapTests, StageTests,
                                                   ClockTests, LampWordsTests (map-flow-back 8.3 opener, 8.5 wrap vectors, R17);
                                                   [C] PlatformWalkTests, PhoneStateDecodeTests (R3), HostTests (R5)
      Walks/walks/*.json                      [B] F*, N*;  [C] P*, R*
      Walks/golden/*.txt                      [B gen by run.mjs] web goldens, never edited
      Walks/tapes/*.json                      [B gen by run.mjs]
      Walks/ios/*.ios.txt                     [B, C] reviewed iOS goldens for deviation walks
      Walks/DEVIATIONS.json                   [lead] the register of section 7
    StillburnKitTests/                        [E]  RingDragTests, HazeGridTests, TraceTests, HoldTests, EyesTests,
                                                   MarkImageTests, ParticlesTests, A11yTests (R10); [D] LayoutTests, ThemeTests, PaceViewTests
```

**S0 additions to this tree (2026-12-10).** S0 created these as stubs in their owners' files; each view stub draws the Placeholder until its owner replaces it:

- the 27 view stubs ItemView calls, each with the init `(stage:item:t:)`:
  - D, in `Primitives/`: SayView, MetaView (Meta.swift), HintView, ButtonsView (Buttons.swift), FieldsView (Fields.swift), DateWheels, DoorsView (Doors.swift), CardsView (Cards.swift), ObjectsView (Objects.swift), ReadingView, PacksView (Packs.swift), NoticeView, HelpView, LinksView (Links.swift), KeepingSheet; and CornerView in `App/Chrome.swift`;
  - E, in `Scenes/`: OrbView (Orb.swift), LampView, SealView (Seal.swift), HexagramView (Hexagram.swift), SkyRing, PlateView (Plate.swift), PaperView (Paper.swift), KnotView (Knot.swift), LightsView (Lights.swift), MarkCanvas, GiftWords;
- E's four FX layer stubs in `FX/`: Ground, Dust, Particles, Grain (StageFrame stacks them; `ItemBoundsKey` hands Particles every item's frame);
- `StillburnRules/Glyphs/Glyphs.generated.swift`: A's file, an S0 placeholder with glyphs.js's values until make-words.mjs writes it;
- `StillburnWalk/Live.swift` (C's): `--live` and `--all-live` dispatch to it;
- `Tests/StillburnRulesTests/KeysTests.swift` and `Tests/StillburnWireTests/WireSkeletonTests.swift` (S0's), `Tests/StillburnFlowTests/Harness.swift` (B's from now on).

### 2.3 Tools (`ios/tools/`, Node 22; nothing here needs python3 or Xcode)

```
ios/tools/
  README.md                       [S0]
  sync.mjs                        [S0] --check | --update; runs every registered generator's check (4.5)
  lint/index.mjs                  [S0] runner; rules-core.mjs [S0], rules-words.mjs [A], rules-look.mjs [D]
  make-words.mjs                  [A]  copy.js, rules.js tables, safety/bounds patterns, glyphs -> *.generated.swift (4.1)
  fixtures/make-fixtures.mjs      [A]  from tools-proposal/, output to Tests/StillburnRulesTests/Fixtures (4.2)
  fixtures/engine.mjs             [A]  the JavaScriptCore worker
  parity/bundle.mjs               [A]  bundles web modules into one classic script for JSContext (from jsc-probe/)
  script-map.mjs                  [B]  `// js: file#fn hash` markers: stale / missing / orphan (4.4)
  serve-local.mjs                 [C]  the real server on 127.0.0.1 for live tests (8.4)
  walk/run.mjs                    [B]  the web oracle CLI: goldens + tapes (5.3)
  walk/clock.mjs                  [B]  virtual Date, setTimeout, setInterval, rAF, performance.now
  walk/shim.mjs                   [B]  DOM shim (from proto-script/js/dom-shim.mjs)
  walk/loader.mjs                 [B]  module.register hook: fx.js -> fx-stub.mjs
  walk/fx-stub.mjs                [B]  logs each fx call, resolves after its duration
  walk/server.mjs                 [B]  the real createApp on a loopback port inside the oracle process
  walk/tape.mjs                   [B]  request/response recorder with id and token normalisation
  walk/lunar-shim.mjs             [B]  Intl's Chinese calendar answered from the app's month table (R14)
  walk/policy/{index,front,back}.mjs   [B] the same answer rules as WalkPolicy.swift
```

### 2.4 Fate of every old file under `ios/`

The streams read old code from git history, for example `git show 10ea427:ios/StillburnKit/Sources/StillburnKit/Design/Theme.swift`. S0 deletes in one commit, so nothing old compiles alongside the new.

| Old file | Fate | Owner / where it goes |
|---|---|---|
| `ios/README.md` | rewrite: points to `StillburnKit/README.md`, CLT-only workflow | S0 |
| `ios/test.sh` | replace with §8.3 | S0 |
| `ios/check-screens.py` | delete; its rules move to `ios/tools/lint/` (Node), per map-look §6's table | S0, D |
| `ios/make-icon.sh` | keep; later point it at `swift run StillburnSnapshots --icon` (new icon view) | D, after the icon decision |
| `ios/Stillburn.xcodeproj/project.pbxproj` | keep; edit as text: drop `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` (no voice); add `NSPhotoLibraryAddUsageDescription` (copy pending); reference an untracked xcconfig for `<API_BASE_URL>`; add `ITSAppUsesNonExemptEncryption = NO` (HTTPS only; critic R18); keep iOS 17, iPhone only (`TARGETED_DEVICE_FAMILY = 1`), portrait, dark. Validate when Xcode is usable | D |
| `ios/Stillburn.xcodeproj/xcshareddata/xcschemes/Stillburn.xcscheme` | keep; add the StoreKit configuration when Xcode is usable | D |
| `ios/Stillburn/StillburnApp.swift` | rewrite: `StillburnRoot(model: AppModel(host: FlowHost(services: .live(...), clock: LiveClock(pace:), flags:)))`; no `EveningReminder` | D |
| `ios/Stillburn/PrivacyInfo.xcprivacy` | rewrite per map-requirements §2.6 | D |
| `ios/Stillburn/Stillburn.entitlements` | keep (empty); App Attest only if D2 (b) | D |
| `ios/Stillburn/Stillburn.storekit` | rewrite: two consumables `stillburn.lamp.one` and `stillburn.lamp.three`, no subscription group, placeholder prices | C |
| `ios/Stillburn/Assets.xcassets/Contents.json`, `AccentColor.colorset/*` (#C8372D), `AppIcon.appiconset/Contents.json` | keep | |
| `ios/Stillburn/Assets.xcassets/AppIcon.appiconset/icon-1024.png` | keep until the icon decision (Q-icon), then regenerate | D |
| `StillburnKit/Package.swift` | rewrite (2.1) | S0 |
| `Book/BookCover.swift`, `BookPage.swift`, `PageCurlBook.swift` | delete | S0 |
| `Compass/CompassScreen.swift`, `SkyChart.swift` | delete (the sky is the new `SkyRing`) | S0 |
| `Core/Almanac.swift`, `Core/Mansions.swift` | delete; the same algorithm (map-logic §4) now comes from rules.js through A | S0 → A |
| `Core/AppStore.swift`, `Core/AppStoreSubscriptions.swift`, `Core/Membership.swift` | delete (subscriptions are ruled out); `StoreKitPurchases` is new | S0 → C |
| `Core/EveningReminder.swift`, `Core/Evenings.swift` | delete (no reminders in 1.0, D23) | S0 |
| `Core/Guardian.swift` | delete; the "decode the plate once" loader idea goes to E's `Plate.swift`; `zodiacSigns` and `signsLabel` are never ported | S0 → E |
| `Core/Readings.swift` | delete | S0 |
| `Design/Theme.swift` | delete; adapt into D's `Theme/Palette.swift` and `Theme/Faces.swift` with the web's names (night, pearl, pearl-dim, pearl-faint, hair, mint, paper, cinnabar, ember) and font registration | S0 → D |
| `Design/Ornaments.swift` | delete; `CentredGlyph` adapted into E's `Scenes/CentredGlyph.swift` | S0 → E |
| `Design/AppIconArt.swift` | delete (old Compass look) | S0 |
| `Keeper/KeeperScreen.swift`, `KeeperSheets.swift` | delete (the Privacy & help sheet replaces them) | S0 |
| `Onboarding/OfferScreen.swift`, `OnboardingFlow.swift` | delete | S0 |
| `Sanctuary/DustField.swift` | delete; adapt into E's `Models/HazeGrid.swift` and `Scenes/Plate.swift` (24×32, .55, the brush) | S0 → E |
| `Sanctuary/GuardianPlate.swift` | delete; adapt into `Scenes/Plate.swift` without `.scaleEffect(1.055)` and without the placeholder | S0 → E |
| `Sanctuary/SanctuaryScreen.swift` | delete; keep only the idea of `interactiveDismissDisabled` for the crisis view | S0 → D |
| `Sanctuary/ShrineArt.swift`, `ShrineCard.swift`, `Smoke.swift`, `SpeechListener.swift` | delete | S0 |
| `Shell/AppShell.swift` | delete | S0 |
| `Ward/WardScreen.swift` | delete; `Sparks` adapted into E's `FX/Embers.swift` with the web's numbers; `burnWithoutHolding` becomes the accessibility action | S0 → E |
| `Resources/Book/*`, `Resources/Compass/*`, `Resources/Sanctuary/*`, `Resources/Ward/*` | delete | S0 |
| `Resources/Fonts/*`, `Resources/Plates/*` | keep in place (`server/src/config.js IOS_RESOURCES` serves them to the web) | |
| `Resources/guardians.json` | keep in place, excluded from the bundle | |
| `Sources/StillburnSnapshots/main.swift` | rewrite as §6 | D |
| `Tests/StillburnKitTests/CoreTests.swift` | delete; its erase-bitmap tests are rewritten as `HazeGridTests` | S0 → E |
| `Tests/StillburnKitTests/MembershipTests.swift` | delete | S0 |

S0 also adds these to `.gitignore`: `ios/.snapshots/`, `ios/.live/`, `ios/StillburnKit/.build/`.

---

## 3. Shared types and protocols

S0 commits every declaration in this section, with bodies where the prototype already has them and `fatalError("stream X")` stubs elsewhere. Where a declaration sits in a file that a stream owns (§2.2), S0 creates that file with the stub, and ownership passes to the stream when S0 merges. A stream that needs a change asks the lead, who makes it in one commit that all streams rebase on. The payload fields of `Content` cases are S0's first cut from the JS inventory (map-flow-front §4, map-flow-back §0.3 and §4.3); B, D and E refine them through the lead.

### 3.1 Keys (`StillburnRules/Keys/Keys.swift`, S0)

Lines 1–100 of `swift/StillburnAPIContract.swift` move here unchanged. They are used by both the rules and the wire. `Contract.swift` keeps the rest and imports `StillburnRules`.

```swift
public enum Door: String, Codable, Sendable, CaseIterable { case work, love, family, myself }
public enum ShadowKey: String, Codable, Sendable, CaseIterable { /* the 16 keys, as the contract */
    public static func valid(for door: Door) -> [ShadowKey] }
public enum Block: String, Codable, Sendable, CaseIterable { /* 15 keys, as the contract */ }
public enum Grade: String, Codable, Sendable, CaseIterable { case helping, even, hand, drawn, tight }
public enum Remedy: String, Codable, Sendable, CaseIterable { case burn, seal, untie, lamp, sendoff, callback }
public enum WarmObject: String, Codable, Sendable, CaseIterable { case lamp, key, thread, paper }
public enum GuardianKey: String, Codable, Sendable, CaseIterable { /* the 8 keys */ }
public enum Route: String, Codable, Sendable { case knot, when, between }
public enum Act: String, Codable, Sendable { case speak, leave, mend, finish, begin }
public enum CloseOutcome: String, Codable, Sendable { case returned, tied }
public enum ProductID: String, Codable, Sendable, CaseIterable { case one = "stillburn.lamp.one", three = "stillburn.lamp.three"
    public var lamps: Int }
public protocol LenientEnum: RawRepresentable, Decodable where RawValue == String { static var unknown: Self { get } }
public enum LampStatus: String, Sendable, LenientEnum { case lit, returned, tied, lapsed, unknown }
public enum Emotion: String, Sendable, LenientEnum { case anger, fear, worry, grief, shame, tired, other, unknown }
public enum LineSource: String, Sendable, LenientEnum { case model, template, unknown }
public enum DeclineKind: String, Sendable, LenientEnum { case health, legal, pregnancy, bets, finding, harm, unknown }
public struct DayKey: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let y: Int, m: Int, d: Int
    public init?(y: Int, m: Int, d: Int)            // rejects impossible dates
    public init?(_ s: String)                        // strict YYYY-MM-DD
    public var description: String
    public static func daysBetween(_ a: DayKey, _ b: DayKey) -> Int
    public static func < (a: DayKey, b: DayKey) -> Bool
}
// Added by S0 (JS key names as raw values, so results compare as JSON):
public enum Kind: String, Codable, Sendable, CaseIterable { case origin, bloom, ebb, ease, edge, ripen, breaking, friend, kin, echo, seed }
public enum Special: String, Codable, Sendable { case still, diamond, sweetdew }
public enum Holiday: String, Codable, Sendable { case valentine, gathering, solstice }
public enum BreathBucket: String, Codable, Sendable, CaseIterable { case flash, short, even, deep, long }
public enum Current: String, Codable, Sendable { case still, old, forming, both, toHer, fromHer }
public enum Phase: String, Codable, Sendable { case before, gives, after }
public enum NightAnswer: String, Codable, Sendable { case worse, better, same }
public enum HelpCountry: String, Codable, Sendable { case US, GB, CA, AU, IE, NZ, other }
public struct Point2: Codable, Equatable, Hashable, Sendable { public var x: Double; public var y: Double }
/// Moved from the contract and made Codable with the JS keys {route, act, occasion, occasionInDays}.
public struct Plan: Codable, Equatable, Sendable { public let route: Route; public let act: Act?; public let occasion: Bool
    public let occasionInDays: Int?; public static let plain: Plan }
```

### 3.2 JS semantics (`StillburnRules/JS`, A)

```swift
public enum JS {
    /// The JS WhiteSpace + LineTerminator set: includes U+FEFF, excludes U+0085 and U+200B.
    public static func isSpace(_ u: Unicode.Scalar) -> Bool
    public static func trim(_ s: String) -> String
    /// `s.trim().split(/\s+/)` with the JS whitespace set; "" -> [""] as JS does.
    public static func splitSpaces(_ s: String) -> [String]
    public static func lower(_ s: String) -> String          // through NSString, so Final_Sigma applies
    public static func upper(_ s: String) -> String
    public static func length(_ s: String) -> Int            // UTF-16 code units
    public static func slice(_ s: String, _ start: Int, _ end: Int? = nil) -> String   // UTF-16 offsets
    public static func round(_ x: Double) -> Double          // Math.round = (x + 0.5).rounded(.down)
    public static func toFixed(_ x: Double, _ digits: Int) -> String
    public static func mod(_ a: Double, _ b: Double) -> Double   // JS % = truncatingRemainder
    public static func parseInt10(_ s: String) -> Int?
    public static func capitalised(_ s: String) -> String
}
/// A JS RegExp without the `u` flag. \w \b \d are ASCII, \s is the JS set, `$` is end of input,
/// `i` folds as JS does. Translation rules live in make-words.mjs and are tested by the fixtures
/// and StillburnParity.
public struct JSRegex: @unchecked Sendable {
    public init(_ source: String, flags: String = "")
    public func test(_ s: String) -> Bool
    public func exec(_ s: String) -> [String?]?             // groups, UTF-16 based like JS
    public func replacing(in s: String, with template: String) -> String
}
```

### 3.3 Days, lunar and the rules facade (`StillburnRules`, A)

```swift
public enum Civil {
    public static let boundaryHour = 4
    /// rules.js civilOf: the local Gregorian date of (instant - boundaryHour h), in absolute time.
    /// Across DST the night ends at 05:00 or 03:00, as on the web. Never Calendar.current.
    public static func night(of instant: Date, in zone: TimeZone, boundaryHour: Int = 4) -> DayKey
    /// Local wall-clock fields for copy (hour 0-23, minute, weekday 0 = Sunday).
    public static func clock(of instant: Date, in zone: TimeZone) -> (hour: Int, minute: Int, weekday: Int)
}

public struct LunarDate: Equatable, Sendable { public let year: Int; public let month: Int; public let day: Int; public let leap: Bool }
public enum Lunar {
    /// The only door to the Chinese calendar. Reads LunarTable (1900-01-31 ... 2100-12-31).
    public static func of(_ d: DayKey) -> LunarDate
    public static let first: DayKey, last: DayKey
}
public enum FoundationLunar { public static func of(_ d: DayKey) -> LunarDate }   // tests and StillburnParity only

public struct Lot: Codable, Equatable, Sendable { public let number, upper, lower, moving: Int; public let lines: [Int]; public let grade: Grade }
public struct LotInput: Codable, Equatable, Sendable { public var yearBranch, lunarMonth, lunarDay, natal, matter: Int }
public struct Shadow: Codable, Equatable, Sendable { public let key: ShadowKey; public let label: String; public let block: Block
    public let cls: String; public let remedies: [Remedy] }
public struct Loosen: Codable, Equatable, Sendable { public let night: Int; public let kind: Kind }
public struct LampNight: Codable, Equatable, Sendable { public let night: Int; public let date: DayKey; public let kind: Kind; public let still: Bool }
public struct ActPick: Codable, Equatable, Sendable { public let night: Int; public let date: DayKey; public let kind: Kind
    public let still: Bool; public let best: Bool; public let keepOff: [LampNight] }
public struct TonightInput: Codable, Equatable, Sendable { public var natal: Int; public var sealed: DayKey; public var today: DayKey
    public var loosen: Int; public var actDay: DayKey?; public var markDay: DayKey? }
public struct Tonight: Codable, Equatable, Sendable { public let night: Int; public let kind: Kind; public let still: Bool
    public let special: Special?; public let gives: Bool; public let phase: Phase; public let act: Bool; public let actEve: Bool
    public let markToday: Bool; public let markEve: Bool }
public struct Between: Codable, Equatable, Sendable { public let x: Kind; public let y: Kind }
public struct SkeletonInput: Codable, Equatable, Sendable { public var door: Door; public var shadowKey: ShadowKey; public var line: String
    public var natal: Int; public var sealed: DayKey }
public struct Skeleton: Codable, Equatable, Sendable { public let door: Door; public let shadow: ShadowKey; public let cls: String
    public let lot: Lot; public let block: Block; public let candidates: [Remedy]; public let tonight: Int; public let kind: Kind
    public let special: Special?; public let still: Bool; public let loosen: Loosen }

public enum Rules {
    public static let mansions: [String]                 // 27 keys, index = mansion number (cluster = 0)
    public static let mansionStars: [String]             // byte for byte ("Orion's Belt", straight apostrophe)
    public static func mansionName(_ i: Int) -> String   // "The Well"
    public static func addDays(_ c: DayKey, _ n: Int) -> DayKey
    public static func dayKey(_ c: DayKey) -> String
    public static func parseDayKey(_ s: String) -> DayKey?          // years 0000-0099 -> nil, as the web
    public static func daysBetween(_ a: DayKey, _ b: DayKey) -> Int
    public static func weekdayOf(_ c: DayKey) -> Int                // 0 = Sunday
    public static func mansionOf(_ c: DayKey) -> Int
    static func branchOf(_ c: DayKey) -> Int                        // internal: never shown, never public
    public static func chartOf(birth: DayKey) -> (natal: Int, guardian: GuardianKey)
    public static func steps(_ natal: Int, _ day: Int) -> Int
    public static func kindOf(_ s: Int) -> Kind
    public static func kindOfNight(natal: Int, _ c: DayKey) -> Kind
    public static func specialNight(_ c: DayKey) -> Special?
    public static func isStillNight(natal: Int, _ c: DayKey) -> Bool
    public static func gradeOf(body: Int, use: Int) -> Grade
    public static func matterNumber(_ line: String) -> Int
    public static func castLot(_ i: LotInput) -> Lot
    public static func lotFor(sealed: DayKey, natal: Int, line: String) -> Lot
    public static func shadowOf(_ door: Door, _ key: ShadowKey) -> Shadow?
    public static func blockFor(_ s: Shadow, _ g: Grade) -> Block
    public static func chooseRemedy(candidates: [Remedy], object: WarmObject?, pick: Remedy?, still: Bool) -> (remedy: Remedy, foretold: Bool)
    public static func loosenNight(natal: Int, sealed: DayKey, cls: String) -> Loosen
    public static func lampNights(natal: Int, sealed: DayKey) -> [LampNight]
    public static func whenToAct(natal: Int, sealed: DayKey, act: Act) -> ActPick?
    public static func tonightOf(_ i: TonightInput) -> Tonight
    public static func betweenOf(_ hers: Int, _ theirs: Int) -> Between
    public static func currentOf(_ b: Between) -> Current
    public static func skeleton(_ i: SkeletonInput) throws -> Skeleton
    public static func moonAge(_ at: Date) -> Double
    public static func moonPhase(_ at: Date) -> String
    public static func isFullMoon(_ at: Date) -> Bool
    public static func holidayOf(_ c: DayKey) -> Holiday?
    public static func guessDoor(_ at: Date, in zone: TimeZone) -> Door
    // native: age-day
    public static func isAdult(birth: DayKey, today: DayKey) -> Bool      // 29 Feb counts from 1 Mar in common years (Q-age)
    public static func birthYears(today: DayKey) -> [Int]                  // today.y - 18 down to 1930, as the web
}

// Rules/Compose.swift: pure parts of reading.js, asking.js and mark.js (fixture: readings.json).
// The reading's value types live here (critic R3), with the JS key names, so Compose can build them and the phone
// file (3.11) can store them. A field is optional exactly where the web writes null.
public struct Chart: Codable, Equatable, Sendable { public var birth: DayKey; public var natal: Int; public var guardian: GuardianKey }   // moved from 3.11; birth never leaves the phone
public struct ReadingLot: Codable, Equatable, Sendable { public var number, upper, lower, moving: Int; public var lines: [Int]
    public var grade: Grade; public var name: String; public var poem: [String]; public var gradeName: String; public var clause: String }
/// reading.js actNight: night, day and kind are null when the stars give no night for the act (`NIGHTS.none`).
public struct ReadingWhen: Codable, Equatable, Sendable { public var act: Act; public var night: Int?; public var day: DayKey?
    public var kind: Kind?; public var meta: String; public var lines: [String] }
/// `{...betweenOf(hers, theirs), meta, lines}`. Their star itself is never kept.
public struct ReadingBetween: Codable, Equatable, Sendable { public var x: Kind; public var y: Kind; public var meta: String; public var lines: [String] }
/// What the lamp keeps of the mark (main.js: `mark && {label, day}`); `day` is null for a mark without a date.
public struct ReadingMark: Codable, Equatable, Sendable { public var label: String; public var day: DayKey? }
/// The `r` of reading.js turnAndRead: the server's reading, or the phone's own (`source` "offline" or "local").
public struct ReadingSlots: Codable, Equatable, Sendable { public var block: Block?; public var focus: String?; public var line: String?
    public var source: String; public var remedy: Remedy; public var foretold: Bool }
public struct ComposeInput: Codable, Equatable, Sendable { public var sk: Skeleton; public var r: ReadingSlots; public var chart: Chart
    public var object: WarmObject?; public var sealed: DayKey; public var line: String; public var plan: Plan?; public var between: Between? }
/// compose()'s object, field for field. `special` is the SPECIAL sentence, not its key.
public struct ComposedReading: Codable, Equatable, Sendable {
    public var sealedDay: DayKey; public var dateLabel: String; public var line: String; public var lot: ReadingLot
    public var block: Block; public var blockName: String; public var verdict: [String]; public var special: String?
    public var still: Bool; public var loosen: Loosen; public var loosenText: String; public var when: ReadingWhen?
    public var between: ReadingBetween?; public var remedy: Remedy; public var foretold: String?; public var guardianLine: String
    public var bija: String; public var byChart: String; public var door: Door; public var shadow: ShadowKey; public var source: String }
/// mark.js markOf / markOfLamp: `{bija, lot, natal, label, day, stamp}` (lot reduced to what drawMark reads).
public struct MarkGlyph: Codable, Equatable, Sendable {
    public var bija: String; public var lines: [Int]; public var moving: Int; public var natal: Int
    public var label: String; public var day: DayKey?; public var stamp: String }    // stamp "FRIDAY · DEC 11" source, or the label
public enum Compose {
    public static func reading(_ i: ComposeInput) -> ComposedReading
    public static func actNight(natal: Int, sealed: DayKey, act: Act, loosen: Loosen) -> ReadingWhen
    public static func markFor(plan: Plan, sealed: DayKey) -> String?               // asking.js: nil for a plain knot
    public static func markOf(plan: Plan?, reading: ComposedReading, chart: Chart, sealed: DayKey) -> MarkGlyph?
    public static func markOfLamp(mark: ReadingMark?, lot: ReadingLot?, chart: Chart?) -> MarkGlyph?   // nil when any part is missing
}
```

`Plan` lives in the contract today. S0 moves it to `Keys.swift` (3.1), so the rules and the stored reading can use it. The JSON shape is unchanged.

### 3.4 Words facade (`StillburnRules/Words`, A)

- **Generated by `make-words.mjs`.** Every copy.js export becomes a caseless `enum` with the JS name, so a ported line reads like the JS line.
  - Strings become `static let`.
  - Objects keyed by a Keys enum become `static subscript`.
  - Arrays become `static let` arrays.
  - Records become small structs.
  - The 33 functions are hand-ported in `Copy+Functions.swift` as static functions on the same enums. Each carries `// js: copy.js#<name> <hash>`.

```swift
public enum ASK { public static let shadow: String /* ... 15 members */ }
public enum GUARDIANS { public static subscript(_ g: GuardianKey) -> GuardianWords }
public struct GuardianWords: Sendable { public let name, deva, bija, iast, own, stand: String; public let eyes: [Point2] }
public enum AI_NOTICE { public static let version: String; public static let unset: String
    public static func what(_ provider: String) -> String; public static func kept(_ p: String) -> String; public static func ai(_ p: String) -> String }
public enum BREATH { public static let entries: [BreathWords] }          // {max, key, line, callback}
public func arrivalLine(hour: Int, weekday: Int, holiday: Holiday?, fullMoon: Bool) -> String
public func arrivalMeta(hour: Int, minute: Int, weekday: Int, phase: String) -> String   // hand-formatted time, ASCII space before AM/PM
public func breathOf(_ ms: Double) -> BreathWords
public func hesitationLine(ms: Double, first: WarmObject?, taken: WarmObject) -> String?
public func article(_ word: String) -> String                            // uppercase vowels only, as the web
public func ordinal(_ n: Int) -> String
public func dayLabel(_ c: DayKey) -> String
public func loosenLine(_ l: Loosen) -> String
public func tonightLine(_ t: Tonight, act: Act?) -> String
public enum INLINE { public static let tapToGoOn = "Tap to go on" /* every literal from map-flow-front Appendix B */ }
public enum NATIVE { /* NativeWords.swift: copy the web lacks; each `// native: <id>`, `// COPY-PENDING` until approved (D8) */ }
```

### 3.5 Safety, bounds and where (`StillburnRules/Safety`, `Where`; A)

```swift
public enum Safety {
    public static func flagsCrisis(_ text: String) -> Bool        // on her told words, her rewording, and the night's gift
    public static func normalised(_ text: String) -> String
}
public enum Bounds { public static func declineOf(_ text: String) -> DeclineKind? }
public struct HelpLine: Codable, Equatable, Sendable { public let label: String; public let call: [String]; public let text: [String] }
public enum Where {
    public static func countryOf(zone: String, languages: [String]) -> HelpCountry                  // where.js, exact
    public static func helpCountry(storefront: String?, zone: String, languages: [String]) -> HelpCountry   // native: help-storefront
    public static func lines(for c: HelpCountry) -> [HelpLine]
    public static func emergencyNumber(for c: HelpCountry) -> String
}
```

### 3.6 Wire (`StillburnWire`; S0 declares, C implements)

```swift
public enum APIFailure: Error, Sendable, Equatable {
    case server(ServerError)              // the contract's cases: auth ... purchasesOff, unexpected
    case offline(URLError.Code)           // any transport error
    case decoding(String)
}
public enum SessionPolicy: Sendable, Equatable { case invite, open }   // .invite today; .open after server changes S2 + S3
public struct ClientInfo: Sendable, Equatable {
    public var build: String                // "ios/<build>", sent as X-Stillburn-Client only when sendsClientHeader (S14)
    public var sendsClientHeader: Bool
    public var proposesToken: Bool          // S3: 32 random bytes, base64url, as Bearer on POST /api/session
    public init(build: String, sendsClientHeader: Bool = false, proposesToken: Bool = false)
}
public protocol TokenStore: AnyObject, Sendable {
    func load() -> String?
    func save(_ token: String) throws
    func clear()
}
public protocol StillburnAPI: AnyObject, Sendable {
    func health() async throws -> HealthResponse
    func join(invite: String?) async throws -> SessionResponse          // stores the token; invite nil once .open
    func me() async throws -> MeResponse?                               // nil on any HTTP error (as api.js); throws when offline
    func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse
    func setProfile(_ r: ProfileRequest) async throws
    func restate(_ r: RestateRequest) async throws -> RestateResult
    func reading(_ r: ReadingRequest) async throws -> ReadingResult
    func lightLamp(_ r: LampRequest) async throws -> LampLitResponse
    func tend(_ r: TendRequest) async throws -> TendResult
    func close(_ r: CloseRequest) async throws -> CloseResponse
    func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse
    func record(_ e: FunnelEvent) async                                 // never throws; errors swallowed as the web
    func deleteAccount() async throws                                   // 401 counts as done
    func logout() async throws                                          // tests only
    #if DEBUG
    func giftLamp() async throws -> GiftResponse
    #endif
}
// C:
public final class HTTPStillburnAPI: StillburnAPI, @unchecked Sendable {
    /// Ephemeral URLSession: no cookie store, no URL cache. Content-Type on every POST, Bearer when a
    /// token is stored, never an Origin header. Timeouts 20 s (restate, reading) and 15 s otherwise. No retries.
    public init(base: URL, tokens: TokenStore, client: ClientInfo, log: RequestLog? = nil)
}
public final class FileTokenStore: TokenStore, @unchecked Sendable { public init(directory: URL) }   // "session", complete protection, no backup
public final class MemoryTokenStore: TokenStore, @unchecked Sendable { public init(_ token: String? = nil) }   // S0, in StillburnAPI.swift
public final class RequestLog: @unchecked Sendable {   // DEBUG and tests: method, path, header names, canonical body, status. Never header values.
    public struct Entry: Sendable, Equatable { public let method: String; public let path: String; public let headerNames: [String]
        public let body: String?; public let status: Int }
    public init(); public var entries: [Entry] { get }
}
```

All requests are made under `<API_BASE_URL>`. It comes from an untracked xcconfig in the app, from `--live <info.json>` in tools, and from `STILLBURN_LIVE` in tests. It never comes from a literal in the source.

### 3.7 Stage clock, pace, deadline and day clock (`StillburnFlow/Stage`, S0)

```swift
public typealias StageMS = Double                       // the numbers the JS passes to wait(); stage time
public struct TimerID: Hashable, Sendable { public let raw: Int }

public protocol StageClock: AnyObject {
    var now: StageMS { get }
    var pace: Pace { get }
    func sleep(until t: StageMS) async throws
    @discardableResult func schedule(at t: StageMS, _ fire: @escaping @MainActor () -> Void) -> TimerID
    func cancel(_ id: TimerID)
    var ledger: Ledger { get }
}
/// Counts tracked tasks and how many are parked on the stage (a sleep, a prompt, a race).
/// quiet == every tracked task is parked: only then may virtual time move.
public final class Ledger { public internal(set) var live: Int; public internal(set) var blocked: Int; public var quiet: Bool { get }; public init() }

public struct Pace: Sendable, Equatable {
    public var factor: Double          // real ms = stage ms x factor; waits AND fades (deviation fades-paced)
    public var holdsAreTaps: Bool
    public static let normal = Pace(factor: 1, holdsAreTaps: false)
    public static let reduced = Pace(factor: 0.5, holdsAreTaps: false)   // Reduce Motion
    public static let fast = Pace(factor: 0.12, holdsAreTaps: true)      // DEBUG -fast
    /// Raw (real) milliseconds expressed in stage time at this pace: holds, the 350 ms tap arming, unscaled deadlines.
    public func stage(raw ms: Double) -> StageMS                          // ms / factor
}
public enum Deadline: Sendable, Equatable {
    case stage(StageMS)                // scales with the pace, as the web's W()
    case unscaled(Double)              // real ms, never shortened by the pace (deviation deadline-unscaled); still pauses with the stage
}
public final class LiveClock: StageClock {        // one timer heap, one driver task; pause() while inactive
    public init(pace: Pace); public var pace: Pace; public func pause(); public func resume()
}
public final class VirtualClock: StageClock {     // headless: sleepers and timers in one map
    public init(pace: Pace = .normal); public var pending: Int { get }; public func advance() -> Bool
}

/// Wall-clock time the rules see (JS `new Date()`). Pace never touches it.
public protocol DayClock: AnyObject { func now() -> Date; var zone: TimeZone { get } }
public final class SystemDayClock: DayClock { public init() }
#if DEBUG
public struct TimeTravel: Sendable, Equatable { public var days: Int; public var at: DateComponents? }   // the nm check greps this name
public final class ShiftedDayClock: DayClock { public init(base: DayClock); public var travel: TimeTravel }
#endif
```

### 3.8 The Stage (`StillburnFlow/Stage/Stage.swift`, S0, grown from `proto-script/swift/Sources/Flow/Stage.swift`)

The rules:

- **Views are functions of `(stage, stage time)`.** Every item carries the stage times at which it appears, reveals, gains a flag and fades.
- **The stage holds what is on screen.** It is one or two `Screen`s, two only during a cross-fade, plus an optional `sheet`, the open `prompts` and the `fx` queue.

```swift
@Observable public final class Stage {
    public init(clock: StageClock, record: Bool)
    @ObservationIgnored public let clock: StageClock
    public private(set) var screens: [Screen]
    public private(set) var prompts: [Prompt]
    public internal(set) var sheet: SheetStage?                            // the sheet's own screen of items (R7)
    /// View-only, never in a transcript (R19): when the "no person on the other side" line became due (the first
    /// screen of each night; again after three hours in one sitting), and when it ended: her first answer to a prompt
    /// opened at or after the raise (stamped by `answer`). The chrome draws it between the two, then fades it out.
    public private(set) var disclosureAt: StageMS?
    public private(set) var disclosureEnd: StageMS?
    public func raiseDisclosure()                                          // the only way to raise it; clears the end
    public func openSheet(_ kind: Sheet) -> Screen                         // keeping.js view(); prompts inside are tagged sheet
    public func setSheetLook(_ kind: Sheet)                                // a class on the sheet itself (noticeView): no line
    public func leaveSheet()                                               // the `in` class goes: the fade starts, no line
    public func closeSheet()                                               // the node goes, 400 ms later: `sheet close`
    @ObservationIgnored public let fx: FXQueue
    @ObservationIgnored public private(set) var transcript: Transcript?
    @ObservationIgnored public var onPrompt: ((Prompt) -> Void)?           // the walk runner plans answers here

    // ui.js, one method per primitive (design-script 3.2)
    public func screen(_ kind: ScreenKind, _ tags: ScreenTag...) async throws -> Screen   // old out (W560), new in
    @discardableResult public func say(_ r: Region, _ text: String, style: Voice = .voice, stagger: StageMS = 1000,
                                       before: Item? = nil) -> Line                    // done = 60 + (k-1)·stagger + 800
    @discardableResult public func add(_ r: Region, _ c: Content, before: Item? = nil, fades: Bool = false) -> Item
    @discardableResult public func addPart(_ r: Region, _ c: Content) -> Item?           // inside another item: no number, no line
    @discardableResult public func replace(_ old: Item, with c: Content) -> Item
    public func update(_ i: Item, to c: Content)                                         // a line only if the signature changes
    public func set(_ i: Item?, _ f: Flag, logged: Bool = true)                          // logged: false = an inner element's class
    public func unset(_ i: Item?, _ f: Flag)
    public func vanish(_ items: Item?..., ms: StageMS = 600) async throws               // Promise.all of fades
    public func remove(_ items: Item?...)
    @discardableResult public func hint(_ r: Region, _ text: String, delay: StageMS = 2200) -> Item
    public func holdHint(_ r: Region, _ text: String, delay: StageMS) -> HoldHint      // re-shows 1400 ms after an early release
    public func wait(_ ms: StageMS) async throws
    public func tap(_ r: Region, text: String = INLINE.tapToGoOn, delay: StageMS = 2400) async throws   // arms after raw 350 ms
    public func choose<V: Sendable>(_ options: [(ButtonRef, V)]) async throws -> V
    public func clicked(_ b: ButtonRef) async throws
    public func hold(_ target: Item, ms: Double, accumulate: Bool = false, hint: HoldHint? = nil) async throws  // raw ms
    public func ask(_ a: Ask) async throws -> Reply                                     // bespoke prompts (3.9)
    public func animate(_ i: Item, _ m: Motion, ms: StageMS) async throws               // writes `fx`, waits
    public func style(_ i: Item, _ m: Motion, ms: StageMS)                              // a CSS transition: no line, no wait
    public func park() async throws -> Never
    // concurrency (the only forms allowed in Scripts/)
    public func spawn<T: Sendable>(_ body: @escaping () async throws -> T) -> Spawned<T>
    public func value<T: Sendable>(of s: Spawned<T>, within d: Deadline) async throws -> T?   // nil on deadline or error
    public func first(_ a: Spawned<Void>, _ b: Spawned<Void>) async throws
    // driver and views
    public func answer(_ id: PromptID, _ r: Reply)
    public func prompt(for item: Item) -> Prompt?
    public func log(_ line: String)
    public func clear()
}
// What the oracle writes, and so what these write (C-2, C-3, C-10, C-23; 2026-12-10): a line for an element added to
// a screen or sheet, for a class on that element itself, and for a change of its signature; nothing for a class on an
// element inside it, a style transition, an element appended inside another, or a class on the sheet. Every sheet is
// `sheet open keeping` (the shim's name for any sheet); `Sheet` is the sheet's look (keeping, notice, mark).
public enum ScreenKind: String, Sendable { case centred, top, scroll, night, plate, help, err }
public enum ScreenTag: String, Sendable { case compact, wide, quiet }     // extra web classes, as found
public enum Slot: String, Sendable { case main, slot, below, corner }
public struct Region: Hashable, Sendable { public let screen: Int; public let slot: Slot }
@Observable public final class Screen: Identifiable {
    public let id: Int; public let kind: ScreenKind; public let tags: [ScreenTag]
    public internal(set) var enteredAt: StageMS; public internal(set) var leftAt: StageMS?
    public internal(set) var items: [Item]
    public var main: Region { get }; public var slot: Region { get }; public var below: Region { get }; public var corner: Region { get }
}
@Observable public final class Item: Identifiable {
    public let id: Int; public let region: Region; public let at: StageMS
    public internal(set) var content: Content
    public internal(set) var revealAt: [StageMS]          // per sentence
    public internal(set) var showAt: StageMS?             // hints
    public internal(set) var flags: [Flag: StageMS]       // class added at
    public internal(set) var picked: Int?                 // chosen button index
    public internal(set) var hidden: Set<Int>             // buttons set to display: none
    public internal(set) var fade: Fade?
    public internal(set) var motion: [MotionRun]
    public internal(set) var progress: StageProgress?     // holds, wipes, rings, traces: value + when
    public func button(_ i: Int) -> ButtonRef
}
public enum Flag: String, Sendable, Hashable { case on, chosen, open, lit, dim, stamped, small, gold, away, awake, quiet, out }
public struct Fade: Equatable, Sendable { public var at: StageMS; public var ms: StageMS }
public enum Motion: Equatable, Sendable { case lift(Double), drop, spin(turns: Double), zoom(to: Point2?, scale: Double), fly(Point2), fadeTo(Double) }
public struct MotionRun: Equatable, Sendable { public let motion: Motion; public let at: StageMS; public let ms: StageMS }
public struct StageProgress: Equatable, Sendable { public var value: Double; public var at: StageMS }   // not `Progress`: Foundation's (R2)
/// A sheet is a screen of its own above the stage: Privacy & help, its notice, help and erase views, the mark again.
@Observable public final class SheetStage { public let kind: Sheet; public let screen: Screen }
public struct Line { public let item: Item; public let doneAt: StageMS; public var done: Void { get async throws } }
public final class Spawned<T: Sendable> { public var result: Result<T, Error>? { get }; public func cancel() }
public struct HoldHint { public let item: Item }
public enum Sheet: Equatable, Sendable { case keeping, notice, help, mark }
public enum Voice: String, Sendable { case voice, small, dim, big, quiet }
```

### 3.9 Content, asks and replies (`Stage/Content.swift`, `Stage/Asks.swift`, S0)

```swift
public enum Content: Equatable, Sendable {
    case voice(Voice, sentences: [String])         // p.voice[.small|.dim] > span.s
    case meta(String, red: Bool)                   // div.meta[.red]
    case note(String, plain: Bool)                 // div.note[.plain]
    case hint(String)
    case corner(String)                            // the web's own menu entry where the web places it
    case title(String)
    case buttons(ButtonGroup)
    case anchor(String)                            // the confirmed matter line
    case matter(String)
    case field(FieldSpec)
    case dates(DateSpec)
    case bigDate(String)
    case doors([DoorButton])
    case cards([Card])
    case objects([ObjectChoice])
    case orb(OrbState)
    case lamp(LampLook)
    case seal(SealSpec)
    case hexagram(HexagramSpec)
    case caption(String)
    case plan([PlanRow])
    case ring(RingSpec)
    case plate(PlateSpec)
    case readingPart(ReadingPart)
    case paper(PaperSpec)
    case knot
    case lights(count: Int)
    case mark(MarkGlyph, traced: Bool)
    case giftWords(String)                         // staged only; never persisted, never sent
    case packs([PackOffer])
    case notice(NoticeSpec)
    case helpLines(country: HelpCountry, lines: [HelpLine], emergency: String)
    case links([LinkSpec])
    case rule
    case spacer(Double)
    case para(String)                              // a plain `p` (the sheet's views) (R7)
    case status(String)                            // `p.forget-status`, a live region; "" when empty (R7)
    /// The web's tag.classes and text, e.g. `p.voice.small "..."`, for transcripts.
    public var signature: String { get }
}
public struct ButtonSpec: Equatable, Sendable { public var label: String; public var quiet: Bool; public var disabled: Bool
    public var left: Bool; public var danger: Bool }   // `.left`, `.danger` (the sheet's buttons) (R7)
public struct ButtonGroup: Equatable, Sendable { public var buttons: [ButtonSpec]; public var stacked: Bool }
public struct ButtonRef: Equatable, Sendable { public let item: Int; public let index: Int }
public struct DoorButton: Equatable, Sendable { public var door: Door; public var label: String; public var lit: Bool }
public struct Card: Equatable, Sendable { public var key: String; public var label: String }
public struct ObjectChoice: Equatable, Sendable { public var object: WarmObject; public var name: String }
public struct FieldSpec: Equatable, Sendable { public var label: String; public var placeholder: String; public var maxLength: Int; public var multiline: Bool }
public struct DateSpec: Equatable, Sendable { public var years: [Int]; public var months: [String]; public var labels: [String] }
public enum OrbState: String, Sendable { case idle, flicker, out, gold }
public struct LampLook: Equatable, Sendable { public var night: Int; public var lit: Bool; public var gold: Bool; public var small: Bool }
public struct SealSpec: Equatable, Sendable { public var bija: String; public var small: Bool }
public struct HexagramSpec: Equatable, Sendable { public var lines: [Int]; public var moving: Int; public var large: Bool }
public struct PlanRow: Equatable, Sendable { public var icon: String; public var text: String }
public struct RingSpec: Equatable, Sendable { public var natal: Int; public var tonight: Int; public var labels: [String] }
public struct PlateSpec: Equatable, Sendable { public var guardian: GuardianKey; public var eyes: [Point2]; public var haze: Bool }
public enum ReadingPart: Equatable, Sendable {
    case date(String), lot(number: Int, name: String, gradeName: String, clause: String, poem: [String], lines: [Int], moving: Int)
    case block(String), verdict([String]), loosen(String), when(meta: String, lines: [String]), between([String])
    case foretold(String), guardian(String, bija: String), byChart(String), special(String)
}
public struct PaperSpec: Equatable, Sendable { public var lines: [String] }
public struct PackOffer: Equatable, Sendable { public var product: ProductID; public var title: String; public var line: String; public var displayPrice: String? }
public struct NoticeSpec: Equatable, Sendable { public var provider: String; public var version: String; public var paragraphs: [String]; public var ticks: [String] }
public enum LinkTarget: Equatable, Sendable { case privacy, terms, healthData, crisisPage, helpDirectory, refund, call(String), text(String) }
public struct LinkSpec: Equatable, Sendable { public var label: String; public var target: LinkTarget }

public struct PromptID: Hashable, Sendable { public let raw: Int }
public struct Prompt: Identifiable, Equatable, Sendable {
    public let id: PromptID; public let ask: Ask; public let at: StageMS; public let armAt: StageMS; public let sheet: Bool
}
public enum Ask: Equatable, Sendable {
    case tap(hint: String, delay: StageMS)
    case choose(item: Int, labels: [String])
    case clicked(item: Int, label: String)
    case hold(item: Int, ms: Double, accumulate: Bool)
    case breath(orb: Int)
    case take(grid: Int)
    case dates(item: Int)
    case field(item: Int, maxLength: Int)
    case notice(item: Int)
    case wipe(plate: Int, need: Double)
    case eyes(plate: Int, count: Int)
    case ring(item: Int)
    case trace(mark: Int)
    case swipe(item: Int, past: Double)
    case gather(item: Int, ms: Double)
    case buy(packs: Int)
    case keep(mark: Int)
    case parked
}
public enum Reply: Equatable, Sendable {
    case tap
    case index(Int)
    case held([Double])                        // press lengths, raw ms
    case breath(ms: Double)
    case take(object: WarmObject, first: WarmObject?, ms: Double)
    case dates(DayKey)
    case text(String?)                         // nil: "None of these" or skipped
    case notice(ai: Bool, health: Bool)
    case done
    case velocity(degPerMs: Double)
    case bought(BuyOutcome)
    case kept(Bool)
}
public enum FXRequest: Equatable, Sendable {
    case flare(item: Int, color: FlareColor), embers(item: Int, count: Int), dissolve(item: Int, words: [String])
    case scattered(item: Int), knot(item: Int, ms: StageMS), spin(item: Int, turns: Double, ms: StageMS)
    case zoom(item: Int, to: Point2?, scale: Double, ms: StageMS), dust(Bool)
}
public enum FlareColor: String, Sendable { case plain, gift, eye, traced }
public final class FXQueue { public private(set) var posted: [(at: StageMS, fx: FXRequest)]; public func post(_ r: FXRequest) }
public struct TranscriptLine: Equatable, Sendable { public let t: StageMS; public let text: String }
public final class Transcript {
    public private(set) var lines: [TranscriptLine]
    public func append(_ t: StageMS, _ text: String)
    public func render() -> String                 // "%7.0f  text" per line, ids and tokens normalised
    public func structure() -> String              // quoted text masked as "…"
}
```

### 3.10 Flow and services (`StillburnFlow/Flow.swift`, `Services.swift`; S0)

```swift
public protocol Haptics: AnyObject { func play(_ k: HapticKind) }
public enum HapticKind: Sendable { case stamp, flare, tick, lit }
public final class SilentHaptics: Haptics { public init() }
public protocol Links: AnyObject { func open(_ t: LinkTarget) }          // Safari or tel:, never an in-app browser (E11)
/// Not named `Storefront`: StoreKit exports that type and the name is ambiguous in any file importing both (R2).
public protocol StorefrontSource: AnyObject { func country() async -> String? }

public struct SignedPurchase: Equatable, Sendable { public let jws: String; public let transactionID: UInt64; public let product: ProductID }
public enum BuyOutcome: Equatable, Sendable { case purchased(SignedPurchase), pending, cancelled, failed(String) }
public protocol Purchases: AnyObject {
    var canMakePayments: Bool { get }                                    // AppStore.canMakePayments; false: packs, no buy (walk P07)
    /// displayPrice from StoreKit, never hard-coded. Throws, or returns fewer than two offers, when the App Store
    /// can't be reached: the packs show without a price, buying is off, "Not now" still works (walk P06).
    func offers() async throws -> [PackOffer]
    func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome  // appAccountToken = me.appAccountToken
    func unfinished() async -> [SignedPurchase]
    func updates() -> AsyncStream<SignedPurchase>
    func finish(_ transactionID: UInt64) async
}

public struct Services {
    public var api: StillburnAPI
    public var tokens: TokenStore
    public var phone: PhoneStore
    public var outbox: Outbox
    public var day: DayClock
    public var purchases: Purchases
    public var haptics: Haptics
    public var links: Links
    public var storefront: StorefrontSource
    public var languages: [String]          // Locale.preferredLanguages
    public var session: SessionPolicy
    public init(api: StillburnAPI, tokens: TokenStore, phone: PhoneStore, outbox: Outbox, day: DayClock, purchases: Purchases,
                haptics: Haptics, links: Links, storefront: StorefrontSource, languages: [String], session: SessionPolicy)
}
public struct FlowFlags: Sendable, Equatable { public var reset: Bool; public var invite: String?; public var fast: Bool
    public init(reset: Bool = false, invite: String? = nil, fast: Bool = false) }

public final class Flow {
    public init(stage: Stage, services: Services, flags: FlowFlags)
    public let stage: Stage
    public let s: Services
    public var me: MeResponse?                               // the api.js cache
    /// ai.on && consent granted && server notice version == AI_NOTICE.version && (DEBUG || provider non-empty).
    public var aiAllowed: Bool { get }
    public var noticeDue: Bool { get }                       // only when the versions match
    public func boot() async throws                          // main.js boot: the only entry point and the only resume
    public func openKeeping() async                          // the corner sheet: a ledger-tracked child run
    /// The web's `location.replace` / reload: set by FlowHost. Erase everything and the error screen call it (R5, R6).
    public var requestRestart: () -> Void
    /// Fire-and-forget (events, profile): ledger-tracked, logged at call time like the JS fetch.
    public func background(_ label: String, _ body: @escaping () async -> Void)
    /// Server-then-phone steps that must not be split by a restart: runs shielded from cancellation, tracked.
    public func commit<T: Sendable>(_ label: String, _ body: @escaping () async throws -> T) async throws -> T
    public func event(_ e: FunnelEvent)                      // background { await s.api.record(e) } + transcript line
    // Forwarding primitives so ports read like the JS: screen, say, add, set, unset, vanish, remove, hint,
    // holdHint, wait, tap, choose, clicked, hold, animate, park, spawn, value(of:within:), first.
}
```

**The lifecycle lives in StillburnFlow, not in the Kit** (critic R5). Everything `AppModel` used to decide (0.4
Background, `resume-active`, `err-retry`, restart after Erase, the foreground flush, resend and reconcile) is in
`FlowHost`, which has no SwiftUI. `WalkRunner` drives it, so those paths are walk-tested; `AppModel` (3.12) only maps
`ScenePhase` onto it. Not named `Host`: Foundation exports `Host` (NSHost), and the name is ambiguous in every file
that imports Foundation (`probe-contracts/`).

```swift
// StillburnFlow/Host/FlowHost.swift (S0 writes the skeleton from the prototype's ScriptedRun; C owns it after)
public enum LifecyclePhase: String, Codable, Sendable { case active, inactive, background }
public final class FlowHost {
    public init(services: Services, clock: StageClock, flags: FlowFlags)
    public private(set) var stage: Stage
    public private(set) var covered: Bool                  // privacy cover while not active (E3)
    public func start()                                    // SessionBootstrap.ensure, outbox flush, unfinished purchases, Flow.boot()
    public func restart() async                            // cancel, await, stage.clear(), log `relaunch`, new Flow, boot()
    public func scene(_ p: LifecyclePhase)                 // 0.4 Background, including the night check on .active
    public func dayTick()                                  // wall-clock check while active: the 04:00 turn, the three-hour
                                                           // disclosure (R19). The app's timer calls it; walks send `tick`
    public func openMenu()                                 // -> Flow.openKeeping()
    public func openMark() -> Spawned<Void>?               // the resting lamp's mark again -> Flow.showMark (nil: no mark)
}
```

Each script file is `extension Flow`, one per JS module. Functions keep the JS names: `arrival()`, `inviteGuardian()`, `askAndRead()`, `doors()`, `shadows(_:)`, `notice()`, `tell(_:)`, `confirm(...)`, `theirStar(...)`, `turnAndRead(...)`, `showReading(...)`, `clearing(...)`, `clearAgain(...)`, `giveMark(...)`, `firstLamp(...)`, `resting(_:)`, `nightly(_:)`, `seventh(...)`, `returnVow(...)`, `shop()`, `home()`, `closeLamp(...)`, `letGo(...)`, `keepingEntry()` and the rest. Each carries a `// js: <file>#<fn> <hash>` marker (§4.4).

Banned in `Scripts/` by the lint:

- `Task {`, `async let`, `withTaskGroup` and `DispatchQueue`;
- `Date()` and `Calendar.current`;
- `print(`;
- a bare `catch {}`.

### 3.11 Phone state, outbox, reconcile, session and purchases

**Phone state** (`Store/PhoneState.swift`, S0). It keeps the web's `stillburn.v1` JSON keys.

```swift
public struct PhoneState: Codable, Equatable, Sendable {
    public var v: Int = 1
    public var warm: Warm?
    public var chart: Chart?
    public var invited: Bool?
    public var lamp: StoredLamp?
    public var past: [PastLamp]?
    public init()
}
public struct Warm: Codable, Equatable, Sendable { public var bucket: BreathBucket; public var ms: Double; public var object: WarmObject
    public var first: WarmObject?; public var switched: Bool }
// Chart and the Reading* value types are declared in StillburnRules (3.3), so Compose can build them.
public struct StoredLamp: Codable, Equatable, Sendable {
    /// native: pending-lamp (the outbox refers to it). The web's JSON has no `local`: init(from:) gives a lamp decoded
    /// without one a fresh UUID, so a web-shaped `stillburn.v1` (walk seeds, the oracle's localStorage) still reads (R3).
    public var local: UUID
    public var id: String?                  // the server's id; null until lightLamp answers
    public var night: Int
    public var lastDay: DayKey
    public var lastAt: Double               // epoch ms of the last evening
    public var vow: String?                 // "yes" | "no"; absent until the seventh question is answered
    public var reading: StoredReading
}
/// map-flow-back 4.2, exactly, with JS key names: ComposedReading's fields, flat, plus plan, matter and mark (the web
/// stores `{...compose(...), plan, matter, mark}`). `mark` is null when the matter has no mark. Her told words (`text`)
/// are never part of it.
public struct StoredReading: Codable, Equatable, Sendable {
    public var sealedDay: DayKey; public var dateLabel: String; public var line: String; public var lot: ReadingLot
    public var block: Block; public var blockName: String; public var verdict: [String]; public var special: String?
    public var still: Bool; public var loosen: Loosen; public var loosenText: String; public var when: ReadingWhen?
    public var between: ReadingBetween?; public var remedy: Remedy; public var foretold: String?; public var guardianLine: String
    public var bija: String; public var byChart: String; public var door: Door; public var shadow: ShadowKey; public var source: String
    public var plan: Plan; public var matter: String?; public var mark: ReadingMark?
    public init(_ c: ComposedReading, plan: Plan, matter: String?, mark: ReadingMark?)
    public var composed: ComposedReading { get }
}
public struct PastLamp: Codable, Equatable, Sendable { public var day: DayKey; public var outcome: CloseOutcome }

public protocol PhoneStore: AnyObject {
    func get() -> PhoneState
    func set(_ patch: (inout PhoneState) -> Void)        // logs `store <keys>` to the transcript when recording
    func clear()
}
```

**`FilePhoneStore`** (C):
- One file, `Application Support/Stillburn/phone.json`.
- Written atomically with `.completeFileProtection`, and `isExcludedFromBackup = true`.
- Cached in memory.
- An unreadable file reads as empty, but is first moved aside to `phone.unreadable.json` (kept on the phone, never
  sent, never overwritten), so a decoding bug cannot silently erase a lamp; Reconcile can then adopt a lit lamp from
  the server (R01). A higher `v` reads as empty and is never overwritten. Decoding is tested against web-shaped JSON (R3).
- The night's gift words, the told words, the probe answers and their birth date are never stored.

**Outbox** (`Store/Outbox.swift`, C):

```swift
public struct OutboxRecord: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case profile, lightLamp, tend, close }
    public var kind: Kind
    public var lamp: UUID?                  // StoredLamp.local
    public var body: Data                   // the request JSON; never free text
    public var firstTried: Date
    public var tries: Int
    public var nextAt: Date
}
public protocol OutboxStore: AnyObject { func load() -> [OutboxRecord]; func save(_ records: [OutboxRecord]) }
public final class Outbox {
    public init(store: OutboxStore, api: StillburnAPI, day: DayClock)
    public func enqueue(_ r: OutboxRecord)
    @discardableResult public func flush() async -> [OutboxRecord.Kind: Int]
    public func clear()                     // Erase everything (R6): nothing queued for an erased account is ever sent
    public static let backoff: [TimeInterval] = [30, 120, 600]     // then once per launch
    public static let maxAge: TimeInterval = 14 * 86_400
}
```

**Outbox rules:**
- Ordering: `lightLamp` goes before that lamp's `tend`s. A `close` goes behind the lamp's queued `tend`s and replaces a queued
  `close` of the same lamp: the server closes a lamp only after its seventh tend, and answers 409 `not yet` before it
  (amended 2026-12-10, merge review: the first rule dropped the tends, so the close was refused and then dropped too).
- A record is dropped on a definitive answer: 2xx, `already`, `lampNotFound` or `notYet` (`notYet` is logged).
- A record is also dropped once it is 14 days old.
- The outbox flushes at launch, on `.active`, and after any successful call.

**Erase everything** (keeping.js `forgetView`; B ports it, critic R6). The order is the web's, plus two native wipes:
1. `api.deleteAccount()` (401 counts as done). On any other failure: the `KEEPING.forgetFailed` status line, both
   buttons enabled again, nothing wiped (walk F19b).
2. `phone.clear()`, `outbox.clear()`, `tokens.clear()`. The web has no outbox and its cookie dies with the session;
   natively a queued `tend` or `lightLamp` must never reach the next account, and a stale token must not be sent.
3. The `KEEPING.forgetDone` line, then `wait(FAST ? 400 : 1800)` and `flow.requestRestart()` (the web's
   `location.replace`). `FlowHost.restart()` boots a fresh run on the emptied stores.
4. Unfinished StoreKit transactions are not touched: they stay Apple's, and a 403 `account` stays unfinished (E6).

**Reconcile** (`Store/Reconcile.swift`, C), for contract A.3:

```swift
public enum ReconcileAction: Equatable, Sendable {
    case adopt(LampDTO)               // a lit lamp the phone lacks: adopt without her words (Q-adopt default)
    case closeAgain(LampDTO, CloseOutcome, day: DayKey)   // lit on the server, let go on the phone (its sealed day in
                                      // `past`): not adopted back; the close is sent again on a day the server takes
    case closeLocal(LampStatus)       // lapsed, tied or returned on the server: close on the phone, never tend
    case register(UUID)               // a phone lamp without a server id: queue lightLamp
    case resendProfile                // user.mansion is null but the phone has a chart
}
public enum Reconcile { public static func plan(phone: PhoneState, me: MeResponse, today: DayKey) -> [ReconcileAction] }
```

**Session and purchases** (`Store/SessionBootstrap.swift`, `Store/PurchaseCoordinator.swift`; C):

```swift
public final class SessionBootstrap {
    public init(api: StillburnAPI, tokens: TokenStore, policy: SessionPolicy)
    /// .invite: with no stored token returns nil (the gate runs). .open: creates the account silently, retry-safe with S3.
    public func ensure(invite: String?) async throws -> MeResponse?
}
public enum VerifyOutcome: Equatable, Sendable { case counted(WalletDTO), finishedUncounted(String), keep(String), rejoin }
public enum FinishRule {
    public static let finishReasons: Set<String> = ["bundle", "environment", "product", "quantity", "format"]
    public static func outcome(_ r: Result<VerifyResponse, APIFailure>) -> VerifyOutcome   // the table in 0.4
}
public final class PurchaseCoordinator {
    public init(api: StillburnAPI, purchases: Purchases, onWallet: @escaping (WalletDTO) -> Void)
    public func start()                     // one Transaction.updates listener for the app's life (FlowHost owns it, R5)
    public func resendUnfinished() async    // at launch and on .active; 403 account retried at most daily
    public func verify(_ p: SignedPurchase) async -> VerifyOutcome
}
```

Known gap (merge review, 2026-12-10): `me()` is nil for any non-2xx answer, as in api.js. Under `.open`, a 5xx at launch
would therefore clear the token and create a second account. Before `.open` ships with S2 and S3, the contract gets a call
that tells a 401 from other failures, and the bootstrap rejoins only on a 401. Under `.invite`, today, nothing is sent.

### 3.12 Kit contracts (`StillburnKit`; S0 declares, D and E implement)

```swift
/// A thin SwiftUI wrapper (R5): every decision is FlowHost's (3.10), so walks test it.
@Observable public final class AppModel {
    public init(host: FlowHost)
    public let host: FlowHost
    public func onScenePhase(_ phase: ScenePhase)          // -> host.scene(.active / .inactive / .background)
    public func openMenu()                                 // chrome menu entry -> host.openMenu()
    public func openMark()                                 // a button tagged `opens: .mark` -> host.openMark()
}
public struct StillburnRoot: View { public init(model: AppModel) }  // also bridges the system settings into \.access
public struct StageView: View { public init(stage: Stage) }         // reads \.metrics, \.stageTime, \.access, \.renderMode
/// The app's own copy of the accessibility settings (R8). `accessibilityReduceMotion` and `colorSchemeContrast` are
/// read-only in SwiftUI (a snapshot cannot set them: probe-contracts/Setters.swift), so views read only `\.access`;
/// the root fills it from the system, and snapshots set it directly.
public struct Access: Equatable, Sendable { public var reduceMotion: Bool; public var increaseContrast: Bool; public var boldText: Bool
    public init(reduceMotion: Bool = false, increaseContrast: Bool = false, boldText: Bool = false) }
/// `.snapshot`: platform controls draw their snapshot face, scroll containers lay out flat (R9, §6).
public enum RenderMode: Sendable, Equatable { case live, snapshot }
public struct AccessKey: EnvironmentKey { public static let defaultValue = Access() }
public struct RenderModeKey: EnvironmentKey { public static let defaultValue: RenderMode = .live }
extension EnvironmentValues { public var access: Access { get set }; public var renderMode: RenderMode { get set } }
public struct Metrics: Equatable, Sendable {
    public var width, height, top, bottom: Double
    public init(width: Double, height: Double, top: Double, bottom: Double)   // public: snapshots and Desk build sizes
    public var compact: Bool { get }                       // height <= 700
    public func vw(_ k: Double) -> Double
    public func clamp(_ lo: Double, vw k: Double, _ hi: Double) -> Double
    public static let pro = Metrics(width: 402, height: 874, top: 62, bottom: 34)
    public static let se = Metrics(width: 375, height: 667, top: 20, bottom: 0)
    public static let max = Metrics(width: 440, height: 956, top: 62, bottom: 34)
}
public enum StageTimeSource: Sendable, Equatable { case live, fixed(StageMS) }
public struct StageTimeKey: EnvironmentKey { public static let defaultValue: StageTimeSource = .live }   // hand-written: no @Entry
public struct MetricsKey: EnvironmentKey { public static let defaultValue: Metrics = .pro }
extension EnvironmentValues { public var stageTime: StageTimeSource { get set }; public var metrics: Metrics { get set } }
public enum Palette { public static let night, pearl, pearlDim, pearlFaint, hair, mint, paper, cinnabar, cinnabarDeep, ember: Color
    /* plus the named light literals of map-look 1.1 */ }
public enum Faces { public static func register()
    public static func cormorant(_ size: Double, weight: Font.Weight = .regular, italic: Bool = false) -> Font
    public static func inter(_ size: Double, weight: Font.Weight = .regular) -> Font
    public static func mono(_ size: Double) -> Font; public static func deva(_ size: Double, weight: Font.Weight = .semibold) -> Font }
// E: pure gesture models (Foundation only, unit-tested)
public struct RingDrag { public init(); public mutating func sample(angleDeg: Double, at ms: Double)
    public var velocity: Double { get }                    // deg/ms over the last 120 ms; < .05 counts as .6
    public func spin(reduceMotion: Bool) -> (turns: Double, ms: Double) }   // 1 + min(3, 1.2v); min(5600, 2600 + 1.6 deg) or 600
public struct HazeGrid { public init(width: Double, height: Double); public mutating func wipe(at p: Point2)
    public var cleared: Double { get }; public static let need = 0.55; public var brush: Double { get } }   // 24x32, alpha < 90/255
public struct TraceModel { public init(path: [Point2]); public mutating func move(to p: Point2) -> Double; public var done: Bool { get } }
public struct HoldTracker { public init(ms: Double, accumulate: Bool); public mutating func press(at t: Double)
    public mutating func release(at t: Double); public func progress(at t: Double) -> Double; public var complete: Bool { get } }
public struct EyesModel { public init(points: [Point2]); public mutating func tap(_ p: Point2) -> Int? }   // nearest unopened within 64 pt
public enum MarkImage { public static func png(_ m: MarkGlyph) -> Data? }        // 1080 x 1620, "STILLBURN"; MarkGlyph carries bija and natal
/// E, pure: the Reply an accessibility action sends for each gesture Ask (hold-a11y), unit-tested (R10).
public enum A11yReplies { public static func reply(for ask: Ask, at t: StageMS) -> Reply?
    public static func actionName(for ask: Ask) -> String? }       // the action's English name; nil for asks with a plain button
/// D: the share sheet for `Ask.keep` (R11). iOS: UIActivityViewController with the PNG, answering `.kept(completed)`.
/// macOS (Desk, snapshots): writes the PNG to a temporary folder and answers `.kept(true)`.
public struct ShareSheet: View { public init(png: Data, done: @escaping (Bool) -> Void) }
```

Gestures: every gesture view has an accessibility action that sends the same `Reply` (`hold-a11y`), taken from `A11yReplies`. Views never call the API or the stores. They only call `stage.answer(_:_:)` and the four `StageActions` (`\.stageActions`: `openMenu`, `open`, `buy`, and `openMark`, for a button tagged `opens: .mark` that no prompt owns; the review of 2026-12-10).

Rules for every Kit view (R12):
- Staged copy is drawn with `Text(verbatim:)` or a `String` value. A literal `Text("…")` is a localisation key that
  parses Markdown (`*`, `_`), and interpolating non-text values into one is deprecated in the 26 SDK.
- Her words (fields, the matter line, gift words) carry `.privacySensitive()` (E3).
- iOS-only code sits in `Kit/Platform/iOS/*.swift`, files that import only Apple frameworks and expose plain
  closures or classes; a cross-platform file adapts them to the protocols. `ios/test.sh --ios-typecheck` type-checks
  that folder for Mac Catalyst (iOS 17 API surface) with the CLT's macOS SDK (§8.3).

### 3.13 Test support (`StillburnTestSupport`)

```swift
public struct WalkResult { public let outcome: WalkOutcome; public let transcript: Transcript; public let phone: PhoneState
    public let requests: [RequestLog.Entry]; public let stagedStrings: [String] }
public enum WalkOutcome: Equatable, Sendable { case finished, parked, failed(String), stuck(String) }
public final class WalkRunner {                                  // S0
    public init(walk: Walk, api: StillburnAPI, phone: PhoneStore, outbox: OutboxStore, purchases: Purchases, tokens: TokenStore)
    public private(set) var host: FlowHost                       // the runner drives the lifecycle, not a bare Flow (R5)
    public var checkpoint: ((Prompt, Stage) -> Void)?           // snapshots hook here
    public func run() async -> WalkResult                        // every launch in the walk
    public func run(toPrompt k: Int) async -> WalkResult         // KillTests
    public func kill() async                                     // cancel the run task and let it unwind
}
public struct Walk: Codable, Sendable { /* 5.1 */ public static func load(_ id: String) throws -> Walk; public static func all() throws -> [Walk] }
/// One entry of a launch's `answers` (5.1), in Walk.swift (S0). Declared here so B and C compile alone (R13).
public enum WalkAnswer: Codable, Sendable, Equatable {
    case tap, choose(String), clicked(String), hold([Double]?), breath(ms: Double), take(object: WarmObject, first: WarmObject?)
    case dates(DayKey), text(String?), notice(ai: Bool, health: Bool), wipe, eyes, ring(degPerMs: Double), trace, swipe, gather
    case keep(Bool), buy(Buy), sheet(Sheet)
    case phase(LifecyclePhase)                                   // R5: background / inactive / active, within a launch
    case tick(String)                                            // R5: "04:01" — move the day clock there and call host.dayTick()
    public enum Buy: String, Codable, Sendable { case purchased, pending, cancelled, failed }
}
/// The walk's `server` object (5.1), in Walk.swift (S0): read by FakeServer (C) and by the oracle's server (B).
public struct FakeServerConfig: Codable, Sendable, Equatable {
    public var ai: Bool; public var model: String?; public var freeLamps: Int; public var session: String   // "invite" | "open"
    public var purchases: Bool; public var noticeVersion: String?
    public var provider: String?                                 // R21: a neutral stand-in such as "Example Model Co"; never a real provider
    public var offers: String?; public var canPay: Bool?        // "ok" | "fail" | "empty"; R4 (walks P06, P07)
    public var seed: String?                                     // a named server state for R walks: "lit", "lapsed", "mansionNull", ...
}
public struct WalkFault: Codable, Sendable, Equatable { public var call: String; public var delayMs: Double?; public var status: Int?
    public var error: String?; public var offline: Bool? }
public enum WalkPolicy { public static func plan(_ p: Prompt, answer: WalkAnswer, stage: Stage) throws -> (Reply, at: StageMS) }
/// A conformer to the nonisolated, Sendable `StillburnAPI` in a MainActor-default target compiles either as written
/// or marked `nonisolated` with a lock round its state (probe-contracts `TapeAPI`, `TapeAPI2`, Swift 5 mode). Prefer
/// `nonisolated` + lock where nothing MainActor is read (TapeAPI); FakeServer reads the MainActor DayClock, so it awaits it.
nonisolated public final class TapeAPI: StillburnAPI, @unchecked Sendable { public init(tape: Tape, log: RequestLog) }   // B: unmatched request = failure
public final class FakeServer: StillburnAPI, @unchecked Sendable { public init(_ c: FakeServerConfig, day: DayClock) }   // C
public final class FakePurchases: Purchases { public init(script: [WalkAnswer.Buy], offers: String?, canPay: Bool) }   // C
public final class MemoryPhoneStore: PhoneStore { public init(_ s: PhoneState = .init()) }
public final class MemoryOutboxStore: OutboxStore { public init() }
public final class WalkDayClock: DayClock { public init(start: Date, zone: TimeZone, clock: StageClock); public func advance(days: Int, at: DateComponents?) }
public enum StringChecks { public static func problems(in s: String, context: String) -> [String] }
public enum Invariants { public static func check(_ r: WalkResult, walk: Walk) -> [String] }
```

---

## 4. Parity tools (words, rules, fixtures, script map)

Three layers, three mechanisms:

| Layer | Mechanism |
|---|---|
| Data (strings, tables) | Generated into Swift from web/js |
| Verbs (rules and copy functions) | Ported by hand, then checked against JavaScriptCore fixtures |
| Scripts | Ported by hand, then checked by walk transcripts against the web oracle (§5) |

### 4.1 `ios/tools/make-words.mjs` (A)

- **Run:** `node ios/tools/make-words.mjs [--repo <dir>] [--check]`.
- **Reads:**
  - `web/js/copy.js`;
  - the table exports of `rules.js` (`MANSIONS`, `MANSION_STARS`, `SHADOWS`, `BLOCK_NAMES`, `ACT_NIGHTS`, `TRIGRAMS`, `GRADES`, `KIND_NAMES`, `GOOD_BETWEEN`, `OBJECT_REMEDY`, `DOORS`, `DOOR_NAMES`, `GUARDIAN_KEYS`);
  - the pattern lists of `safety.js` and `bounds.js`;
  - the help lines of `where.js` and `copy.js CRISIS`;
  - `glyphs.js OBJECT_SVG` and the seal geometry;
  - the inline literals of the screen modules (map-flow-front Appendix B; map-logic §2.3).
- **Private tables** (for example the safety lists) are reached by importing a temporary copy of the module with `export { … }` appended for a named list of constants. A name that disappears from the web source fails the run.
- **Private tables used only inside the 33 functions** (`PLAIN_WHY`, `TONIGHT_TAIL`, the month abbreviations) are copied by hand into `Copy+Functions.swift`. The function rows of `copy.json` verify them.
- **Writes** these files, each headed `// GENERATED by ios/tools/make-words.mjs from web/js/<file> sha256:<8 hex>. Do not edit.`:
  - `Words.generated.swift`;
  - `Tables.generated.swift`;
  - `InlineWords.generated.swift`;
  - `SafetyPatterns.generated.swift`;
  - `BoundsPatterns.generated.swift`;
  - `Glyphs.generated.swift`.
- **The Swift it emits:**
  - no `Any`;
  - maps keyed by the Keys enums;
  - every non-ASCII scalar written as `\u{…}`, so the Devanagari survives byte for byte and the lint can see every scalar.
- **Checks on every run, which fail it:**
  - any Han, kana or CJK punctuation in any emitted string;
  - an animal word outside the allowlist (§5.5);
  - copy.js `GUARDIANS[*].bija` and `.iast` differing from `data/guardians.json` (read only for those two fields);
  - an inline literal the extractor cannot classify, listed for review.
- **`--check`:** regenerates into a temporary folder and diffs.
- **`NativeWords.swift` is hand-written**, for copy the web lacks:
  - the under-18 stop;
  - the offline gate;
  - the purchase states (pending, failed, unavailable, purchases off, waiting);
  - the `NSPhotoLibraryAddUsageDescription` string;
  - About and Report, if D4 or D9 add them.

  Each entry carries `// native: <deviation id>`. `// COPY-PENDING` marks a line the user has not approved, and `lint --release` fails while any remains.

### 4.2 The parity-fixture generator (A; from `tools-proposal/`, preview output in `fixtures-preview/`)

- **Files:** `ios/tools/fixtures/make-fixtures.mjs` is the orchestrator, run with Node. `ios/tools/fixtures/engine.mjs` is the worker, run with `/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc -m`.
- **Run:** `node ios/tools/fixtures/make-fixtures.mjs [--repo <dir>] [--out <dir>] [--check]`.
- **Output:** `ios/StillburnKit/Tests/StillburnRulesTests/Fixtures/`, committed.
- **Engine:** JavaScriptCore, never Node. Apple's ICU is the one Foundation and Safari read. Node's ICU 78.3 differs on 447 days.
- **Processes:** one jsc process per part. The civil part runs one process per zone (`TZ=<zone>`).
- **Zone names:** Apple's own list comes from JXA (`NSTimeZone.knownTimeZoneNames`).
- **Determinism:**
  - no clock is read;
  - randomness comes from `mulberry32`, seed 20261210;
  - stable row order, one row per line;
  - two runs give the same sha256.
- **`--check`:** regenerates into a temporary folder and fails on any difference.
- **The month table:** `calendar.json` carries `months`, the 2,489-row lunar month table. `make-fixtures` also emits `LunarTable.generated.swift` from it, so the app's table and the fixture are one artefact. The packing is a compact string literal of fixed-width rows, parsed once. This avoids a 2,489-element array literal that would strain the type checker.

| File | Covers | Rows | Size (preview) |
|---|---|---|---|
| `calendar.json` | `lunarOf` (as the month table), `mansionOf`, `branchOf`/`chartOf`, `weekdayOf`, `specialNight`, `holidayOf` for every day 1900–2100; `parseDayKey`, `addDays` and `daysBetween` cases; the two raw-day-0 dates | 73,414 days, 2,489 months | 348,025 B |
| `kinds.json` | `steps`, `kindOf`, `betweenOf`, `currentOf`, all 27×27 | 729 | 20,644 B |
| `lots.json` | `castLot` over its whole domain (sums 4..81 × matter 1..12); the worked example; `matterNumber` on whitespace edges and the eval lines; `lotFor` on 2,000 nights | 936 + 36 + 2,000 | 111,750 B |
| `nights.json` | kinds of nights 1..7, still nights, specials, `loosenNight` per class, `whenToAct` per act: every natal × every sealing day 2026-12-01..2027-03-31, plus 2,000 random | 5,267 | 592,776 B |
| `tonight.json` | `tonightOf` and `tonightLine`: 60 lamps × nights 1..9 × 3 plans, plus the whole flag space as indexes into 263 distinct lines | 1,620 + 12,672 | 538,327 B |
| `readings.json` | `skeleton`, `compose` (the whole reading), `markOf`, `markFor` over 240 scenarios; `shadowOf`; `blockFor` and `chooseRemedy` exhaustively | 240 + 65 + 80 + 1,120 | 632,595 B |
| `copy.json` | every static string by key path (722 copy.js entries, 285 rules.js word-table entries); every function over its inputs | 1,007 + 3,817 | 443,946 B |
| `civil.json` | per zone (11 zones): `civilOf`, hour, minute, weekday, `guessDoor`, the arrival line and `arrivalMeta`; a week hourly, the holidays, 15-minute steps across both DST changes | 5,767 | 556,319 B |
| `moon.json` | `moonAge`, `moonPhase`, `isFullMoon` every 12 h, 2026–2028 | 2,192 | 153,450 B |
| `safety.json` | `flagsCrisis` over the server test lists, 274 eval texts and generated variants; `normalised` cases | 2,461 (1,048 flagged) | 104,492 B |
| `bounds.json` | `declineOf` over the test lists, eval texts and generated variants | 1,028 | 55,792 B |
| `where.json` | `countryOf` for 503 zones × 13 language lists; help lines; emergency numbers | 503 × 13 | 16,199 B |
| `glyphs.json` | `OBJECT_SVG`, seed syllables with their scalars, eye points, seal geometry | | 2,477 B |
| `meta.json` | engine, OS version, sha256 of every source and fixture | | 2,952 B |
| **total** | | | **3.58 MB (about 0.32 MB gzipped)** |

**How the Swift tests read them** (`StillburnRulesTests`, map-logic §5.3):

- One small `JSON` value type, with `fixture(_ name:)` and `expectRows(_ misses:_ what:)`. Each `@Test` walks every row and collects the mismatches, then reports the count and the first eight.
- Swift results are encoded with the JS key names and compared as `JSON`, with a path-of-first-difference message.
- Strings are compared as `unicodeScalars` arrays.

The tests:

| Test | Reads | Compares |
|---|---|---|
| `mansionEveryDay`, `lunarMonths`, `specialAndHoliday`, `guardianByYear`, `tableMatchesFoundation` | calendar | The last walks all 73,414 days through `FoundationLunar`, so an OS ICU change shows up |
| `kindsAndBetween` | kinds | |
| `castLotDomain`, `matterNumber`, `lotFor` | lots | |
| `lampNights`, `loosen`, `whenToAct` | nights | |
| `tonightOf`, `tonightLineFlagSpace` | tonight | |
| `composeReading`, `markOf`, `markFor`, `remedyAndBlock` | readings | |
| `staticWords`, `wordFunctions` | copy | |
| `civilNight(zone:)` | civil | Parameterised over the 11 zones. The zone is passed in; the process zone is never changed |
| `moon` | moon | Age within 1e-9 days |
| `crisisCheck`, `normalised` | safety | |
| `declines` | bounds | |
| `countryOfZone` | where | |
| `glyphData` | glyphs | |

### 4.3 `StillburnParity` (A; graft G13)

`swift run StillburnParity [--cases 100000] [--seed 20261210] [--only <fn>]`

- **What it loads:** a classic-script bundle of `rules.js`, `copy.js`, `safety.js`, `bounds.js` and `where.js`, made by `ios/tools/parity/bundle.mjs`. The bundle goes into a `JSContext` (JavaScriptCore.framework, macOS).
- **Functions fuzzed:**
  - `flagsCrisis`, `normalised` and `declineOf`, on mutated corpus texts plus random Unicode, whitespace and leetspeak;
  - `matterNumber`, `castLot` and `lotFor`;
  - `civilOf` and `guessDoor`, on random instants in the 11 zones;
  - `arrivalLine`, `tonightLine`, `loosenNight` and `whenToAct`;
  - `JS.trim`, `splitSpaces`, `lower` and `length`.
- **Output:** the mismatches; exit status 1 on any.
- **Status:** it is not part of `swift test`. A runs it before landing, and the lead runs it after web changes to `safety.js` or `bounds.js`.

### 4.4 `ios/tools/script-map.mjs` (B)

- **Markers:** every ported function carries `// js: <file>.js#<function> <hash8>` on the line above it.
  - `hash8` is the first 8 hex characters of the sha256 of the JS function's source, with whitespace collapsed.
  - Deviations carry `// native: <id>` instead.
- **`--check` fails on:**
  - stale: the hash differs, so the web function changed;
  - missing: a JS function in a ported module has no marker;
  - orphan: a marker names a function that no longer exists.
- **Allowlist,** never ported because they are DOM plumbing: `h`, `fit`, `centreOf`, `svg`, `ensureFx`.
- **`--update`** rewrites hashes only for functions listed on the command line. A human has re-ported each one before running it.

### 4.5 `ios/tools/sync.mjs` (S0 shell; each stream registers its checks)

`node ios/tools/sync.mjs --check` runs these and fails on the first that fails:

- `make-words --check`;
- `make-fixtures --check`;
- `script-map --check`;
- `walk/run.mjs --check`, which regenerates goldens and tapes into a temporary folder and diffs them. It runs only with `--walks`, because it takes minutes.

`--update` regenerates everything. A copy-only web edit becomes one `--update` and a commit, with no Swift edit.

**Fast path.** `meta.json` and each tape header record the sha256 of every web source they were made from. When all of them match, `--check` passes without regenerating. `--full` forces regeneration.

---

## 5. The headless flow driver

One walk file drives two runners:

- the **web oracle** (`ios/tools/walk/run.mjs`) runs the real `web/js` under Node with a DOM shim. It writes the golden transcript and the tape of server answers;
- the **Swift runner** (`WalkRunner`) runs the ported scripts on a `VirtualClock`. Its transcript must equal the golden.

### 5.1 The walk file (`Tests/StillburnFlowTests/Walks/walks/<id>.json`)

```json
{
  "id": "F02",
  "about": "AI on, notice agreed, the model's line accepted first time",
  "start": "2026-12-10T21:30:00",
  "zone": "America/New_York",
  "languages": ["en-US"],
  "storefront": "USA",
  "pace": "normal",
  "phone": "fresh",
  "server": { "ai": true, "model": "fake", "freeLamps": 1, "session": "invite", "purchases": true },
  "oracle": "web",
  "launches": [
    { "answers": [
        { "tap": {} }, { "breath": { "ms": 4200 } }, { "take": { "object": "lamp" } }, { "tap": {} },
        { "dates": "1994-03-02" }, { "wipe": {} }, { "eyes": {} }, { "hold": {} }, { "choose": "love" },
        { "choose": "left" }, { "notice": { "ai": true, "health": true } },
        { "text": "SENTINEL-TOLD the matter in her words" }, { "choose": "#0" }, "..."
      ],
      "until": "park" },
    { "advance": { "days": 1, "at": "21:40" }, "answers": ["..."], "until": "park" }
  ],
  "faults": [ { "call": "reading", "delayMs": 17000 } ],
  "checkpoints": [ { "name": "burn-half", "ask": "hold", "progress": 0.5 } ],
  "sentinels": { "told": "SENTINEL-TOLD", "gift": "SENTINEL-GIFT", "theirBirth": "1990-07-04" }
}
```

| Field | Meaning |
|---|---|
| `phone` | `"fresh"`, or a `PhoneState` JSON to start from |
| `server` | Configures the oracle's in-process server, `FakeServer`, or the live server |
| `oracle` | `"web"` (golden from run.mjs) or `"ios"` (a reviewed `.ios.txt`, for walks that pass through a deviation) |
| `answers` | Consumed in order. The kind must match the prompt's kind, or the walk fails with `expected <kind>, prompt was <kind>`. A `choose` answer names the value the script passes to `choose()` (a JS key such as `love`), or `#<index>` for a button whose value is not a string. The transcript logs the visible label |
| `"sheet": {"open": "keeping"}` | Opens the corner sheet at the next prompt |
| `until` | `park`, `end`, or `prompt:<n>` |
| `advance` | Ends the launch (the run is cancelled, as a kill), moves the day clock, and boots a new `Flow` with the same stores and server state |
| `cleared` | `true` on a later launch: before it boots, the phone forgets everything it keeps but its session. The oracle drops the page's storage and keeps its cookie (iOS clears a page's storage after a week unused); `WalkRunner` clears `PhoneState` and the outbox and keeps the token (a reinstall, the Keychain kept). Nothing in the transcript says so (walk F26) |
| `{"phase": "background"}` … `{"phase": "active"}` | R5. Sent to `FlowHost.scene` at the next prompt without ending the launch: the cover, the clock pause, the foreground flush, resend and reconcile, the night check. `ios` walks only (the web has no lifecycle) |
| `{"tick": "04:01"}` | R5. Moves the day clock to that time (the next day if needed) while parked and calls `host.dayTick()`. `ios` walks only |
| `server.offers`, `server.canPay` | R4. `"fail"` or `"empty"` App Store offers, and `canMakePayments` false, for `FakePurchases` |
| `server.seed` | A named server state for R walks (a lit lamp the phone lacks, a lapsed lamp, `mansion` null) |
| `server.provider` | R21. The provider name the notice shows. Walks use one neutral stand-in, never a real provider (goldens and tapes are committed to a public repository); unset would show `[LLM_PROVIDER_NAME]`, which `StringChecks` rejects |

**Dwell rules** are identical in both runners (`policy/index.mjs` and `WalkPolicy.swift`):

| Answer | When it is given |
|---|---|
| choose | prompt time + 1200 |
| tap | max(arm time, posted + delay + 900) |
| hold | press at + 600, holding ms + 50; accumulating holds release and press again 500 ms apart |
| text | sent at + 1500 |
| breath | held for `ms` |
| ring | the given speed |
| wipe, trace | the policy's fixed paths at 16 ms steps |

### 5.2 The Swift runner (`WalkRunner`, S0; the prototype's `ScriptedRun`)

1. **Build the run:**
   - `VirtualClock(pace:)` and `Stage(clock:, record: true)`;
   - `WalkDayClock(start:zone:clock:)`, so day time = start + stage ms + advances;
   - services: `TapeAPI(tape)` for web walks, or `FakeServer` for iOS walks; `MemoryPhoneStore(walk.phone)`; `MemoryOutboxStore`; `FakePurchases`; `MemoryTokenStore`; `SilentHaptics`; a recording `Links`; a fixed `Storefront`;
   - `Flow(stage:services:flags:)`;
   - `stage.spawn { try await flow.boot() }`.
2. **Answer each prompt:** `stage.onPrompt` takes the next answer, checks its kind and computes its time by the dwell rule. It then `clock.schedule(at:)`s `checkpoint?(prompt, stage)` followed by `stage.answer(id, reply)`.
3. **Loop:**
   - If the main task has finished, end the launch.
   - If `ledger.quiet` is true:
     - if `clock.advance()` succeeds, continue;
     - otherwise, if the only open prompt is `.parked`, report `parked`;
     - otherwise report `stuck(...)`, with the open prompts.
   - If it is not quiet, `await Task.yield()`. Real I/O, as in live walks, keeps the ledger busy, so virtual time waits for it.
4. **At `until`:** `kill()` cancels the run task and awaits its unwinding. Then apply `advance`, and boot again for the next launch.
5. **Return `WalkResult`:**
   - the transcript;
   - the final `PhoneState`;
   - every request from `RequestLog`;
   - every staged string.

The runner never sleeps for real, so a walk of seven nights runs in well under a second.

### 5.3 The web oracle (`ios/tools/walk/run.mjs`, B)

`node ios/tools/walk/run.mjs [--all | <ids…>] [--check] [--out <Walks dir>]`. Each walk runs in a fresh Node process:

1. **Virtual clock first.** `clock.mjs` installs a virtual `Date`, `setTimeout`, `setInterval`, `requestAnimationFrame` and `performance.now` on `globalThis`, starting at `walk.start` in `walk.zone` (`TZ` is set for the process). Node core captured its own timers at startup, so `http` and `fetch` keep real time. Only the web modules and the server's `Date` see walk time. That is what keeps the server's ±1 and ±2 day windows consistent with the walk.
2. **The real server, in the same process.** `server.mjs` starts the real `createApp` on a loopback port, built the way `probe/fixtures.mjs` builds it:
   - an in-memory store;
   - `fakeLlm()` from `server/test/helpers/server.js`, or no model;
   - the stand-in App Store from `server/test/helpers/apple.js`;
   - one invite with 10,000 seats.
3. **The DOM and the web modules.**
   - `shim.mjs` (grown from `proto-script/js/dom-shim.mjs`) provides the DOM, `localStorage`, `matchMedia`, `location` and `navigator.languages`.
   - `loader.mjs` swaps `fx.js` for `fx-stub.mjs`, which logs each effect and resolves after its duration.
   - `api.js` is redirected to the loopback base URL.
   - `localStorage` is seeded from `walk.phone`.
   - Then `web/js/main.js` is imported, and the web boots itself.
   - **The lunar shim (R14).** `walk/lunar-shim.mjs` is installed before any web module loads. It wraps
     `Intl.DateTimeFormat` so that a formatter with the Chinese calendar (`calendar: 'chinese'` or `-u-ca-chinese`)
     answers `formatToParts` from the month table in `Tests/StillburnRulesTests/Fixtures/calendar.json`, the
     JavaScriptCore table the app ships. Node's ICU 78.3 differs from Apple's on 447 days (for example the 2027 new
     year: Node says 7 February, Apple 6 February), so without the shim a golden in such a window would hold Node's
     lot and kinds and the Swift run would rightly differ. Every other `Intl` use is untouched. Walk N15 proves it.
   - **Reload (R6).** `location.replace` and `location.reload` end the launch the way `advance` does, but in place:
     the transcript logs `relaunch`, `localStorage` and the server are kept, and `main.js` is imported again in a
     fresh module graph (a new `vm` context, or a cache-busting query on every module URL). F19's fresh start after
     Erase is then compared like any other launch.
4. **Prompts.** The shim sees each awaited interaction: a listener registered on a control while a script promise is pending. The policy then dispatches synthetic events at the dwell times, using `pointerdown`, `pointermove` and `pointerup` sequences for holds, the ring, the wipe and the trace.
5. **The run loop.** It advances virtual time only when no fetch is in flight and the microtask queue is empty. The shim counts in-flight fetches, which plays the role of the Swift ledger.
6. **Output.**
   - `golden/<id>.txt`: the transcript, from shim hooks on DOM mutations, class changes, fetches, `localStorage` writes and fx calls;
   - `tapes/<id>.json`: each request (method, path, canonical body) with its status and body.
   - Ids, tokens, `appAccountToken` and JWS strings are normalised to `<id:n>`, `<token>`, `<acct>` and `<jws:n>` in both files.
7. **`--check`** regenerates into a temporary folder and diffs. Two runs must be identical.

**Day-1 gate for B:** F02 runs across the network in the oracle (restate, reading, lamp) and its tape replays in Swift.

**Fallback:** if a gesture cannot be driven in the shim, that walk becomes `oracle: "ios"`. The part before the gesture is still compared, in structure mode, against a truncated web run. The walk is listed in `DEVIATIONS.json` with the reason `oracle-gap`.

### 5.4 Transcript grammar (both runners, byte for byte)

```
%7.0f  screen <kind>[.<tag>…]
%7.0f  + <signature>                    e.g.  + p.voice.small "Not that one, then. That one can wait. This one first."
%7.0f  <flag> #<item>                   on, chosen, open, lit, stamped, …   ("unset <flag> #<item>" for removal)
%7.0f  vanish <n>                       remove <n>
%7.0f  hint "<text>" @<show time>
%7.0f  fx <name> <args>
%7.0f  tap | choose -> <label> | clicked <label> | hold <ms…> | breath <ms> | take <object> | dates <day>
       | text "<text>" | notice ai=<b> health=<b> | wipe | eyes <n> | ring <v> | trace | swipe | gather
       | buy <product> -> <outcome> | keep <b>
%7.0f  event <name> <k=v …>             (props sorted by key)
%7.0f  api <METHOD> <path> <canonical body> -> <status>
%7.0f  store <keys>
%7.0f  sheet open <kind> | sheet close
%7.0f  park
%7.0f  relaunch                         the web's location.replace / reload; FlowHost.restart() (R6)
%7.0f  phase <active|inactive|background> | tick <hh:mm>      ios walks only (R5)
```

`%7.0f` is the stage time in ms. Item references (`#<item>`) are the item's 1-based order of appearance within its screen.

### 5.5 What a walk test asserts (`StillburnFlowTests`)

1. **Transcript.**
   - Web walks: equal to `golden/<id>.txt` after normalisation.
   - `ios` walks: equal to `ios/<id>.ios.txt`.
   - In `--structure` mode, used until A lands, quoted text is masked and the rest compared.
   - A failure prints the first 20 lines of a unified diff.
2. **Invariants (G4):**

| Invariant | What it checks |
|---|---|
| `WordsOnlyWithConsent` | No `restate`, `reading` or other request carrying her text before consent with `aiAllowed` |
| `GiftNeverLeaves` | The gift sentinel appears in no request, event, `PhoneState` or tape |
| `BirthDateNeverLeaves` | The walk's birth date in any form (`1994-03-02`, `March 2`, the year as a token) appears in no request body. `ProfileRequest` encodes exactly `{mansion, guardian}` |
| `TextNeverStored` | The told-words sentinel, the probe answer and their birthday appear in no `PhoneState`. The sealed `line` is stored, as on the web |
| `PriceOnlyInShop` | Prices appear only in `packs` content, and packs appear only in the shop, the paywall and, if D4 (a), a Lamps page |
| `NoHanAnywhere` | Applies `StringChecks` to every staged string |
| `NoZodiac` | Applies `StringChecks` to every staged string |
| `OneLitLampOnServer` | `FakeServer`, or the tape's server state, never holds two lit lamps for one account |
| `StepAlwaysAnswerable` | Every prompt's item is on the current screen, not faded, and not hidden |

3. **Event props** match the server's whitelist: strings `^[a-z0-9_-]{1,24}$`, finite numbers, or booleans. Names are from the contract's §5 table.
4. **`StringChecks`:**
   - no Han, kana or CJK punctuation (U+2E80–2FDF, 3000–303F, 3400–4DBF, 4E00–9FFF, F900–FAFF, FE30–FE4F, FF00–FFEF, 20000–3FFFF);
   - Devanagari only inside `seal` and `guardian` content;
   - no tone-marked pinyin vowels;
   - no unfilled `[LLM_PROVIDER_NAME]`;
   - no zodiac animal word (Rat, Ox, Tiger, Rabbit, Hare, Dragon, Snake, Horse, Goat, Sheep, Ram, Monkey, Rooster, Dog, Pig, Boar, and plurals) outside the set phrases "Two Tigers, One Bowl", "Two tigers, one bowl", "the other tiger", "The Tiger's Tail", "You step on the tiger's tail", "The Ram at the Fence" and "A ram at the fence". That allowlist belongs to the user (Q-zodiac-idioms).

### 5.6 Kill and resume (`KillTests`, Swift only)

`everyPromptOfEveryWalk` works through each walk and each k:

1. It runs the walk to prompt k, then kills it.
2. It relaunches with the same phone store, outbox store, server state (`FakeServer`, or the tape's position) and day.
3. It continues with the remaining answers, or with the resume policy for that phone state (design-script 3.8 table).

It asserts:
- no crash, and no dangling prompt;
- the relaunch starts where the 3.8 table says;
- `PhoneState` never holds a sentinel;
- after the outbox flushes, phone and server agree on the lamp id, night and status;
- a lamp is never charged twice;
- a purchase is never lost: either the server counted it, or it remains unfinished.

### 5.7 The scenario catalogue (every walk must exist and pass)

Web golden unless marked **ios**.

| Id | Covers |
|---|---|
| F01 | First run, AI off, the guessed door. Plus F01a–p, 16 short walks (4 doors × 4 shadows) ending at `tell` |
| F02 | AI on, notice agreed, the model's line accepted first time |
| F03 | Notice "Keep" (AI off): local path, zero restate or reading requests |
| F04 | Probe (`needMore`) → option → line → yes; and "None of these" |
| F05 | Two rejections → say it your way |
| F06 | A template line rejected once → say it your way |
| F07 | Crisis caught on the phone → help → "I'm safe" → the main screen; `crisis where=phone` sent once |
| F08 | Crisis from `restate`, and from `reading` (the server counted it; the phone sends nothing) |
| F09 | Each local `DeclineKind` (6); declined by the server |
| F10 | Route `when`, one walk per `Act` (5) |
| F11 | Route `between`: their birthday given; "I don't" → knot |
| F12 | Occasion at 0, 1, 2, 6, 7 and 30 days |
| F13 | F13a: the reading answers after 17 s, which is still inside the 16 s wait (it starts once the sky has turned), so the model's reading is used; the late path itself is ClockTests' reading race. F13b: reading 500 → the phone's own reading |
| F14 | Balance 0: the doors say a new matter needs a lamp of its own, and she is heard as ever. The web golden stops at "Is this it?": the paywall after it is the app's own (its preview gift button and notes are not in the app, `storekit-shop`), so the packs, "Not now" and buying are P01–P07 (R4). Today's web keeps the lamp on the phone after a 402; the **ios** variant F14b covers `paywall-402`: "Not now" → the main screen → bring something → the doors |
| F15 | The gate under the invite policy: wrong code, 429, right code |
| F16 **ios** | Under 18 by days (`age-day`), including a 29 February birth |
| F17 | Each remedy act (6) |
| F18 | The mark traced, kept or not; "Light the lamp" or "Back to the lamp" |
| F19 | The corner sheet mid-flow: stop the AI, read the notice, help lines, Erase everything → a fresh start |
| F20 **ios** | The server's notice version is newer than the bundle's → AI counts as off, no restate (`notice-version`) |
| F21 **ios** | Offline at first launch: the opening runs; the bootstrap retries; the first lamp may start offline (`offline-gate`, D5 b) |
| F22 **ios** | A second matter while offline → the offline gate, retry |
| F23 **ios** | F02 at `Pace.reduced` (`fades-paced`, `deadline-unscaled`) |
| N01 | Same-night relaunch → resting |
| N02 | Night 2: worse → clear again → give to the lamp → tend → rest |
| N03 | Earlier and later openers; better and same; "Not tonight" |
| N04 | Missed nights |
| N05 | Crisis words given to the lamp: help, nothing sent |
| N06 | Night 7 is the night to act (route `when`) → the question waits for the night after |
| N07 | Vow "yes" → return the vow → the shop's packs → `VOW.later` → the main screen → bring something → doors. Buying in the shop is P05 (R4) |
| N08 | Vow "no" → let go |
| N09 | "Not yet" → tied |
| N10 | Eighth day, vow undecided |
| N11 | A still lot |
| N12 | DST between two nights (New York); opening at 03:30 still counts as the night before |
| N12b **ios** | The app left open across 04:00 while resting → re-routed to the next night (`resume-active`), driven by `{"tick": "04:01"}`; and the same through `{"phase": "background"}`, the clock past 04:00, `{"phase": "active"}`. Mid-telling, a background/active pair changes nothing (R5) |
| N13 | The lamp lapsed on the server |
| N14 **ios** | `lightLamp` fails → `id` nil → outbox → retry → adopt on 409 (`pending-lamp`, `outbox`) |
| N-golden | The golden matter of map-flow-back §8: birth 1994-03-02 → natal 15, amitabha; sealed 2026-12-10; love/left; lot 34; untie; seven nights. Its nights table must equal §8.2 |
| F07b **ios** | No country at all (no storefront, zone `UTC`, no languages): the help lines E16 asks for (Q45), and the crisis page offline (R15) |
| F19b | Erase everything fails (the server answers 503): the `forgetFailed` status line, both buttons back, nothing wiped; then it succeeds → `relaunch` → arrival (R6) |
| F24 | A boot error (the second `/api/me` after the gate fails) → the error screen, "Something went quiet. Come back in a moment." (web golden) (R5) |
| F24b **ios** | The same, then a tap restarts; and again, `{"phase": "background"}` + `{"phase": "active"}` restarts (`err-retry`) (R5) |
| F24c | No server for a moment is not no account (`accountOrNone`): two `/api/me` calls lost on the way, asked again after 1 s and 2 s; the third answers 401, and only then the invitation |
| F24d | The server out of reach at launch (`accountOrNone`): `/api/me` lost five times, asked again after 1, 2, 4 and 8 s → the error screen, never the invitation |
| F25 | "Not tonight" at every step before her words (`notNow`): back from the doors, the shadows and the telling, each time to the main screen; `notnow` says where |
| F26 | The phone forgets her, the server does not: a week on, the phone keeps only its session (`cleared`); `/api/me` gives back her guardian and star, never the birth date, and she comes back to the main screen instead of the arrival |
| N15 | Sealed on 2027-02-06, the 2027 new year, where Node's and Apple's lunar calendars disagree: the golden must hold Apple's lot (the oracle's lunar shim, R14) |
| N16 | The mark again from the lamp at rest: the `MARK.again(label)` button → the sheet (`showMark`) → keep it (share sheet answered kept) → close; once more after a relaunch the same night (R11) |
| P06 **ios** (C) | The App Store can't be reached: the paywall's packs show without a price, buying is off, "Not now" works; on the next try the offers load (R4) |
| P07 **ios** (C) | `canMakePayments` is false: the packs and a note, no buy; "Not now" works (R4) |
| R06 **ios** (C) | While parked, the server closes the lamp (lapsed); `{"phase": "background"}`, `{"phase": "active"}` → reconcile closes it on the phone and the next launch is not `nightly` (R5) |
| N17 **ios** | `stage.disclosureAt` is raised on the first screen of nights 1 and 2, and again after three hours in one sitting (`tick` across the three hours while parked); never in the transcript (R19) |
| P01 **ios** (C) | Paywall → buy one → verify 200 → lamp |
| P02 **ios** (C) | Ask to Buy pending → quiet note → back; `updates()` delivers later → balance |
| P03 **ios** (C) | Purchase cancelled |
| P04 **ios** (C) | Unfinished transactions at launch, one per finish-table row: 200 added, 200 again, 400 `bundle`, 400 `signature` (kept), 403 `account` (kept), 409 `owned`, 401, 503 |
| P05 **ios** (C) | The shop after a returned vow: buy three |
| R01 **ios** (C) | The server shows a lit lamp the phone lacks (reinstall) → adopt without her words |
| R02 **ios** (C) | The phone's lamp is lapsed, tied or returned on the server → closed on the phone |
| R03 **ios** (C) | `user.mansion` is null on the server → profile sent again |
| R04 **ios** (C) | `lightLamp`'s 201 is lost, the resend is 409 `lit` → adopt the lamp with matching sealed day, door, shadow and lot |
| R05 **ios** (C) | 401 mid-flow → rejoin (gate under the invite policy) |

### 5.8 Live walks and the conformance suite (C; G2, G12)

- **`ConformanceTests`:** one suite of API behaviours, parameterised over implementations: `FakeServer` always, and `HTTPStillburnAPI` against `serve-local.mjs` when `STILLBURN_LIVE=<info.json>`. It covers:
  - wallet arithmetic;
  - one lit lamp;
  - tend and close windows;
  - limits;
  - the error mapping;
  - finish answers.
- **`swift run StillburnWalk <id> --live <info.json | dir>`** (with a dir, each walk takes the info file of the server its `server` config asks for; `--all-live --live <dir>` runs the set, `--live-servers <file> [ids...]` lists the servers, and `STILLBURN_LIVE_WALKS="<ids>"` tries other walks live through test.sh): runs a web walk with the real HTTP client. The transcript is compared with the golden, leaving out `api` bodies that the model changes. The ones that run live: F02, F07, F14 (with a minted transaction), N02 (within the ±2-day windows of its start, the server's clock starting there: 8.4 `--at`) and P01. Nights beyond ±2 days need server change S13. A walk of the set runs live once it writes its golden offline in its `WalkWorld`; until then it is skipped and said (2026-12-10: B's oracle merged ahead of B's scripts). The app is launched with the live server's invitation.

---

## 6. The snapshot harness (D; `Sources/StillburnSnapshots`)

```
swift run StillburnSnapshots [--walks all|<ids>] [--catalog] [--specimens] [--sizes pro,se,max] [--scale 2|3]
                             [--variants base,reduce,contrast,bold] [--out <dir>] [--pairs <ref dir>] [--ocr] [--icon]
```

**States.** Each walk runs with `WalkRunner`, and the runner's `checkpoint` renders:

- every prompt, at its arm time + 400 ms, when the screen has settled;
- the moment of answering;
- the named checkpoints in the walk file: mid-burn .5, mid-spin, the mark half traced, the haze at .3, one eye open;
- `--catalog`: the 68 web reference views of map-look Appendix A, by name (`02-arrival` … `52-seals`, `se-*`). `Catalog.swift` maps each name to (walk, prompt index or checkpoint, stage-time offset);
- `--specimens`: type, controls, lights and seals sheets matching refs 49–52.

**Rendering.**

- `StageView(stage:)` runs under `ImageRenderer` with `.environment(\.stageTime, .fixed(t))`, `.environment(\.metrics, size)` and `.environment(\.renderMode, .snapshot)`. There is no `TimelineView` in this mode: under `ImageRenderer` it draws one frame at the wall-clock date, not at stage time.
- Particles are seeded, and fonts are registered from the bundle.
- The safe areas are drawn from `Metrics.top` and `Metrics.bottom`, because `ImageRenderer` has no safe area.

**What `ImageRenderer` can draw** (checked by the critic on this Mac, `probe-render/`, macOS SDK 26.5, Swift 5 mode):

| Draws as on screen | Does not |
|---|---|
| `Text` in the bundled faces after `CTFontManagerRegisterFontsForURL(.process)` (the Devanagari 600 instance resolves as `NotoSerifDevanagari-Regular_SemiBold`); `Canvas` with gradients, `drawLayer`, blur and shadow filters, `.plusLighter`, resolved symbols; `.blur`, `.mask`, `.drawingGroup`; `Image` from a decoded plate with filters; `GeometryReader`; a `.plain` `Button` with a custom label | `TextField`, `TextEditor`, `Picker` (menu), `ShareLink` and `Toggle` render as the yellow "unsupported view" placeholder; a `ScrollView` renders **nothing** |

So (R9), under `\.renderMode == .snapshot`:
- `Fields` draws its snapshot face: the value (or the placeholder in pearl-faint) and the underline, laid
  out exactly as the live field. The live `TextField`/`TextEditor` is used only in `.live`.
- Scroll containers (the reading, the sheets, the crisis page, the notice) lay out as a plain `VStack` clipped to the
  viewport at the scroll offset the stage records (top by default), so `overflow.json` and `layout.json` see them.
- Ticks, date selects, packs and the share button are drawn with shapes and `Text`, in both modes (the web draws its
  own too). No `Toggle`, `Picker` or `ShareLink` appears in a view that a snapshot covers.
- A placeholder-yellow pixel count above zero in any frame fails `--snapshots` (`Checks.swift`).

**Sizes.**

| Name | Size and insets |
|---|---|
| `pro` | 402×874, T62 B34 |
| `se` | 375×667, T20 B0 |
| `max` | 440×956, T62 B34; the App Store check, at scale 3 |

The default scale is 2, to pair with the web refs, which are rendered at 2x.

**Variants.**

| Variant | Meaning |
|---|---|
| `reduce` | Reduce Motion: fades and waits halved, effects as their reduced versions. Set through `\.access.reduceMotion` and `Pace.reduced`; SwiftUI's `accessibilityReduceMotion` is read-only (R8) |
| `contrast` | Increase Contrast: faint text drawn dim, no breathing hint. Set through `\.access.increaseContrast`; `colorSchemeContrast` is read-only (R8) |
| `bold` | Bold Text: `\.access.boldText` and `\.legibilityWeight = .bold` (settable) |
| `xl` | `\.dynamicTypeSize = .accessibility1` (settable), only once Q30 says the type scales; until then not run (R8) |

**Output.** The default `<out>` is `ios/.snapshots/latest`, which is gitignored. A full run writes about 37 GB, so `test.sh --snapshots` deletes the folder once every check passes; a failed run, `test.sh --keep-snapshots` and a run by hand leave it (2026-12-20).

```
<out>/<size>/<walk>/<nn>-<ask>[-<variant>].png      frames
<out>/<size>/<walk>/sheet.png                       contact sheet: 6 columns, caption "nn ask t=<ms>" under each frame
<out>/<size>/<walk>/texts.json                      every visible string per frame (copy review, string checks)
<out>/<size>/catalog/<ref>.png                      the catalogue views under the web refs' names
<out>/pairs/<ref>.png                               web ref | native, side by side, with an optional 8 pt grid
<out>/layout.json, layout-diff.json                 frames of key elements vs the boxes in ref/<ref>.json
<out>/overflow.json                                 text wider than its column, regions off screen (must be empty)
<out>/ocr.json                                      with --ocr: any Han glyph Vision finds (en-US + zh-Hans); must be empty
<out>/index.html                                    a local gallery of the sheets and pairs (no server)
```

**Checks** (`ios/test.sh --snapshots` fails on any):

- `overflow.json` is not empty;
- `layout-diff.json` has a key element more than 2 pt from map-look's measured position (D's acceptance list of elements);
- `ocr.json` is not empty, when OCR runs (Vision `VNRecognizeTextRequest`, accurate, `["zh-Hans", "en-US"]`, revision 3: on this Mac it read the Han glyph in a test render and none in an English one, `probe-render/`);
- a `texts.json` string fails `StringChecks`;
- any frame holds the placeholder yellow of an unsupported view (R9).

There is no pixel diff against the web: fonts render differently between Chrome and Core Text.

**`--icon`** renders the new app icon view to `<out>/app-icon.png` for `make-icon.sh` (after the icon decision).

---

## 7. Native deviations (the register; `Walks/DEVIATIONS.json`, lead-owned)

Each deviation has:

- an id;
- a reason;
- a function marked `// native: <id>`;
- reviewed `.ios.txt` goldens wherever it reaches a transcript.

View-only deviations never reach a transcript.

| Id | What differs from the web | Why | Where |
|---|---|---|---|
| `age-day` | 18+ checked to the day (the web checks the year) | Hard rule | `Rules.isAdult` (A), opening (B) |
| `no-invite` | A silent account under `.open` once S2 and S3 exist | 14a: no sign-in | `SessionBootstrap` (C) |
| `paywall-402` | `lightLamp` 402 → paywall, then retry (the web keeps the lamp on the phone). A 402 on `/api/reading` stays as the web: the phone's own reading, then the lamp's 402 | The ledger is the server's | lamp (B) |
| `storekit-shop` | The paywall and the shop sell the two packs with StoreKit: `displayPrice`, a buy per pack, the pending, cancelled, can't-pay and no-offers states (copy `COPY-PENDING`, Q44). The web's preview gift button (`api.gift`) and its notes (`VOW.preview`, `PAYWALL.previewOff`) never appear | paywall.js: "In the app, the two packs are bought here with StoreKit" | paywall, lamp shop (B); `PurchaseCoordinator` (C); walks P01–P07 (R4) |
| `erase-wipe` | Erase everything also clears the outbox and the session token; the restart goes through `FlowHost` (the web reloads the page) | A queued call or a stale token must never reach the next account | keeping (B), `Outbox.clear` (C) (R6) |
| `no-country` | With no country at all, the help lines E16 asks for (pending Q45); the web shows the directory | E16 | `Where` (A), help (B) (R15) |
| `lunar-oracle` (tooling) | The oracle's `Intl` answers the Chinese calendar from the app's table, so goldens hold Apple's lunar dates | Node's ICU differs on 447 days | `walk/lunar-shim.mjs` (B) (R14) |
| `timeout-20` (no transcript) | Restate and reading time out after 20 s, not the contract's 30 s (§0.4) | Lead decision: the server's model gives up at 15 s | `HTTPStillburnAPI` (C) |
| `offline-gate` | The first lamp may start offline; later lamps need the server (D5 b) | D5 default | paywall (B) |
| `pending-lamp` | The lamp is saved with `local` before `lightLamp`, and `id` is filled in after | Kill safety | lamp (B), outbox (C) |
| `outbox` | `tend`, `close`, `lightLamp` and `profile` are retried | Kill and offline safety | C |
| `reconcile` | `/api/me` is reconciled at launch and on foreground (contract A.3) | Reinstall, lost answers | C, main (B) |
| `resume-active` | On foreground, or at 04:00 while parked, a new civil night re-routes | map-flow-back 7.5 #1 | `FlowHost` (C) (R5) |
| `fades-paced` | Reduce Motion halves fades too (the web halves only waits) | map-look 7.4 | Stage (S0) |
| `deadline-unscaled` | The 16 s reading deadline is real time | Maps 5.1 #1 | reading (B) through `Deadline` |
| `notice-version` | AI off when the bundled notice version is not the server's | Contract S1 | `Flow.aiAllowed` (S0, B) |
| `help-storefront` | Help country from the storefront first | where.js comment; back 7.5 #10 | `Where` (A) |
| `err-retry` | The error screen restarts on a tap or on foreground | Native | main (B) for the tap, `FlowHost` (C) for the foreground (R5) |
| `menu-everywhere` (view) | The menu entry in the chrome on every screen after the first run (E12) | Review 4.3 / 5.1.1 | Chrome (D) |
| `hold-a11y` (view) | Every hold and gesture has an accessibility action | Accessibility | E; the mapping is `A11yReplies`, unit-tested (R10) |
| `privacy-cover` (view) | The ground covers the stage while the app is not active; her words carry `.privacySensitive()` | E3 | `FlowHost.covered` (C), `PrivacyCover`, fields (D) |
| `disclosure` (view) | A line saying no person is on the other side, on the first screen of each night, and again after three hours in one sitting; wording `COPY-PENDING` (Q13, D8). Drawn by the chrome from `stage.disclosureAt` until `stage.disclosureEnd` (her first answer to a prompt opened after the raise), so goldens stay the web's | map-requirements 2.3 (state laws on companion chatbots; doc 14 §6.3 #2; doc 12 §9) | `Native.swift` raises it on the first screen of every launch (B, `Boot.swift`), the three-hour timer (C, `FlowHost`), the line (D, Chrome); walk N17 (R19) |
| web-first items | About (D4, Q5), Report (D9, Q14, S10), the Lamps page and "Set this lamp down" (D4, Q5, S9), changing the birth date (D27, Q39), the account code (D28, Q40), Apple's refund link (E15) are not in the web. Each comes from `copy.js` and keeping.js once the user adds it there, and is ported like any script; only if one must be native-only does it become a `Native.swift` function on `SheetStage` with an `.ios` golden. `LinkTarget.refund` already exists | Product decisions pending | B, D (R19) |
| `keyboard-lift` (view) | The lamp room and the telling screen keep their buttons above the keyboard | map-look 7.5 | D |
| `oracle-gap` | A walk whose gesture the shim cannot drive (listed per walk) | Tooling | B |

---

## 8. Build and test on this Mac (no Xcode needed)

### 8.1 Environment

```sh
export DEVELOPER_DIR=/Library/Developer/CommandLineTools                    # Xcode's licence is not accepted
export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk       # the 27.2 SDK breaks the @State macro
CLT=/Library/Developer/CommandLineTools
```

Facts checked on this Mac on 2026-12-10:

| Tool | State |
|---|---|
| `xcode-select -p` | `/Applications/Xcode.app/Contents/Developer`. Without `DEVELOPER_DIR`, `swift --version` exits 69 (licence not accepted) |
| Swift | 6.4.2 (CLT) |
| macOS SDKs in the CLT | 26.5, 26, 27.2, 27 |
| Node | 22.23.4 |
| `/bin/sh` | bash 3.2 |
| iPhoneOS SDK | inside Xcode only, and not used (§10) |

The scratch package `_verify62/` built and tested with the exact commands below.

Things that do not work under the CLT: `#Preview`, `@Previewable`, `@Entry` (no SwiftUIMacros plugin) and XCTest. Use hand-written `EnvironmentKey`s and swift-testing.

### 8.2 Commands

```sh
cd ios/StillburnKit
swift build
swift test -Xswiftc -F -Xswiftc $CLT/Library/Developer/Frameworks -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing -Xlinker -F -Xlinker $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib
#   one suite: append  --filter StillburnRulesTests
swift run StillburnWalk F02 [--diff] [--structure]          # the Swift transcript, or its diff with the golden
swift run StillburnSnapshots --walks F02 --sizes pro,se --out ../.snapshots/latest
swift run StillburnParity --cases 100000
swift run StillburnDesk                                      # DEBUG window, best effort
swift build -c release --product StillburnDesk               # the Release check (G6)
node ../tools/sync.mjs --check
node ../tools/walk/run.mjs --all                             # regenerate goldens and tapes from the web
node ../tools/fixtures/make-fixtures.mjs --check
node ../tools/make-words.mjs --check
node ../tools/lint/index.mjs .. [--release]
node ../tools/serve-local.mjs --repo ../.. --info ../.live/info.json --model fake
```

If the SDK or toolchain changed, run `swift package clean` first. The linker warning "search path '…/Developer/Library/Frameworks' not found" is harmless.

### 8.3 `ios/test.sh` (replaces the old one; S0)

2026-12-10: the lead added `--ios-build` (the app library compiled for iOS with Xcode's toolchain; §10 status). The script in the repository is the authority. 2026-12-20: `--snapshots` deletes `ios/.snapshots/latest` when it passes, and `--keep-snapshots` keeps it.

```sh
#!/bin/sh
# Stillburn iOS checks on a Mac with only the Command Line Tools (no Xcode licence needed).
#   ios/test.sh [--walks] [--snapshots] [--live] [--release-check] [--ios-typecheck] [--] [swift test args]
# POSIX sh on purpose: TESTFLAGS must word-split, which zsh would not do.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/.." && pwd)
CLT=/Library/Developer/CommandLineTools
export DEVELOPER_DIR="$CLT"
export SDKROOT="$CLT/SDKs/MacOSX26.5.sdk"
F="$CLT/Library/Developer/Frameworks"
TESTFLAGS="-Xswiftc -F -Xswiftc $F -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib"

walks=0 snaps=0 live=0 release=0 ios=0
while [ $# -gt 0 ]; do
  case "$1" in
    --walks) walks=1 ;;
    --snapshots) snaps=1 ;;
    --live) live=1 ;;
    --release-check) release=1 ;;
    --ios-typecheck) ios=1 ;;
    --) shift; break ;;
    *) break ;;
  esac
  shift
done

if [ "$walks" = 1 ]; then node "$here/tools/sync.mjs" --check --walks; else node "$here/tools/sync.mjs" --check; fi
node "$here/tools/lint/index.mjs" "$here"

cd "$here/StillburnKit"
swift build
# shellcheck disable=SC2086
swift test $TESTFLAGS "$@"

if [ "$release" = 1 ]; then
  swift build -c release --product StillburnDesk
  bin=$(swift build -c release --show-bin-path)
  if nm "$bin/StillburnDesk" | grep -q TimeTravel; then
    echo "test.sh: DEBUG-only TimeTravel code is in the Release build" >&2; exit 1
  fi
  node "$here/tools/lint/index.mjs" "$here" --release
fi

if [ "$ios" = 1 ]; then
  # iOS-only adapters (Sources/StillburnKit/Platform/iOS), type-checked for Mac Catalyst, the iOS 17 API surface,
  # with the CLT macOS SDK (R16). A whole-package Catalyst build does not work here: SwiftUI's macros plugin ships
  # only inside Xcode. Each file there imports Apple frameworks only.
  swiftc -typecheck -swift-version 5 -sdk "$SDKROOT" -target arm64-apple-ios17.0-macabi \
    -Fsystem "$SDKROOT/System/iOSSupport/System/Library/Frameworks" -I "$SDKROOT/System/iOSSupport/usr/lib/swift" \
    Sources/StillburnKit/Platform/iOS/*.swift
fi

if [ "$snaps" = 1 ]; then
  swift run StillburnSnapshots --walks all --catalog --sizes pro,se --out "$here/.snapshots/latest" --pairs "$here/.snapshots/ref"
fi

if [ "$live" = 1 ]; then
  # One serve-local per server configuration the live walks ask for, each on its own port with its info file in .live
  # (StillburnWalk --live-servers writes them a line each, its name and its arguments; the standard one comes first, and
  # the Live tests run on it). Every server is stopped on the way out, whichever step fails, and on an interrupt.
  dir="$here/.live"
  mkdir -p "$dir"
  servers=""
  stop_servers() { for p in $servers; do kill "$p" 2>/dev/null || true; done; }
  trap stop_servers EXIT
  trap 'stop_servers; exit 130' INT
  trap 'stop_servers; exit 143' TERM
  swift run StillburnWalk --live-servers "$dir/servers.txt"
  while read -r name args; do
    # shellcheck disable=SC2086
    node "$here/tools/serve-local.mjs" --repo "$repo" --info "$dir/$name.json" $args </dev/null &
    servers="$servers $!"
  done <"$dir/servers.txt"
  while read -r name args; do
    node "$here/tools/serve-local.mjs" --wait "$dir/$name.json" </dev/null
  done <"$dir/servers.txt"
  standard=$(sed -n '1s/ .*//p' "$dir/servers.txt")
  # shellcheck disable=SC2086
  STILLBURN_LIVE="$dir/$standard.json" swift test $TESTFLAGS --filter Live
  swift run StillburnWalk --all-live --live "$dir"
fi
```

`ios/.snapshots/ref/` holds the 68 web reference renders, copied by the lead from this folder's `ref/`. The lead regenerates them with `ref-src/` after web look changes. They are inputs for the eye, not gates.

### 8.4 `ios/tools/serve-local.mjs` (C; graft G2)

```
node ios/tools/serve-local.mjs --repo <repo> --info <file> [--model fake|off] [--free-lamps <n>] [--port 0] [--at <instant>] [--gift] [--wait <file>]
```

- It imports `createApp` and `openStore` from `server/src`, `fakeLlm` from `server/test/helpers/server.js`, and the stand-in App Store (`testStore`) from `server/test/helpers/apple.js`. Configuration is given in-process; `server/` is never edited.
- It binds to 127.0.0.1 only, on a free port.
- It uses a temporary `DB_PATH`, removed on exit.
- Limits are raised, and there is one invite with 10,000 seats.
- The test bundle id is `app.test.stillburn`.
- `--gift` turns on the preview gift.
- `--model off` serves no model (the prewritten lines); `--free-lamps <n>` is what every account starts with, as a walk's `server.freeLamps` says (FakeServer counts it the same way).
- `--at <instant>` (UTC, `2026-12-11T02:30:00Z`) starts the server's clock at a walk's start; it runs on in real time from there, and timers are untouched. The phone keeps the walk's time, and `POST /api/lamp` takes a `sealedDay` only within two days of the server's day, so on the real clock F02 and N02 failed once today was three days past their start (2026-12-13). The stand-in App Store keeps the same time, so its certificates and signed dates agree with the server.
- It writes `info.json`: `{ base: "<LOCAL_URL>", invite, mint: "<LOCAL_URL>/mint", model, freeLamps, at }`. These are local values only, never committed.
- test.sh starts one per server configuration the live walks ask for (`StillburnWalk --live-servers <file> [ids...]` writes them, a line each: a name and its arguments; the standard one first, on the real clock, which the Live tests use; each walk's carries its start as `--at`), each with its own info file in `ios/.live/`.
- It runs a mint port: `POST /mint {productId, appAccountToken}` returns a signed transaction from the stand-in CA, for live purchase tests.
- `--wait` polls `info.json` and `/api/health` until the server is up, for at most 20 s.

---

## 9. The work split

S0 is the small skeleton. A to E then run in parallel, one sub-session each, in their own worktrees.

| Stream | Owns (globs) | Depends on | Size (rough) |
|---|---|---|---|
| **S0 Skeleton** (lead) | `Package.swift`; `Keys/Keys.swift`; `Contract.swift`, `StillburnAPI.swift`; `StillburnFlow/Stage/**`, `Flow.swift`, `Services.swift`, `Store/PhoneState.swift`, `Store/PhoneStore.swift`; `Kit/Primitives/StageView.swift` (StageView and ItemView only), `StageTime.swift`; `TestSupport/{WalkRunner,Walk,WalkPolicy,WalkDayClock,MemoryStores,Nulls}.swift`; `ios/test.sh`, `ios/README.md`, `ios/tools/{README.md,sync.mjs,lint/index.mjs,lint/rules-core.mjs}`; the old-file deletions | — | about 1 day; mostly the prototype, moved and grown |
| **A Rules & Words** | `StillburnRules/**` (except Keys), `StillburnParity/**`, `Tests/StillburnRulesTests/**`, `ios/tools/{make-words.mjs,fixtures/**,parity/**,lint/rules-words.mjs}` | S0 | 3–4 days |
| **B Flow & web oracle** | `StillburnFlow/Scripts/**`, `TestSupport/{WalkPolicy+Gestures,TapeAPI,Tape,StringChecks,Invariants}.swift`, `StillburnWalk/main.swift`, `Tests/StillburnFlowTests/**` (except `{PlatformWalkTests,PhoneStateDecodeTests,HostTests}.swift`, `Walks/walks/{P,R}*.json`, `Walks/ios/{P,R}*`), `ios/tools/{walk/**,script-map.mjs}` | S0; A for full text; C's `FakeServer` for ios walks | 6–8 days (the critical path) |
| **C Platform, server & store** | `StillburnWire/{HTTPStillburnAPI,Tokens,RequestLog}.swift`, `StillburnFlow/Store/{FilePhoneStore,Outbox,Reconcile,SessionBootstrap,PurchaseCoordinator}.swift`, `StillburnFlow/Host/FlowHost.swift` (after S0), `Kit/Platform/{StoreKitPurchases,KeychainTokenStore,SystemLinks,SystemStorefront}.swift`, `Kit/Platform/iOS/OpenURL.swift`, `TestSupport/{FakeServer,FakePurchases}.swift`, `StillburnWalk/Live.swift`, `Tests/StillburnWireTests/**`, `Tests/StillburnFlowTests/{PlatformWalkTests,PhoneStateDecodeTests,HostTests}.swift`, `Walks/walks/{P,R}*.json`, `Walks/ios/{P,R}*`, `ios/tools/serve-local.mjs`, `ios/Stillburn/Stillburn.storekit` | S0 | 3–4 days |
| **D Look & shell** | `Kit/{App,Theme}/**`, `Kit/Primitives/**` (except `StageView.swift` and `StageTime.swift`; `StageBody.swift` is D's), `Kit/Platform/{Haptics,ShareSheet}+System.swift`, `Kit/Platform/iOS/{Haptics,ShareController,FieldTraits}.swift`, `Kit/Platform/FieldTraits+System.swift`, `StillburnSnapshots/**`, `StillburnDesk/**`, `Tests/StillburnKitTests/{Layout,Theme,PaceView}Tests.swift`, `ios/Stillburn/**` (except the `.storekit`), `ios/Stillburn.xcodeproj/**`, `ios/make-icon.sh`, `ios/tools/lint/rules-look.mjs` | S0 | 4–6 days |
| **E Scenes, effects & gestures** | `Kit/{Scenes,FX,Models}/**`, `Kit/Resources/Art/**`, `Tests/StillburnKitTests/{RingDrag,HazeGrid,Trace,Hold,Eyes,MarkImage,Particles,A11y}Tests.swift`, `ios/tools/vectors/**` | S0 (its Palette values and Faces fallbacks are enough to start); A for `MarkImage` (`Rules.mansionName`, `Compose.markOf`) | 4–6 days |

If B lags, it can be split at the file boundary without moving any other ownership:

- B-front: `Boot`, `Opening`, `Asking`, `Consent`, `Paywall`, `Help`, plus the oracle core;
- B-back: `Reading`, `Clearing`, `Mark`, `Lamp`, `Keeping`, plus `policy/back.mjs`.

### 9.1 S0: Skeleton (lead, about one day, small)

- **Inputs:**
  - `proto-script/swift`: `Stage`, `Clock`, `ScriptedRun`, `Asking`, `StageView`;
  - `swift/StillburnAPIContract.swift`;
  - this document's §2, §3 and §8.
- **Outputs:**
  - every declaration of §3, with the prototype's bodies for the Stage and clocks, and `fatalError("<stream>")` stubs elsewhere;
  - one placeholder file per target;
  - the old files deleted per §2.4;
  - `test.sh`;
  - `sync.mjs` with a check registry;
  - `lint/index.mjs` and `rules-core.mjs`, covering: Han in any Swift or generated file; the concurrency bans in `Scripts/`; IP literals other than 127.0.0.1; URLs other than placeholders, Apple's and `tel:`; key-shaped strings; `COPY-PENDING` under `--release`; and (R12) `UserDefaults`, `@AppStorage` and `@SceneStorage` anywhere (E3); `print(`, `NSLog`, `os_log` and `Logger(` outside `#if DEBUG` blocks (E4); the type names `Host`, `Progress` and `Storefront` declared anywhere (R2); a `#if os(iOS)` block outside `Kit/Platform/` (R16: iOS-only code is in `Platform/iOS/`, the cross-platform switches beside it in `Platform/`);
  - `.gitignore` entries;
  - `README.md`.
- **Acceptance:**
  - `ios/test.sh` is green on this Mac;
  - `swift build -c release --product StillburnDesk` builds;
  - the prototype's doors → shadows script, moved to `Scripts/Asking.swift` with its hand golden, passes in `WalkTests` and in `KillTests`.
- **Tests:** `StageTests` (say timings, the screen cross-fade, tap arming, hold, `vanish`) and `ClockTests` (virtual determinism, `Deadline`, pause).

### 9.2 A: Rules & Words

- **Inputs:**
  - `web/js/{rules,copy,safety,bounds,where,glyphs}.js`, `asking.js markFor`, `reading.js compose`, `mark.js markOf`, `data/guardians.json` (bija and IAST only), `server/test/*.test.js` corpora and `server/eval/cases/*.jsonl`;
  - map-logic-words;
  - `tools-proposal/`, `fixtures-preview/`, `jsc-probe/`.
- **Outputs:**
  - the generators;
  - the fixtures;
  - the facades of §3.2–3.5;
  - `NativeWords.swift`, with every entry `COPY-PENDING` until the user approves;
  - `StillburnParity`.
- **Acceptance:**
  - every §4.2 fixture test is green with 0 misses (calendar 73,414 days, safety 2,461, bounds 1,028, civil 5,767 over 11 zones, copy 1,007 + 3,817);
  - `tableMatchesFoundation` is green;
  - `make-words --check` and `make-fixtures --check` are stable, with two runs giving the same hashes;
  - `StillburnParity --cases 100000` finds 0 differences;
  - no `Any` in generated code;
  - `rules-words.mjs` is green.
- **Test obligations:** the §4.2 tests, `JSTests` (whitespace set, Final_Sigma, UTF-16 lengths, `toFixed`, `round`, `mod`) and `isAdult` cases (the day before, on and after the 18th birthday; 29 February).

### 9.3 B: Flow & web oracle

*Scope change, 2026-12-10:* the back scripts (Reading, Clearing, Mark, Lamp, Keeping), their oracle policies,
walks F10–F13, F17, F18, N01–N17 and N-golden, and `LampWordsTests` moved to C (`streams/c-back-scripts.md`).
B keeps the oracle core, the front scripts and their walks, and the harness.

- **Inputs:**
  - `web/js/*.js` (the flow modules);
  - map-flow-front, map-flow-back;
  - `proto-script/js` and `proto-script/swift`;
  - S0's Stage.
- **Outputs:**
  - every script in `Scripts/`, with `// js:` markers;
  - `Native.swift`;
  - the oracle;
  - walks F*, N* and N-golden, with goldens and tapes;
  - `StringChecks`, `Invariants`, `TapeAPI`;
  - the `StillburnWalk` CLI.
- **Order of work:**
  1. Day 1–2 gate: F02 across the network in the oracle (§5.3).
  2. Then the front scripts.
  3. Then the back scripts.
  4. Then the deviation functions with their `.ios` goldens.
- **Acceptance:**
  - every F and N walk and N-golden passes in full text mode once A has landed;
  - `script-map --check` is clean;
  - `KillTests` are green over all walks;
  - every invariant holds;
  - zero model calls without consent;
  - N-golden's nights table equals map-flow-back §8.2;
  - every `oracle-gap` is listed with a reason.
- **Test obligations:** `WalkTests` (parameterised over every walk), `KillTests`, `PrivacyTests`, `ScriptMapTests` (runs the script-map check through `Process` when Node is present, and skips otherwise).

### 9.4 C: Platform, server & store

- **Inputs:**
  - map-server-contract (all of it);
  - `contract-fixtures/`;
  - `swift/` (`decode_fixtures.swift`, `live_client.swift`);
  - `probe/serve.mjs` and `probe/fixtures.mjs`;
  - `server/test/helpers/*`;
  - map-requirements §1 and §2.6.
- **Outputs:**
  - the HTTP client, token stores, phone and outbox stores, `Reconcile`, `SessionBootstrap`, `PurchaseCoordinator`;
  - the StoreKit adapter;
  - `FakeServer`, `FakePurchases`;
  - `serve-local.mjs`;
  - the P and R walks;
  - the `.storekit` file.
- **Acceptance:**
  - all 54 contract fixtures decode;
  - every status maps to its `ServerError`;
  - headers are right: no Origin, Content-Type on every POST, the Bearer token;
  - the live suite is green: session → me → consent → profile → restate → reading → lamp → tend → early close (409 `not yet`) → verify with a minted transaction → delete → me (401);
  - each `FinishRule` row is unit-tested;
  - outbox ordering, backoff and drop rules are tested;
  - each `Reconcile` row of contract A.3 is tested;
  - `ConformanceTests` pass on `FakeServer`;
  - `HostTests` pass on the S0 placeholder boot, and `PhoneStateDecodeTests` pass on the seeds and web-shaped JSON.
- **Acceptance at the B merge (S0 review C1).** On S0 the flow runs only doors, shadows and park, so these wait for B's scripts and tapes. C writes them on a branch rebased on B:
  - P01–P07 and R01–R06 with their `.ios.txt` goldens;
  - the FlowHost behind F24b, N12b and N17;
  - `FakeServer` matches every tape;
  - every oracle `localStorage` dump decodes;
  - the live walks (`--all-live`: F02, F07, F14, N02, P01).
- **Test obligations:** the §2.2 `StillburnWireTests` files, and `PlatformWalkTests`.

### 9.5 D: Look & shell

- **Inputs:**
  - map-look (all of it), map-flow-front §4 (the screens table);
  - `ref/` and `ref-src/`;
  - the old `Theme.swift` and `StillburnSnapshots/main.swift` from git history;
  - map-requirements §2.6, §2.7 and §3.
- **Outputs:**
  - `AppModel` (the thin wrapper over `FlowHost`), root with the `\.access` bridge, chrome, privacy cover, debug panel;
  - theme and metrics;
  - every primitive view;
  - the snapshot harness of §6;
  - `StillburnDesk`;
  - the rewritten app-shell files;
  - `rules-look.mjs` (brand faces only; palette constants only; the pearl opacity ladder of map-look 1.1).
- **Acceptance:**
  - every `Content` case has a view: the dispatcher's switch is exhaustive, and no placeholder remains;
  - every screen family is within 2 pt of map-look's measured positions at pro and se (`layout-diff.json`);
  - contact sheets exist for every walk;
  - the Reduce Motion, Increase Contrast and Bold Text variants render;
  - `overflow.json` is empty;
  - the lint is green;
  - the Desk window plays F02 by mouse, or is reported as blocked, with the reason.
- **Test obligations:** `LayoutTests` (`BalancedText` widths, `Metrics.clamp`), `ThemeTests` (palette values against map-look 1.1), `PaceViewTests` (fades scale with the pace).

### 9.6 E: Scenes, effects & gestures

- **Inputs:**
  - map-look §3–§5 and Appendix C (paths, the knot);
  - map-flow-back §2, §3 and §6 (the acts, the mark, the effects);
  - `.work-flow-back/mark-edge.mjs` and mark.js giveMark (lines 216–262) for the trace vectors, generated into `ios/tools/vectors/`;
  - `ref/assets`;
  - the old `DustField.swift`, `WardScreen.swift`, `Ornaments.swift` and `GuardianPlate.swift` from git history.
- **Outputs:**
  - every scene and act view;
  - effects;
  - gesture models;
  - `MarkImage`;
  - art resources;
  - an accessibility action on every gesture.
- **Acceptance:**
  - the models pass their vectors:
    - ring speed → turns and duration;
    - haze coverage reaches .55 on the 24×32 grid;
    - trace vectors;
    - hold accumulate and reset;
    - eyes nearest within 64 pt;
  - each act has frames at 0, .5 and 1 in the snapshots;
  - `MarkImage` is 1080×1620 and matches the golden hash (birth 1994-03-02, sealed 2026-12-10);
  - particles are deterministic with a seed;
  - effects are capped at a 48 ms frame interval (about 21 fps);
  - Reduce Motion paths exist: the ring spins for 600 ms; dust and grain are static.
- **Test obligations:** the §2.2 `StillburnKitTests` files listed for E.

### 9.7 Integration order

1. **S0 merges into `ios-rebuild`.** Every stream branches from it.
2. **A, B, C, D and E start at once.**
   - B starts with the oracle gate, and compares in `--structure` mode until A lands.
   - E starts on S0's `Palette` values and `Faces` fallbacks; D refines them in its own files.
3. **A lands.** B turns on full text comparison. The lead regenerates words and goldens with `sync.mjs --update`.
4. **C lands `FakeServer` and the stores** (its first gate, §9.4). B's `ios` walks and the full `KillTests` go green. C's P/R walks, tape match and live walks follow on a branch rebased on B.
5. **D lands its primitives, then E its scenes.** The snapshots now cover every walk. The lead sends the user the contact sheets and pairs, and the user reviews the look by eye.
6. **The lead merges B last.** It touches the most behaviour, so it is merged when A, C, D and E are in. `ios/test.sh --walks --snapshots --release-check` must be green on the merge.
7. **When Xcode is usable:** work through §10.

### 9.8 Rules for parallel work

- The shared declaration files belong to S0, that is, the lead:
  - `Keys.swift`, `Contract.swift`, `StillburnAPI.swift`;
  - `Stage/*`, `Flow.swift`, `Services.swift`, `PhoneState.swift`, `PhoneStore.swift`;
  - `StageView.swift` (StageView and ItemView), `StageTime.swift`;
  - `WalkRunner`, `Walk`, `WalkPolicy`, `MemoryStores`, `Nulls`;
  - `DEVIATIONS.json`;
  - `Tests/StillburnFlowTests/SignatureTests.swift`, the signatures of the Content cases changed on the streams'
    requests (added with the first round of lead requests, 2026-12-10);
  - `Sources/StillburnTestSupport/WalkWorld.swift` and its tests (D's lead request 7, 2026-12-10): the API, App Store
    and invitation each walk runs with, for the CLI, the live walks and the Desk.

  The stub files S0 creates inside a stream's folders belong to that stream from the moment S0 merges.

  A stream asks for a change. The lead makes it in one commit, and everyone rebases.
- Goldens and tapes are regenerated by `run.mjs` only, never edited. Generated Swift is regenerated by its tool only.
- `.ios.txt` goldens and `DEVIATIONS.json` entries need the lead's review.
- No stream edits `web/`, `server/` or `docs/`. Requests go to the lead in writing.
- Every stream runs `ios/test.sh` before asking for a merge, and reports the result: passed, skipped or failed.
- Nothing is declared done from code reading alone: a walk, a snapshot or a test shows it.

### 9.9 Additions from the critic's review (each stream's acceptance grows by these)

- **S0:** the §3 changes of R2–R7, R10, R13 (`Chart` and the `Reading*` types in Rules, `StageProgress`,
  `StorefrontSource`, `SheetStage`, `Content.para`/`.status`, `ButtonSpec.left`/`.danger`, `Flow.requestRestart`,
  `FlowHost` skeleton, `Access`/`RenderMode` keys, `WalkAnswer`, `FakeServerConfig`, `WalkFault`); the lint rules of
  R12; Swift 5 mode (R1). Acceptance adds: `swift build` of the stubbed package is warning-free in the new names (no
  "ambiguous for type lookup").
- **A:** `Compose.markFor`/`markOf`/`markOfLamp`/`actNight` with the R3 signatures, checked against `readings.json`
  and new `marks.json` vectors (every `occasionInDays` 0–7 and 30, route `when` with and without a night, a plain
  knot → nil, a lamp missing its mark or lot → nil); `Where` for no country (R15, once Q45 is answered).
- **B:** walks F07b, F19b, F24, F24b, N12b, N15, N16, N17 and the F14/N07 splits (R4, R5, R19); the oracle's lunar shim and reload (R6, R14), reading
  `fixtures-preview/calendar.json` until A's fixture lands; `LampWordsTests` over map-flow-back 8.3 (the opener) and 8.5 (`wrap` at
  24 and 26) (R17); `civilOf` 8.4 is A's fixture; `PhoneState` seeds in walks are web-shaped JSON (R3).
- **C:** `FlowHost` (start, restart, scene, `dayTick`, the foreground flush/resend/reconcile, the 04:00 timer) with
  `HostTests`; walks R06, P06, P07 (and the FlowHost behind B's walk files F24b, N12b and N17); `PhoneStateDecodeTests`: every walk seed and every
  oracle `localStorage` dump decodes, a lamp without `local` gets one, `mark: null`, `mark.day: null`,
  `when.night: null`, `special` as a sentence, `between` as an object (R3); `Outbox.clear` and the erase wipe (R6);
  `Platform/iOS/OpenURL.swift` passes `--ios-typecheck` (R16).
- **D:** snapshot faces for every platform control and flat scroll containers, the placeholder-yellow check (R9);
  `\.access` bridge and variants (R8); `ShareSheet` (R11); `.privacySensitive()` on her words and `Text(verbatim:)`
  for staged copy (R12); `Platform/iOS/*` of D pass `--ios-typecheck` (R16); `StillburnDesk/main.swift` builds in
  Release with a non-DEBUG stub (`--release-check` builds that product).
- **E:** `A11yReplies` with `A11yTests`: every gesture `Ask` maps to the `Reply` the gesture would send, and every
  such view registers the action (R10); `MarkImage.png(_:)` takes the R3 `MarkGlyph`.

---

## 10. What waits for Xcode

It waits for the user's own actions: `sudo xcodebuild -license accept`, then an iOS simulator runtime downloaded in Xcode's settings. Agents never run either. Until then, nothing is compiled against the iPhoneOS SDK.

**Status, 2026-12-10.** The user accepted the licence. `ios/test.sh --ios-build` now compiles the app library (Rules, Wire, Flow, Kit) for iOS devices with Xcode's toolchain and the iPhoneOS SDK; the S0 skeleton passes it. `xcodebuild` still fails until the user runs `sudo xcodebuild -runFirstLaunch` (CoreSimulator is missing), and there is no simulator runtime yet. Streams keep the Command Line Tools for everything else, run `--ios-build` at milestones, and never run `xcodebuild`.

- **Builds:**
  - the app target (`ios/Stillburn.xcodeproj`);
  - code under `#if os(iOS)`: haptics, keyboard specifics, `UIApplication` details. Until then it is type-checked for
    Mac Catalyst on this Mac (`ios/test.sh --ios-typecheck`, R16), which proves the API names and iOS 17
    availability, but not iPhone-only behaviour;
  - the project's build settings (§2.4).
- **Simulator tests:**
  - `xcodebuild test` on a simulator;
  - the calendar suite on the device's own ICU (map-logic 5.3: a failure there means the OS calendar moved).
- **Feel:**
  - real gestures: hold timing, the ring's flick, haze wiping speed, the trace;
  - keyboard avoidance;
  - the share sheet and Save Image (Photos add permission);
  - 120 Hz animation and particle performance;
  - memory with the plates;
  - launch time.
- **Accessibility in place:**
  - VoiceOver order and actions;
  - Dynamic Type and Bold Text;
  - Increase Contrast;
  - Reduce Motion with the system switch.
- **StoreKit:**
  - the `.storekit` configuration;
  - sandbox purchases;
  - Ask to Buy;
  - refunds and revocations;
  - Transaction.updates across launches.
- **Shipping:**
  - the launch screen (`#0B0C0E`, empty);
  - the app icon pipeline (`make-icon.sh`);
  - portrait lock and the status bar;
  - privacy manifest validation;
  - the App Store Connect upload;
  - TestFlight.

Until then, `StillburnDesk`, the walks and the snapshot catalogue are the substitutes.

---

## 11. Risks

| Risk | Mitigation |
|---|---|
| The oracle cannot drive a gesture, or the network part of the shim fails | The day-1 gate on F02. `oracle-gap` walks keep the part before the gesture compared. Worst case, those walks are reviewed `.ios` goldens |
| Golden churn while the user edits the web | One command regenerates everything. Structure mode keeps B moving. A copy-only edit needs no Swift change |
| ICU lunar divergence (447 days) | The bundled table and `tableMatchesFoundation`. Whether the web reads the same table is Q2 |
| `ImageRenderer` differs from the device (blur, `plusLighter`, Canvas) | Fixed stage time and no `TimelineView` in snapshots. Anything that renders wrong headless goes on the §10 list; it is not faked |
| Native feel lost to a "web page" stage | View-level deviations outside transcripts. D and E own the feel. The user reviews the contact sheets |
| Concurrency friction, and mistakes that Swift 5 mode only warns about | MainActor default isolation in Flow and Kit, and nonisolated value types in Rules and Wire (verified in Swift 5 mode, `probe-contracts/`). The `Scripts/` bans, `nonisolated` conformers with locks (3.13), and warnings read at every merge |
| Platform controls and scroll views missing from snapshots | `ImageRenderer` draws placeholders for `TextField`, `TextEditor`, `Picker`, `Toggle`, `ShareLink`, and nothing for `ScrollView` (`probe-render/`). Snapshot faces under `\.renderMode` and a placeholder-yellow check (R9) |
| A type name shared with Foundation or StoreKit (`Host`, `Progress`, `Storefront`) | Renamed (R2); the lint bans the three names; `probe-names/scan.sh` checks any new public type name |
| The phone file written by the web (walk seeds) or by an older build fails to decode, and "an unreadable file reads as empty" loses her lamp | R3's optional fields and the lenient `local`; `PhoneStateDecodeTests` over every seed and oracle dump |
| iOS-only code first compiled in Xcode | Kept in `Kit/Platform/iOS/`, type-checked for Catalyst here (R16); the rest builds for macOS |
| Data leaks (words in logs, tapes, caches) | Ephemeral URLSession. Transcripts only in DEBUG and tests. Sentinel invariants over every tape. `print(` banned in Scripts and Wire. `OSLog` values private |
| Commands accidentally run without `DEVELOPER_DIR` | `test.sh` exports it, and every brief repeats it |

---

## Revisions by the critic (2026-12-10)

The critic checked this document for coverage (every step of map-flow-front and map-flow-back, every route of
map-server-contract, every export of map-logic-words, every visual element of map-look, every requirement of
map-requirements: owned by a stream and covered by a test, walk or snapshot), buildability (iOS 17 and macOS 14,
Swift 5 language mode, SDK 26.5, Command Line Tools only) and parallel safety (one owner per file; contracts complete
enough to compile alone). The fixes are made in place above, each marked with its R number; this section lists them.
Where this section and the body disagree, the body as edited wins; nothing here reopens a product decision.

**Probes** (in this folder; rerun with `DEVELOPER_DIR=/Library/Developer/CommandLineTools`
`SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk`):

| Probe | What it showed |
|---|---|
| `probe-contracts/` (`swift build`; `swift test` with the §8.2 flags; `swift run Snap`; `swift build -c release --product Snap` and `nm`) | The §2.1 graph in miniature builds in Swift 5 mode with `.defaultIsolation(MainActor.self)` and `NonisolatedNonsendingByDefault`. swift-testing runs; a test starts `node` with `Process`; a shielded `commit` outlives its cancelled caller; `ImageRenderer` works in a test; Release drops `#if DEBUG` symbols (16 → 0) and keeps unreferenced public ones. `-Xswiftc -DPROBE_SETTERS`: `\.accessibilityReduceMotion` and `\.colorSchemeContrast` are read-only (`\.legibilityWeight`, `\.dynamicTypeSize` are settable). `-Xswiftc -DPROBE_COLLIDE`: `Progress` and `Storefront` are "ambiguous for type lookup" beside Foundation and StoreKit; a type named `Host` is ambiguous with Foundation's |
| `probe-names/scan.sh <names…>` | Of about 200 type and file names this document uses, only `Host`, `Progress` and `Storefront` are also exported by SwiftUI, StoreKit, Vision, ImageIO, UniformTypeIdentifiers or JavaScriptCore |
| `probe-render/` (`swift run Render "$PWD/out"`; PNGs in `out/`) | `ImageRenderer` draws bundled fonts, `Canvas` with filters, `.plusLighter`, `.blur`, `.mask`, `.drawingGroup`, plates and `GeometryReader`; `TimelineView` draws one frame at the wall-clock date. `TextField`, `TextEditor`, `Picker`, `ShareLink` and `Toggle` come out as the yellow placeholder; `ScrollView` draws nothing. Vision OCR (`zh-Hans`, `en-US`) finds a Han glyph in a render and none in an English one |
| `probe-storekit/` (`Store.swift`; `typecheck.sh`; `cat-pkg/`) | The StoreKit 2 calls the adapter needs (`Product.products`, `purchase(options: [.appAccountToken])`, `PurchaseResult`, `jwsRepresentation`, `Transaction.updates`/`.unfinished`/`finish`, `AppStore.canMakePayments`, `Storefront.current?.countryCode`) type-check for macOS 14 and for Mac Catalyst iOS 17 in Swift 5 mode, with no deprecation warnings. iOS-only code (`UIActivityViewController`, `UIImpactFeedbackGenerator`, `UIApplication.open`, `textInputAutocapitalization`, `keyboardType`, `.oneTimeCode`) type-checks for Catalyst with the CLT's macOS SDK, and a planted error is caught. A whole-package Catalyst `swift build` fails: SwiftUI's macros plugin ships only inside Xcode |
| `probe-files/` (`swiftc -o files files.swift && ./files "$PWD"`) | `.atomic` + `.completeFileProtection` writes and `isExcludedFromBackup` work on macOS, so `FilePhoneStore` tests run here; a strict `Codable` lamp fails on the web's JSON (`"mark": null`, no `local`) while the lenient one decodes |

**Changes:**

| # | What changed | Where | Why |
|---|---|---|---|
| R1 | `swiftLanguageModes: [.v5]`; the risk row reworded | §2.1, §0.4, §11 | The brief requires Swift 5 language mode; the package said v6. Verified in `probe-contracts/` |
| R2 | `Progress` → `StageProgress`; `Storefront` → `StorefrontSource`; the lifecycle class is `FlowHost`, never `Host`; the lint bans the three names | §3.8, §3.10, §9.1 | Each is ambiguous beside Foundation or StoreKit in any file importing both (probe) |
| R3 | `Chart` and the reading value types move to Rules (`ReadingLot`, `ReadingWhen` with nullable night/day/kind, `ReadingBetween` as `{x, y, meta, lines}`, `ReadingMark` with nullable day, `ReadingSlots`, concrete `ComposeInput`, field-for-field `ComposedReading` with `special` as a sentence); `Compose.markFor` returns `String?`, `markOf` takes plan, reading, chart and sealed and may return nil, `markOfLamp` added, `actNight` returns `ReadingWhen`; `MarkGlyph` carries bija, natal and day; `StoredReading` mirrors the web (`mark` nullable); `StoredLamp.local` defaults when absent; an unreadable phone file is moved aside, not overwritten; `PhoneStateDecodeTests` (C) | §3.3, §3.11, §2.2, §9.9 | The old shapes could not hold what the web writes (`mark: null`, `when.night: null`, `special` text, `between` object), so a web-shaped walk seed would not decode and "unreadable reads as empty" would lose her lamp; Rules could not see Flow's `Chart`; `MarkImage` had no bija or star to draw |
| R4 | Deviation `storekit-shop`; F14 and N07 web goldens stop before buying (buying is P01, P05); `Purchases.canMakePayments`; `offers()` failure behaviour; walks P06, P07; `FakeServerConfig.offers`/`canPay`; Q44 | §3.10, §5.1, §5.7, §7 | The web's paywall and shop have no App Store (a preview gift button and notes), so "→ buy" could never be a web golden; parental controls and an unreachable App Store had no path |
| R5 | `FlowHost` in StillburnFlow holds the lifecycle (start, restart, scene, `dayTick`, the foreground flush, resend and reconcile); `AppModel` is a thin wrapper; `WalkRunner` drives `FlowHost`; walk steps `phase` and `tick`; walks F24 (web), F24b, R06, N12b re-specified; `resume-active` and `err-retry` owned by C (and B for the tap); `HostTests` | §3.10, §3.12, §3.13, §5.1, §5.4, §5.7, §7, §2.2, §9 | `AppModel` lived in the Kit, which no walk can reach, so N12b, `err-retry` and the foreground reconcile were untestable; the boot error screen had no walk |
| R6 | Erase everything: order fixed, `Outbox.clear()`, token cleared, `Flow.requestRestart`; the oracle turns `location.replace`/`reload` into an in-place relaunch (`relaunch` line); walk F19b; deviation `erase-wipe` | §3.10, §3.11, §5.3, §5.4, §5.7, §7 | Nothing could restart the run from inside a script; a queued `tend` or a stale token could reach the next account; F19's fresh start had no oracle mechanism |
| R7 | `SheetStage` (a sheet has its own `Screen`), `openSheet`/`closeSheet`; `Content.para`, `Content.status`; `ButtonSpec.left`/`.danger` | §3.8, §3.9 | `stage.sheet` was a bare enum, so neither B (keeping.js views) nor D (the sheet) had items to work with |
| R8 | `Access` and `RenderMode` environment keys; views read `\.access`, the root bridges the system values; snapshot variants set `\.access` (and `\.legibilityWeight`); `xl` variant waits for Q30 | §3.12, §6 | SwiftUI's reduce-motion and contrast values cannot be set by a snapshot (probe) |
| R9 | Snapshot faces for platform controls, flat scroll containers under `.snapshot`, and a placeholder-yellow check | §6, §9.9 | `ImageRenderer` cannot draw them (probe), so fields, the reading, the sheets and the notice would be missing from every frame and from `overflow.json` |
| R10 | `A11yReplies.reply(for:at:)` and `actionName(for:)` (E), `A11yTests` | §3.12, §2.2, §7 | `hold-a11y` had no testable mapping |
| R11 | `ShareSheet` (D; iOS controller in `Platform/iOS`, a macOS stand-in), walk N16 (the mark again, kept) | §3.12, §2.2, §5.7 | No file owned the share sheet behind `Ask.keep`; `showMark` had no walk |
| R12 | Kit view rules: `Text(verbatim:)` for staged copy, `.privacySensitive()` on her words; lint bans `UserDefaults`, `@AppStorage`, `@SceneStorage`, unguarded logging | §3.12, §9.1, §7 | E3, E4; a literal `Text("…")` parses Markdown, and interpolating a non-text value into one is deprecated in the 26 SDK (seen in the probe build) |
| R13 | `WalkAnswer`, `WalkAnswer.Buy`, `FakeServerConfig`, `WalkFault` declared; conformer isolation spelled out | §3.13 | They were referenced but never declared, so B and C could not compile alone against S0's stubs |
| R14 | `walk/lunar-shim.mjs`: the oracle answers the Chinese calendar from the app's table; walk N15 (sealed 2027-02-06); deviation `lunar-oracle` | §5.3, §2.3, §5.7, §7 | Node's ICU differs from Apple's on 447 days (2027's new year falls on different days), so goldens in those windows would hold lots the app never casts |
| R15 | No-country help (E16): walk F07b, deviation `no-country`, Q45 | §5.7, §7 | E16 had no owner and no walk |
| R16 | iOS-only code lives in `Kit/Platform/iOS/` (Apple imports only), with cross-platform switches beside it; `ios/test.sh --ios-typecheck` type-checks it for Mac Catalyst; `FieldTraits` files for D, `OpenURL.swift` for C | §2.2, §3.12, §8.3, §9, §10, §11 | Code under `#if os(iOS)` was otherwise never compiled before Xcode; the Catalyst check is proven (probe) and needs no iPhoneOS SDK |
| R17 | `LampWordsTests` (B) over map-flow-back 8.3 (the opener) and 8.5 (`wrap`) | §2.2, §9.9 | The golden vectors for two private lamp.js functions had no test |
| R18 | `ITSAppUsesNonExemptEncryption = NO`; iPhone only noted | §2.4 | HTTPS only; avoids the export-compliance question on each upload |
| R19 | `stage.disclosureAt` and deviation `disclosure` (view): the no-person line each night and after three hours (copy pending, Q13); walk N17; the web-first items (About, Report, Lamps page, set down, birth-date change, account code, refund link) registered with owners | §3.8, §7, §5.7 | map-requirements 2.3 lists them as legal or review needs with no owner here |
| R20 | `Tables.generated.swift` names all 14 table exports; `sync` checks 49 exports = functions + tables | §2.2 | The list ended in "…", so 9 of the 49 rules.js exports had no named home |
| R21 | `server.provider`: walks use a neutral stand-in provider name | §3.13, §5.1 | Unset, every AI walk shows `[LLM_PROVIDER_NAME]` and fails `StringChecks`; a real name must never reach committed goldens |

**Checked and left as they were:** every app-facing route of the contract has a `StillburnAPI` method (the Apple
notifications route is server to server); `test.sh` under bash 3.2 as `/bin/sh` handles an empty `"$@"` with `set -u`;
the Release `nm` check; Vision OCR; font registration and the Devanagari instance names; StoreKit 2 on macOS 14; the
haze, ring, trace, hold and eye models; the transcript grammar apart from R5/R6 lines.

**Still open after this review** (risks, not gaps): Swift 5 mode reports data races as warnings only; `ImageRenderer`
fidelity against the device for blur and `.plusLighter` is unproven until Xcode; the oracle's in-place reload and the
lunar shim are designed but unbuilt (B's first week); a whole-package iOS build exists only in Xcode; the 20 s
timeout differs from the contract's 30 s by the lead's choice.
