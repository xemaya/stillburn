# Stillburn iOS: the script-parity architecture

Angle: port the web's sequential async scripts nearly line by line into Swift `async` functions that drive a
`Stage`. The `Stage` is an `@Observable` model that SwiftUI renders. Headless runs drive the very same scripts with
virtual time and scripted answers, and record a transcript. That transcript is compared, line by line, with one the
real web scripts produce in Node.

Inputs: `map-flow-front.md`, `map-flow-back.md`, `map-logic-words.md`, `map-server-contract.md`, `map-look.md`,
`map-requirements.md` (all in this folder) and `web/js` at branch `move-star`.

Placeholders only. No hosts, addresses, keys or deploy details appear in this document. Use `<API_BASE_URL>` and
`<LOCAL_URL>`.

## 0. What is already proven, and two toolchain facts that changed

### 0.1 The prototype

`proto-script/` in this folder is throwaway, but it compiles and runs here.

- **`proto-script/swift/`**, a Swift 6 package:
  - `Flow`: Stage, clocks, the runner, and `doors()`/`shadows()` ported from `asking.js`;
  - `StageUI`: a time-driven `StageView`; `proto-snap`: ImageRenderer to PNG.
  - `swift test` runs 6 tests, about 1 ms each: a hand-derived golden transcript; a deterministic race between the
    reading request and the 16 s deadline; park and kill; stuck detection; the sentence splitter;
    `matchesTheWebTranscript`. The last is shown to be real: change 1 ms in the web transcript and it fails.
- **`proto-script/js/`**: `dom-shim.mjs` (about 200 lines: DOM, virtual timers, rAF, localStorage, fetch) and
  `walk-asking.mjs`. It runs the unmodified `web/js/asking.js` with its real imports (`ui.js`, `fx.js`, `api.js`,
  `keeping.js`, `rules.js`, `copy.js`, ...) in Node 22. Its `asking.transcript.txt` equals the Swift transcript byte
  for byte, timestamps included:
  ```
        0  + div.doors [Work* Love Family Myself]
      860  on #div.doors
     2060  choose -> Love
     2060  event door door=love hit=false
     2460  + p.voice.small "Not that one, then. That one can wait. This one first."
     6780  screen top
    13600  tap
  ```
- **`proto-script/shots/`**: PNGs of the Swift stage at each prompt, at 402x874 and 375x667, rendered headlessly from
  the same run at a fixed stage time.

So: the script/stage split works under Swift 6 strict concurrency; virtual time with concurrent tasks is
deterministic; the model renders to PNG with no simulator; and the web is a mechanical oracle for the scripts, not
only for the rules.

### 0.2 Toolchain facts

These were found during this phase.

- **Xcode 27.2 is now installed** at `/Applications/Xcode.app`, and `xcode-select` points at it.
  - Its license has not been accepted. Until it is, `swift`, `git` and `python3` all exit with status 69 and print
    "You have not agreed to the Xcode license agreements".
  - Workaround for every tool command: `export DEVELOPER_DIR=/Library/Developer/CommandLineTools`.
  - Accepting the license (`sudo xcodebuild -license`) is the user's action. Agents must not run it.
- **iOS SDK and runtime.** The iOS Simulator SDK (27.2) exists, but no simulator runtime or device is installed.
  - Once the license is accepted, a runtime must be downloaded before any simulator run.
  - So "what waits for Xcode" now means "what waits for the license and a simulator runtime" (7.8).
- **No SwiftUI macros.** `@Entry`, `#Preview` and `@Previewable` fail with "plugin for module 'SwiftUIMacros' not
  found". Use a hand-written `EnvironmentKey` and no previews.
  - `@State`, `@Observable`, `@ObservationIgnored`, `Canvas`, `TimelineView` and `ImageRenderer` work with
    `SDKROOT=.../MacOSX26.5.sdk`.
- **Default isolation works.** `swift-tools-version: 6.2` with `.defaultIsolation(MainActor.self)` and
  `.enableUpcomingFeature("NonisolatedNonsendingByDefault")` builds and tests under the Command Line Tools. Verified.
  The scripts can be written with no `@MainActor` noise.

-----------------------------------------------------------------------------------------------------------------------

## 1. Package layout

### 1.1 Targets

`ios/StillburnKit/Package.swift`, rewritten:

```swift
// swift-tools-version: 6.2
import PackageDescription

let main: [SwiftSetting] = [.defaultIsolation(MainActor.self), .enableUpcomingFeature("NonisolatedNonsendingByDefault")]

let package = Package(
    name: "StillburnKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "StillburnKit", targets: ["StillburnKit"])],
    targets: [
        // Pure logic. Nonisolated, Foundation only. Ported from rules.js, copy.js, safety.js, bounds.js, where.js.
        .target(name: "StillburnRules", resources: [.copy("Data")]),
        // Wire types, the StillburnAPI protocol, the HTTP client, TokenStore. Foundation only.
        .target(name: "StillburnWire", dependencies: ["StillburnRules"]),
        // The Stage, the scripts, phone storage, service protocols. Foundation + Observation, no SwiftUI.
        .target(name: "StillburnFlow", dependencies: ["StillburnRules", "StillburnWire"], swiftSettings: main),
        // SwiftUI: theme, primitives, scenes, effects, the app root, StoreKit. Resources keep their old paths.
        .target(name: "StillburnKit", dependencies: ["StillburnFlow"],
                resources: [.copy("Resources/Fonts"), .copy("Resources/Plates"), .process("Resources/Art")],
                swiftSettings: main),
        // Shared by tests and tools: the virtual runner, walks, tapes, fakes.
        .target(name: "StillburnTestSupport", dependencies: ["StillburnFlow"], swiftSettings: main),
        .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnWalk", dependencies: ["StillburnFlow", "StillburnTestSupport"], swiftSettings: main),
        .testTarget(name: "StillburnRulesTests", dependencies: ["StillburnRules"], resources: [.copy("Fixtures")]),
        .testTarget(name: "StillburnWireTests", dependencies: ["StillburnWire"], resources: [.copy("Contract")]),
        .testTarget(name: "StillburnFlowTests", dependencies: ["StillburnFlow", "StillburnTestSupport"],
                    resources: [.copy("Walks")], swiftSettings: main),
        .testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
    ],
    swiftLanguageModes: [.v6]
)
```

Module names:
- The wire module is `StillburnWire`, not `StillburnAPI`, so that it never collides with the protocol `StillburnAPI`.
- The module `StillburnKit`, and the folder `Sources/StillburnKit/Resources/{Fonts,Plates}`, must not move.
  `server/src/config.js IOS_RESOURCES` serves `/assets/fonts` and `/assets/plates` to the web from there.

### 1.2 Files

All paths are under `ios/StillburnKit/`. **Bold** marks the spine (8.1), committed first.

```
Package.swift                                   (spine)
Sources/StillburnRules/
  Data/lunar-months.json                        (A, only if the lunar decision is B, 2.4)
  JS/JSString.swift                             JS semantics: trim, \s, \w, \b, \d (ASCII), split, regex helpers   (A)
  JS/JSNumber.swift                             toFixed, fmod as truncatingRemainder, Math.round half-up          (A)
  Days/DayKey.swift  Days/Civil.swift           DayKey, civilOf, dayKey, parseDayKey, daysBetween, addDays, weekdayOf (A)
  Days/Lunar.swift                              lunar month and day: ICU wrapper or the table (2.4)               (A)
  Rules/Mansions.swift  Rules/Kinds.swift  Rules/Lot.swift  Rules/Skeleton.swift
  Rules/Nights.swift  Rules/Between.swift  Rules/Moon.swift  Rules/Doors.swift  Rules/Breath.swift   (rules.js, A)
  Rules/Compose.swift                           compose, actNight, markOf, markFor, stampOf, planFrom              (A)
  Rules/Text.swift                              wrap, words, sentences (ui.js split), article                     (A)
  Words/Words.generated.swift                   every static string and table in copy.js (make-words)             (A)
  Words/Tables.generated.swift                  rules.js tables: DOORS, SHADOWS, LOTS, MANSIONS, GUARDIANS, ...   (A)
  Words/Copy+Functions.swift                    copy.js's 33 functions, hand-ported                              (A)
  Words/InlineWords.swift                       literals that live in the scripts, not copy.js (map-flow-front App. B) (A)
  Safety/Safety.swift  Safety/Safety.generated.swift      flagsCrisis, declineOf, unLeet, normalised             (A)
  Safety/Bounds.swift  Safety/Bounds.generated.swift      the 63 bound rules                                     (A)
  Where/Where.swift  Where/HelpLines.swift      countryOf(zone:, storefront:), help lines, the E16 fallback        (A)
Sources/StillburnWire/
  **Contract.swift**                            copied from swift/StillburnAPIContract.swift, unchanged names      (spine)
  **StillburnAPI.swift**                        the protocol (5.1)                                                 (spine)
  HTTPStillburnAPI.swift  APIFailure.swift  SessionToken.swift  TokenStore.swift  RequestLog.swift      (D)
Sources/StillburnFlow/
  Stage/**Stage.swift** **Screen.swift** **Item.swift** **Contents.swift** **Asks.swift** **Line.swift**  (spine)
  Stage/**Clock.swift** (StageClock, LiveClock, VirtualClock, Ledger, Pace)                                  (spine)
  Stage/**Spawned.swift** (spawn, value(of:within:), race)   Stage/**Transcript.swift**                      (spine)
  Stage/FX.swift                                fx requests: flare, embers, dissolve, scattered, knot, spin    (spine stub; F fills in)
  **Flow.swift**                                the script context: stage, services, the `me` cache, flags   (spine)
  **Services.swift**                            DayClock, Purchases, Haptics, Share, Links, Storefront protocols (spine)
  Store/**PhoneState.swift**                    Codable stillburn.v1                                          (spine)
  Store/PhoneStore.swift  Store/Outbox.swift                                                                  (D)
  Scripts/Main.swift        js: main.js        boot, askAndRead, turnAway                                    (B)
  Scripts/Opening.swift     js: opening.js     gate, arrival, breath, take, warmClose, birth, inviteGuardian  (B)
  Scripts/Asking.swift      js: asking.js      doors, shadows, tell, confirm, sayItYourWay, sealMatter, declined, planAhead, theirStar (B)
  Scripts/Consent.swift     js: consent.js     beforeTelling, notice                                         (B)
  Scripts/Paywall.swift     js: paywall.js     lampsLeft, lampFor, packs                                     (B)
  Scripts/Help.swift        js: help.js        helpLines, crisis                                             (B)
  Scripts/Reading.swift     js: reading.js     turnAndRead, turnSky, showReading                             (C)
  Scripts/Clearing.swift    js: clearing.js    clearing, clearAgain, ACTS                                    (C)
  Scripts/Mark.swift        js: mark.js        giveMark, keep, showMark                                      (C)
  Scripts/Lamp.swift        js: lamp.js        firstLamp, resting, nightly, seventh, returnVow, shop, sanctuary, letGo, closeLamp, archive, lampRoom, speak, askAbout, giveToLamp, tend (C)
  Scripts/Keeping.swift     js: keeping.js     keepingEntry, openKeeping, mainView, forgetView, helpView     (C)
  Scripts/Native.swift      the deviations the web does not have (2.9), each marked `// native: <id>`         (B and C, one function each)
Sources/StillburnKit/
  App/StillburnRoot.swift  App/AppModel.swift  App/DebugPanel.swift  App/PrivacyCover.swift                  (E)
  Theme/Palette.swift  Theme/Fonts.swift  Theme/Metrics.swift (clamp table, screen families)                  (E)
  Primitives/StageView.swift  StageTime.swift  ScreenView.swift  ItemView.swift  SayView.swift  BalancedText.swift
  Primitives/HintView.swift  Buttons.swift  Fields.swift  DateWheels.swift  NoticeView.swift  HelpView.swift
  Primitives/ReadingView.swift  KeepingSheet.swift  Doors.swift  Cards.swift  Objects.swift                   (E)
  Scenes/SkyRing.swift  Scenes/Plate.swift (haze, eyes, zoom)  Scenes/Orb.swift  Scenes/LampView.swift
  Scenes/Seal.swift  Scenes/Hexagram.swift  Scenes/Acts/{Burn,Seal,Untie,Lamp,Sendoff,Callback}.swift
  Scenes/MarkCanvas.swift  Scenes/MarkImage.swift (1080x1620 PNG)  Scenes/GiftWords.swift                     (F)
  FX/Particles.swift  FX/Dust.swift  FX/Grain.swift  FX/Ground.swift  FX/TextSampler.swift                    (F)
  Models/RingDrag.swift  Models/HazeGrid.swift  Models/TraceModel.swift  Models/HoldTracker.swift (pure, tested) (F)
  Store/StoreKitPurchases.swift  (#if canImport(StoreKit))   Platform/Haptics+iOS.swift  Platform/Links.swift  (D)
  Resources/Fonts/*  Resources/Plates/*  (unchanged)   Resources/Art/seal-rings@2x.png @3x, seal-disc, grain.png (F)
Sources/StillburnTestSupport/
  **ScriptedRun.swift** (the virtual runner)  **Walk.swift** (walk files)  **WalkPolicy.swift**               (spine)
  **TapeAPI.swift** (replays and asserts web tapes)  FakeServer.swift (behavioural, for kill and fuzz runs)   (spine; D extends)
  FakePurchases.swift  FixedDayClock.swift  MemoryPhoneStore.swift  StringChecks.swift                       (spine; D and E extend)
Sources/StillburnSnapshots/main.swift  Catalog.swift  ContactSheet.swift                                     (E)
Sources/StillburnWalk/main.swift        swift run StillburnWalk --walk <name> [--server <LOCAL_URL>]          (D)
Tests/StillburnRulesTests/  Fixtures/*.json  FixtureLoader.swift  CalendarTests ... SafetyTests BoundsTests WordsTests (A)
Tests/StillburnWireTests/   Contract/*.json  DecodeTests.swift  LiveServerTests.swift (env-gated)            (D)
Tests/StillburnFlowTests/   Walks/walks/*.json  Walks/golden/*.web.txt *.tape.json  Walks/ios/*.ios.txt
                            WalkTests.swift  KillTests.swift  PrivacyTests.swift  ScriptMapTests.swift  NightsTests.swift (spine, B, C)
Tests/StillburnKitTests/    RingDragTests  HazeGridTests  TraceTests  HoldTests  PaceTests  MarkImageTests  LayoutTests (E, F)
```

Outside the package:

```
ios/test.sh                    the one entry point (7.1)                                                 (spine)
ios/tools/make-words.mjs       copy.js, rules.js tables, safety and bounds lists -> *.generated.swift     (A)
ios/tools/fixtures/            make-fixtures.mjs + engine.mjs (from tools-proposal/), run under JSC      (A)
ios/tools/script-map.mjs       JS function hashes vs `// js:` markers in Swift (2.6)                     (spine)
ios/tools/sync.mjs             runs make-words, fixtures and script-map with --check, one report         (spine)
ios/tools/walk/                the web oracle (2.7): shim.mjs, hooks.mjs, walk-fx.mjs, server.mjs,
                               llm-stub.mjs, policy.mjs, run.mjs                                        (spine core; B and C extend)
ios/tools/local-server.sh      the real server on a temp DB_PATH, model off, preview lamps on (D)
ios/tools/lint.mjs             replaces check-screens.py (7.7). Node, because python3 needs DEVELOPER_DIR (E)
ios/App/                       was ios/Stillburn/: StillburnApp.swift, Info, entitlements, PrivacyInfo.xcprivacy,
                               Stillburn.storekit, Assets.xcassets. Thin; built only with Xcode             (E)
ios/make-icon.sh               kept
```

### 1.3 The old code: keep, adapt or delete

| Old file | Verdict | Where it goes / why |
|---|---|---|
| `Package.swift` | adapt | rewritten as 1.1; swift 6, five targets |
| `Design/Theme.swift` | adapt | `Theme/Palette.swift` + `Fonts.swift`; keep `Color(hex:)` and the font registration; rename the palette (old urushi -> night `#0B0C0E`, old ivory -> pearl `#EAE6DD`, old pearl -> mint); drop `LacquerBackground`, `MetaRow` and `QuietLink` |
| `Design/Ornaments.swift` | adapt | keep `CentredGlyph` (bija centring) in `Scenes/Seal.swift`; delete `GiltRim`, `BijaMedallion`, `SignMedallion`, `Medallion` and `QuietLine` |
| `Design/AppIconArt.swift` | delete | the icon is an open question (map-look 7) |
| `Sanctuary/DustField.swift` | adapt | the grid and brush become `Models/HazeGrid.swift` (.55 need, 24x32 grid, brush max(26, 10% W), 140 blobs); `SeededGenerator` goes to `FX/Particles.swift` |
| `Sanctuary/GuardianPlate.swift` | adapt | `Scenes/Plate.swift`; drop the 1.055 scaleEffect |
| `Ward/WardScreen.swift` | adapt | `BurnSparks` becomes the embers in `FX/Particles.swift`; `burnWithoutHolding` becomes the accessibility action for burn |
| `Core/Guardian.swift` | adapt | the loader logic only; data now comes from `GUARDIANS` in copy.js (generated); `zodiacSigns` and `signsLabel` are gone |
| `Resources/guardians.json` | delete | nothing reads it (checked: neither the server nor the web); it carries zodiac data |
| `Core/Mansions.swift`, `Core/Almanac.swift` | delete | replaced by ports of rules.js checked against fixtures; reuse a function only if it passes the fixtures unchanged |
| `Core/Readings.swift`, `Core/Evenings.swift`, `Core/EveningReminder.swift` | delete | no daily reading; no reminder in 1.0 (D23) |
| `Core/Membership.swift`, `Core/AppStoreSubscriptions.swift`, `Core/AppStore.swift` | delete | subscription; replaced by `Purchases` and consumables |
| `Book/*`, `Compass/*`, `Onboarding/*`, `Keeper/*`, `Shell/AppShell.swift` | delete | old flow. SkyChart: map-requirements calls it a starting point, map-look says drop; follow map-look, but F may lift ring math by hand |
| `Sanctuary/{ShrineArt,ShrineCard,Smoke,SanctuaryScreen,SpeechListener}.swift` | delete | shrine, censer and smoke are banned by the modern skin; no voice input in 1.0 (D24) |
| `Resources/{Book,Compass}`, `Sanctuary/censer.png`, `Ward/ward-paper.png` | delete | unused |
| `Resources/Sanctuary/seal.png` | delete | replaced by `Art/seal-rings@2x/@3x.png` and `seal-disc` (map-look 3.9) |
| `Resources/Fonts/*`, `Resources/Plates/*` | keep in place | served to the web from this path |
| `StillburnSnapshots/main.swift` | adapt | its `render()` (ImageRenderer to PNG) is kept; the catalog becomes walk-driven (7.6) |
| `Tests/CoreTests.swift` | adapt | the dust and haze tests go to `HazeGridTests`; everything else is deleted |
| `Tests/MembershipTests.swift` | delete | |
| `ios/test.sh` | adapt | 7.1 |
| `ios/check-screens.py` | adapt | rules ported to `ios/tools/lint.mjs` and widened to the new folders |
| `ios/Stillburn/StillburnApp.swift` | adapt | moved to `ios/App/`; `WindowGroup { StillburnRoot() }`; `EveningReminder` removed |
| `ios/Stillburn/Stillburn.storekit` | adapt | replace the subscription group with the consumables `stillburn.lamp.one` and `stillburn.lamp.three` |
| `PrivacyInfo.xcprivacy`, entitlements, `Assets.xcassets` | adapt | per D17 and E3; no push entitlement |
| `Stillburn.xcodeproj` | keep, fix later | needs Xcode; it points at `ios/App` and the package product |
| `ios/README.md` | rewrite | the commands from 7.1; no setup details |

-----------------------------------------------------------------------------------------------------------------------

## 2. Behaviour and copy parity with web/js

### 2.1 Three layers, three mechanisms

| Layer | Source | How it reaches Swift | What catches drift |
|---|---|---|---|
| Data (strings, tables, lists) | copy.js (48 exports), rules.js tables, safety.js and bounds.js private lists, where.js tables | generated by `ios/tools/make-words.mjs` | `sync.mjs --check`: the generated headers carry the sha256 of their sources |
| Functions (49 rules exports, 33 copy functions, safety, bounds, where) | rules.js, copy.js, safety.js, bounds.js, where.js | hand-ported, same names and argument order | JSC fixtures (`Tests/StillburnRulesTests/Fixtures`, 3.6 MB, 13 files) |
| Scripts (main, opening, asking, consent, paywall, help, reading, clearing, mark, lamp, keeping, ui) | the async flow | hand-ported nearly line by line, with a `// js:` marker per function | (a) `script-map.mjs` flags changed JS functions; (b) walk transcripts from the web oracle must equal the Swift transcripts (2.7) |

### 2.2 Words

`node ios/tools/make-words.mjs <repo>` imports copy.js and rules.js in Node 22 (neither touches the DOM) and writes:

- **`Words.generated.swift`**: every static export under its exact JS name, so a ported line reads the same.
  ```swift
  // GENERATED by ios/tools/make-words.mjs from web/js/copy.js sha256:<hash>. Do not edit.
  public enum ASK { public static let bring = "Bring me what weighs on you."; public static let hit = "I thought so." /* ... */ }
  public let SHADOW_LINES: [String: String] = ["work/above": "A hand above you, heavier than it should be.", /* ... */]
  ```
  Nested objects become nested enums; records keyed by enum values become `[Key: Value]` with the key types from
  `Contract.swift` (`Door`, `ShadowKey`, `Block`, `Grade`, `Remedy`, `GuardianKey`, `Act`). A JS function inside a
  copy object becomes a `static func` whose signature is generated and whose body A hand-ports in
  `Copy+Functions.swift` (e.g. `READING.foretold(_:)`). The generator fails on any value it cannot type; no `Any`.
- **`Tables.generated.swift`**: rules.js data: `DOORS`, `DOOR_NAMES`, `SHADOWS` (key, label, block, cls, remedies),
  `LOTS`, `GRADES`, `GRADE_CLAUSES`, `BLOCK_NAMES`, `BLOCK_LINES`, `WHY_NOW`, `SPECIAL`, `MANSIONS`, `MANSION_STARS`,
  `ACT_VERBS`, `GUARDIANS` (from copy.js: name, deva, bija, stand, own, eyes, callback), `NIGHT_ASK`, `NIGHT_REPLY`,
  `ANSWERS`, `RESTATE_FALLBACK`, `STARTERS` and the rest in map-logic-words.
- **`Safety.generated.swift`, `Bounds.generated.swift`**: safety.js's private lists (146 PHRASES, 2 DANGER,
  31 GUARDED, 10 ABSENT, 7 WISHES, 14 NEGATORS, HARMLESS, the leet map) and bounds.js's 63 rules in 6 kinds. The
  generator copies the two files to a temp folder (never the repo), appends one `export { ... }` line, imports the
  copy, deletes it. Regexes are emitted as sources and compiled once through the JSString helpers (2.5).

**`InlineWords.swift`** (hand-written) holds the user-visible literals that live in the scripts rather than copy.js
(map-flow-front Appendix B: "Tap to go on", "Press and hold the light", "Take it", "Tell it", "None of these",
"The matter", "Seal", "Lot <n>", "Call <n>[ or <n>]", "Something went quiet. Come back in a moment.", "Rest", month
names, "For today/For tomorrow/For <Weekday>", ...), each with its JS file and line.
`WordsTests.inlineWordsExistInJS` fails when the web rewords one.

Copy that exists only on iOS (the age stop screen, the offline gate, the purchase-pending line, update-the-app)
lives in `Words/NativeWords.swift`, each string tagged `// native: D8`. The user writes it (D8); the lint fails on a
native string with no decision id.

### 2.3 Functions

- Hand-port each export into the files listed in 1.2. Keep the JS name, the argument order, and the shape of the
  return value.
- JS objects returned by rules become small `Sendable` structs whose property names equal the JS keys. Examples:
  `Skeleton { lot, kind, still, loosen, tonight, block, special, door, shadow }` and
  `Tonight { phase, act, still, ... }`.
- A test that decodes the fixture row straight into the struct then checks the shape for free.

Fixtures come from `ios/tools/fixtures/make-fixtures.mjs <repo> <out>`, which runs `engine.mjs` under
`/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc -m`. Prototypes for both are in
`tools-proposal/`, and the outputs are previewed in `fixtures-preview/`.

| Fixture | Rows (about) | Swift test |
|---|---|---|
| `calendar.json` | every day 1900-2100 | `mansionEveryDay`, `lunarEveryDay` |
| `kinds.json`, `moon.json` | per day | `kindOf`, `moonOf` |
| `lots.json` | lot casting domain | `castLotDomain` |
| `nights.json`, `tonight.json` | sealed x today x natal grid | `nightsTable`, `tonightOf` |
| `readings.json` | skeleton + compose grid | `composeReading` (equality of the whole struct, encoded back to JSON with sorted keys) |
| `copy.json` | every copy function, every enumerated input | `copyFunctions` |
| `civil.json` | 11 zones x DST edges x 04:00 turn | `civilNight(zone:)` |
| `safety.json` | 2,461 rows | `crisisCheck`, `declines` |
| `bounds.json` | 1,028 rows | `boundsCheck` |
| `where.json` | zones and languages | `countryOfZone` |
| `glyphs.json` | seal and lot geometry | `glyphGeometry` |
| `meta.json` | sha256 of each web/js file and the engine id | `fixturesAreFresh` (fails when web/js changed since generation) |

Help lines:
- `HelpLines.swift` ports `countryOf()` and the per-country lines.
- On iOS the country comes from `Storefront.countryCode`, which is alpha-3. It is mapped to alpha-2 by a
  generated table.
- Then it falls back to where.js's time-zone logic.
- Then to the US lines plus the public all-countries page (E16).
- The crisis screen works with no account and no network (E12). No string here needs the server.

### 2.4 The lunar calendar (decision for the lead)

Apple's ICU (JavaScriptCore and Foundation) and Node/Chrome's ICU disagree on 447 days between 1900 and 2100:
- live windows 2027-02-06..03-07 and 2030-02-02..03-03;
- birth windows in 1954, 1955, 1987 and 1999.

The iPhone will agree with JSC; the web in Chrome will not.

- **Option B (recommended): a bundled lunar-month table.** 2,489 rows, `Data/lunar-months.json`, shared by
  rules.js (a web change) and `Days/Lunar.swift`. Both platforms then agree by construction, and fixtures can come
  from Node.
- **Option A: keep ICU.** The fixtures must then come from JSC, which is the Apple behaviour. The web and the app
  will give different mansions to some users born in those windows.

This touches the web, so it is the user's call. Until it is made, A's port wraps `Calendar(identifier: .chinese)`,
and the fixtures stay JSC-made.

### 2.5 JS semantics helpers (`JS/JSString.swift`, `JS/JSNumber.swift`)

Every port goes through these. Never use Foundation's defaults where JS differs.

- `jsTrim(_:)`:
  - JS `\s` (`String.prototype.trim`) includes U+FEFF and excludes U+0085;
  - `.whitespacesAndNewlines` gets both wrong.
- Regexes:
  - the web regexes have no `u` flag, so `\w`, `\b` and `\d` are ASCII only;
  - compile them with `NSRegularExpression` plus explicit ASCII classes (`[A-Za-z0-9_]`), not `\w`;
  - always work on `unicodeScalars` or `NSString` UTF-16 ranges, the same unit as JS string indices.
- `sentences(_:)`, from ui.js: `/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g`, trimmed, with empties dropped.
  The prototype version is in `proto-script/swift/Sources/Flow/Stage.swift`.
- Numbers:
  - `%` is `truncatingRemainder`;
  - `Math.round` rounds half up toward +infinity, `(x + 0.5).rounded(.down)`;
  - `toFixed` has its own helper.
- Times are formatted by hand. `DateFormatter` may emit U+202F before AM/PM.
- `article()` treats only uppercase vowels as vowels. Keep that.
- `Date.UTC` month round-trip validity (`birth valid()`) becomes `JSDate.isValid(y:m:d:)`.

### 2.6 The script map

Each ported function starts with a marker naming its JS twin and that function's source hash:

```swift
// js: asking.js#doors 3f9a1c2e
func doors(_ guess: Door, note: String? = nil) async throws -> Door {
```

`node ios/tools/script-map.mjs <repo> ios/StillburnKit --check`:
1. finds every top-level `function` and `export (async) function` in the 13 flow files, by brace matching
   (no dependencies);
2. hashes each one: sha256 of its source with whitespace collapsed, first 8 hex characters;
3. reads the markers.

It prints a table: ported and fresh, **stale** (hash differs), **missing** (no marker), or **orphan** (marker with
no JS twin). `--check` fails on stale or missing.

An allowlist covers the DOM-only helpers that have no twin: `h`, `fit`, `centreOf`, `svg`, `ensureFx`. Each
allowlist entry carries a reason. After a re-port, `--update <file#fn>` rewrites the hash in the marker. The rule
is that someone has to look.

### 2.7 The web oracle: walk transcripts

This makes "review against the JS" mechanical for the scripts themselves.

**A walk** is a JSON file in `Tests/StillburnFlowTests/Walks/walks/`, consumed by both runners:

```json
{ "name": "front/ai-on/love-left/model-yes/untie", "start": "2026-12-10T21:30:00", "zone": "America/New_York",
  "storefront": "USA", "phone": {}, "server": { "ai": true, "freeLamps": 1, "llm": "stub/love-left-untie" }, "latency": 300,
  "launches": [
    { "answers": [ {"tap": {}}, {"breath": 2600}, {"take": "lamp"}, {"tap": {}}, {"dates": "1994-03-02"}, {"wipe": {}},
                   {"eyes": {}}, {"tap": {}}, {"hold": [900]}, {"choose": "Love"}, {"choose": "One who left"}, {"tap": {}},
                   {"notice": "agree"}, {"text": "He left in March and I still set two cups"}, {"choose": "This is it"},
                   "...", {"trace": {}}, {"choose": "Light the lamp"}, {"tap": "Rest"} ], "until": "park" },
    { "advance": {"days": 1, "at": "21:40"}, "answers": [ {"choose": "Worse"}, "...", {"tap": "Rest"} ], "until": "park" } ],
  "faults": [ {"route": "/api/reading", "late": 17000} ] }
```

Answer kinds, one per `Ask` (3.3): `tap`, `choose` (a visible label), `clicked`, `hold` (press lengths), `breath`,
`take`, `dates`, `text`, `notice`, `wipe`, `eyes`, `ring` (velocity), `trace`, `swipe`, `gather`, `buy`, `keep`,
`sheet`. A mismatch fails at once: "walk expected choose, script asked hold at t=12345".

**The Node runner**, `ios/tools/walk/`, grown from `proto-script/js/`:
- `shim.mjs`: the prototype's DOM and virtual timers, plus `Date` faked to `start + clock.now` (the scripts and the
  server see the same time), real `Intl` with `TZ` per walk, `navigator.language`, `URL.createObjectURL`, a no-op
  2D canvas. rAF steps at 16 ms whenever a callback is pending and no timer is due sooner.
- `hooks.mjs`: a `module.register` loader hook resolving `web/js/fx.js` to `walk-fx.mjs`, which does
  `export * from '<fx.js>?real'` and overrides only `startDust` (no-op), `haze` (coverage from the policy's `wipe`;
  there are no pixels) and `dissolveToPoint`'s pixel sampling (a fixed count). Every fx call logs
  `fx <name> @<head> <params>`. The scripts run unmodified.
- `server.mjs`: the real server in process, no sockets: `createApp({ store: openStore(<temp file>), llm: llmStub,
  cfg: configFrom({ PREVIEW_FREE_LAMPS: '1', ... }) })`, called by the faked fetch with mock `req` (a Readable body)
  and `res`. (`probe/serve.mjs` already runs this handler with the model off, but on a port; in the walk it must not
  touch sockets, because the timers are virtual. Mock req/res is unproven: the spine's first task.) It keeps the
  session cookie, delays each response by `latency`
  virtual ms, applies `faults` (offline, late, status), and writes the **tape**: each request (method, path,
  canonical body, auth kind) and response. Tokens, lamp ids and `appAccountToken`s are normalised (`<TOKEN>`,
  `<LAMP-1>`, `<UUID-1>`), so tapes hold no secrets.
- `llm-stub.mjs`: deterministic `chatJSON` answers per job (restate, probe, reading) chosen by the walk's `llm` key.
  Tapes never hold real model output.
- `policy.mjs`: finds the armed prompt in the DOM (choose: connected buttons with click listeners; tap: `pointerup`
  on the screen while its hint shows; hold: `pointerdown` targets; ring: pointermove samples; inputs; date selects)
  and applies the next answer with the dwell rule shared with Swift's `WalkPolicy`: choose at prompt + 1200; tap at
  max(arm, posted + delay + 900); hold presses at + 600 each, 500 apart; text typed at once, sent at + 1500.
- `run.mjs <repo> [--walk <name> | --all] --out <Walks/golden>`: one child process per launch (fresh module state,
  like a reload); localStorage and the DB file carry over. Writes `<name>.web.txt` and `<name>.tape.json`, headed
  `# web/js <sha8> server <sha8>`.

**The Swift runner** (`StillburnTestSupport`): `WalkRunner.run(_:)` builds per launch a new `Stage(VirtualClock)` and
`Flow`, sharing one `MemoryPhoneStore` and one `TapeAPI`. `TapeAPI` replays the tape and asserts each request equals
the taped one, so request bodies must match too. `WalkTests.walk(_:)`, parameterised over every walk, expects
`swift == golden.web.txt`, or for walks listed in `Walks/DEVIATIONS.json` (2.9) the reviewed `Walks/ios/<name>.ios.txt`
(the part before the first deviation still compares with the web).

**Transcript grammar** (the prototype's `Content.signature` in Swift, `sig()` in the shim):

```
<t ms, 7 wide>  screen <kind>[.<tag>]                    a screen came in (after the old one's 560 ms)
                + <head> "<text>" | [<labels>]           an element added to a screen region
                on|chosen|open|lit|dim|stamped #<head>   a state class on a screen-level element
                vanish <head> <ms>                       a fade-out began
                fx <name> @<head> <params>               a particle or canvas effect
                tap | choose -> <label> | held <ms>+<ms> | typed <n> words | ring v=<v> | wiped | eyes <n> | traced | swiped | gathered
                event <name> k=v ...                     POST /api/event, sorted keys
                api <METHOD> <path>                      any other request (bodies are in the tape)
                store <keys>                             stillburn.v1 written (keys only)
                sheet open <name> | sheet close | park
```

Text in transcripts comes only from walk fixtures. Gift words are logged as `typed <n> words`, never verbatim.
Coordinates and wraps are not in transcripts; snapshots (7.6) cover layout.

Cost: the Node runner is the largest tool here (about 900 lines on top of the prototype's 200), and needs no change
to web/js.

### 2.8 Staying in step when the web changes

`ios/test.sh` starts with `node ios/tools/sync.mjs --check`, which reports in one table:

1. **Words stale.** The copy.js, rules.js, safety.js or bounds.js hash differs from the generated headers.
   - Fix: run `make-words.mjs`. That is a pure regeneration; commit it.
2. **Fixtures stale.** `meta.json` hashes differ. Fix: run `make-fixtures.mjs`. Any failing rules test is then a
   real port task.
3. **Script map stale or missing.** Lists the JS functions to re-port.
4. **Goldens stale.** The walk header's web/js hash differs. Fix: run `walk/run.mjs --all`, then run
   `swift test --filter WalkTests`. Every failing walk points at the first differing line.

The loop is one command: `ios/tools/sync.mjs --update`. It regenerates 1, 2 and 4, then prints the list of Swift
functions to touch. Nobody hand-edits generated files or goldens.

### 2.9 Native deviations

Each deviation is:
- one entry in `Walks/DEVIATIONS.json`: `{ id, why, walks: [...] }`;
- one function in `Scripts/Native.swift` marked `// native: <id>`;
- one `.ios.txt` golden per affected walk, reviewed by hand.

| id | What iOS does differently | Source |
|---|---|---|
| `age-day` | `birth()` checks 18+ to the day; under 18, a stop screen, not a chart | map-requirements (18+) |
| `no-invite` | no gate: `SessionBootstrap.ensure()` creates the account silently (needs S2, S3); DEBUG and TestFlight against today's server keep the ported gate | D2 |
| `paywall-402` | `402` at `lightLamp` shows the paywall and retries; it never falls back to a free local lamp | map-requirements |
| `offline-gate` | with `me == nil`, the first lamp may start offline; later lamps need the server | D5 (b) |
| `menu-everywhere` | the corner entry is on every screen after the first run | E12, D4 |
| `pending-lamp` | the lamp is saved (id nil) before `api.lamp`; `409 lit` adopts the server's lit lamp from `/api/me` | 3.8 |
| `outbox` | tend and close that fail go to the outbox and are retried; the web drops them | 5.4 |
| `fades-paced` | Reduce Motion halves fades as well as waits | map-look 4.4, 7.4 |
| `notice-version` | AI counts as off when `me.ai.version` differs from the bundled `AI_NOTICE.version` | S1 |
| `err-retry` | the boot error screen restarts on tap or on return to the foreground | 3.9 |

The rule is: no deviation without an id, and none for taste. Visual differences, such as animating a reflow, are
not script deviations and do not appear in transcripts.

### 2.10 Parity tests (complete list)

- `StillburnRulesTests`: one test per fixture file (table 2.3), plus `WordsTests.generatedAreFresh` and
  `WordsTests.inlineWordsExistInJS`.
- `StillburnFlowTests.WalkTests`: every walk equals its web golden, or its reviewed iOS golden.
- `StillburnFlowTests.ScriptMapTests`: wraps `script-map.mjs --check` output committed as `script-map.json`.
  Fails on stale or missing.
- `StillburnWireTests.DecodeTests`: the 54 `contract-fixtures` and `INDEX.json` decode into the wire types.
- `StillburnFlowTests.TapeRequestTests`: across all tapes, the Swift request bodies equal the web's. It also checks
  the privacy rules (7.7).

-----------------------------------------------------------------------------------------------------------------------

## 3. Flow architecture

### 3.1 The Stage

The stage is a timeline: every visual change is a timestamped record. Views are pure functions of
`(stage, stage time)`.

```swift
// Sources/StillburnFlow/Stage/Stage.swift (default isolation: MainActor)
public typealias StageMS = Double

@Observable public final class Stage {
    public init(clock: StageClock, pace: Pace, record: Bool)
    @ObservationIgnored public let clock: StageClock
    public private(set) var screens: [Screen]          // 1, or 2 while the old one fades
    public private(set) var prompts: [Prompt]          // what views should take input for
    public var sheet: Sheet?                           // Privacy & help, the mark again (3.9)
    public let fx: FXQueue                             // particle requests, read by the fx layer
    @ObservationIgnored public private(set) var transcript: Transcript?   // nil in Release
    @ObservationIgnored public var onPrompt: ((Prompt) -> Void)?          // the headless policy hooks in here

    // ui.js
    public func screen(_ kind: ScreenKind, _ tags: ScreenTag...) async throws -> Screen
    @discardableResult public func say(_ r: Region, _ text: String, style: Voice = .voice,
                                       stagger: StageMS = 1000, before: Item? = nil) -> Line
    @discardableResult public func add(_ r: Region, _ c: Content, before: Item? = nil) -> Item
    @discardableResult public func replace(_ old: Item, with c: Content) -> Item        // el.replaceWith
    public func set(_ i: Item?, _ f: Flag)                                               // classList.add
    public func unset(_ i: Item?, _ f: Flag)
    public func vanish(_ items: Item?..., ms: StageMS = 600) async throws               // also Promise.all of vanish
    public func remove(_ items: Item?...)
    @discardableResult public func hint(_ r: Region, _ text: String, delay: StageMS = 2200) -> Item
    public func holdHint(_ r: Region, _ text: String, delay: StageMS) -> HoldHint
    public func wait(_ ms: StageMS) async throws
    public func tap(_ r: Region, text: String = TAP_TO_GO_ON, delay: StageMS = 2400) async throws
    public func choose<V: Sendable>(_ options: [(ButtonRef, V)]) async throws -> V
    public func clicked(_ b: ButtonRef) async throws
    public func hold(_ target: Item, ms: StageMS = 800, accumulate: Bool = false, hint: HoldHint? = nil) async throws
    public func ask<A: AskSpec>(_ spec: A) async throws -> A.Answer                     // bespoke gestures, 3.3
    public func animate(_ i: Item, _ a: Motion, ms: StageMS) async throws               // ring spin, plate zoom, paper flight
    public func park() async throws -> Never                                             // resting(): never resolves
    // the concurrency the JS has
    public func spawn<T: Sendable>(_ body: @escaping () async throws -> T) -> Spawned<T>
    public func value<T: Sendable>(of s: Spawned<T>, within ms: StageMS) async throws -> T?   // Promise.race with a deadline
    public func first(_ a: Spawned<Void>, _ b: Spawned<Void>) async throws                    // Promise.race of two
}

@Observable public final class Screen: Identifiable {
    public let id: Int; public let kind: ScreenKind; public let tags: Set<ScreenTag>
    public var enteredAt: StageMS; public var leftAt: StageMS?
    public var items: [Item]                          // each item knows its Region.slot
    public var main: Region { get }; public var slot: Region { get }; public var below: Region { get }
}
public enum ScreenKind: String, Sendable { case centred, top, scroll, night, plate, help, err }
public enum ScreenTag: String, Sendable { case reading, notice, gate, doorway /* extend in the spine file only */ }
public struct Region: Sendable { public let screen: Screen; public let slot: Slot }
public enum Slot: String, Sendable { case main, slot, below, corner }

@Observable public final class Item: Identifiable {
    public let id: Int; public let content: Content; public let at: StageMS; public let slot: Slot
    public var revealAt: [StageMS]        // say(): per sentence
    public var showAt: StageMS?           // hints
    public var flags: [Flag: StageMS]     // when each state class was added
    public var picked: Int?               // which button was pressed (door.open, card.on)
    public var hidden: Set<Int>           // buttons set to display:none
    public var fade: Fade?                // vanish()
    public var motion: [MotionRecord]     // animate()
    public var progress: Double           // hold, wipe and trace progress, written by the view
    public func button(_ i: Int) -> ButtonRef
}
public enum Flag: String, Sendable { case on, chosen, open, lit, dim, stamped, small, gold, away, awake, quiet }

public struct Line: Sendable { public let item: Item; public let doneAt: StageMS
    public var done: Void { get async throws } }     // JS `await el.done`
```

`Content` is one enum in `Stage/Contents.swift`, spine-owned and declared complete from the JS inventory.
- Every case has `signature`, which mirrors the web's tag and classes for transcripts.
- Every case has `values` or labels for `choose`.
- Exhaustive `switch` in `ItemView` makes the compiler list any case without a view.

The table is S0's first cut. `Content.swift` is the source of truth, and `SignatureTests` pins each signature as the
oracle's shim writes it. The signature audit of 2026-12-10 ran the real web code on the shim and changed the rows marked
(audit).

| Case | JS element | Notes |
|---|---|---|
| `.voice(style: Voice, sentences: [String])` | `p.voice[.small/.matter/.dim]` | made by `say` only |
| `.meta(String, red: Bool)` | `div.meta` | |
| `.note(String, plain: Bool)` | `div.note[.plain]` | |
| `.hint(String)` | `div.hint` | |
| `.corner` | `button.corner` | Privacy & help |
| `.title(String)` | plain `h1` | (audit) keeping.js's view titles and the crisis page's title; the gate's "Stillburn" is `.meta("Stillburn", red: false)`; the web's only `h1.title` is inside `.guardianName` |
| `.buttons(ButtonGroup)` | `button.btn`, `div.row`, `div.stack`, `div.answers` | `ButtonGroup { layout: .single/.row/.stack/.answers; [ButtonSpec(label, quiet, disabledUntil)] }` |
| `.anchor(String)` | `div.anchor` | tell |
| `.matter(String)` | `p.matter` | (audit) written as its sentences joined by one space, as the shim writes any `p.matter` |
| `.field(FieldSpec)` | textarea / input | `FieldSpec { kind: .tell/.yourWay/.gift/.code; starter, max, minWords, label, sendLabel, cancelLabel }` |
| `.giftBox(FieldSpec, note:, buttons:)` | `div.giftbox.fade` | (audit) lamp.js giveToLamp's box as one item: input, `div.note`, `div.row [Give it \| Not tonight]` |
| `.dates(DateSpec)` | three selects | birth and theirStar; years per JS |
| `.bigDate(String)` | the big date | |
| `.doors([DoorButton])`, `.cards([Card])`, `.objects([WarmObject])` | `div.doors`, `div.cards`, the take grid | |
| `.orb(OrbState, vowSeal: SealSpec?)` | `div.orb[.state]` | breath, the lamp, the acts; (audit) returnVow's vow seal inside the orb-hit: `div.orb.gold [div.vow-seal.small "…"]` |
| `.nights(lit:)` | `div.nights` | lampView's night dots (the lamp is orb + meta + nights) |
| `.seal(SealSpec)` | `div.seal[.small]`, `div.vow-seal` | (audit) `held`: the seal act's bare holder, `div [div.seal "…"]`; `stamped` is the view's and writes nothing |
| `.hexagram([Bool])`, `.caption([String])` | lot lines, `Lot n · name` | |
| `.plan([PlanRow])` | `div.plan` | (audit) put up empty and updated a row at a time; strings are the row texts and the mark row's bija (icon `seal:<bija>`) |
| `.ring(RingSpec)` | `fx.ring` | natal, small, labels (hidden from VoiceOver) |
| `.plate(PlateSpec)` | `.plate-screen` | guardian, haze need, eyes, zoom |
| `.readingPart(ReadingPart)` | showReading parts | (audit) the chart line is `div.meta`; rd.when and rd.between are staged as `.meta` + `.loosen` (`p.gives`) + `.special` |
| `.paper(PaperSpec)`, `.knot`, `.lights(count:)` | clearing objects | (audit) the call-back is `div.gather [div.orb]`; an empty paper line is the bare `div.paperline` |
| `.mark(MarkGlyph, traced:)` | `canvas.mark[.lit]` | (audit) no text: the trace is `set(.lit)` on giveMark's canvas |
| `.giftWords(lines:, vow:)` | `div.giftwords > div.giftline` | (audit) wrapped at 24 (26 for the vow's line); the vow night's are `.fade` / `.dim` |
| `.helpLines(HelpBox)` | `div.help.helpbox` | (audit) keeping.js's help view, one item; the crisis page stages `HelpBox.parts` (`.title`, `.para`, `.helpLine`, `.helpMore`) one item each |
| `.packs([PackOffer])`, `.notice(NoticeSpec)`, `.links([LinkSpec])` | | |
| `.rule`, `.spacer(CGFloat)` | | |

### 3.2 ui.js to Swift, primitive by primitive

| JS | Swift | Semantics kept |
|---|---|---|
| `wait(ms)` | `try await wait(ms)` | stage ms. Live: real ms = ms x pace. Virtual: jumps |
| `screen(...cls)` | `try await screen(.top)` | old screen `leftAt = now`, W560, removed; new one appended with `enteredAt = now`; returns at once |
| `say(p, t, {cls, stagger, before})` | `say(r, t, style:, stagger:, before:)` | `revealAt[i] = now + 60 + i*stagger`; `doneAt = last + 800`; sentences split as ui.js |
| `vanish(el, ms)` / `Promise.all([...])` | `try await vanish(a, b, ms: 400)` | fade stamped, wait ms, remove |
| `hint(p, t, delay)` / `.clear()` | `hint(r, t, delay:)` / `remove(h)` | `showAt = now + delay` |
| `holdHint` | `holdHint(r, t, delay:)` | the view hides it while pressing and re-shows it 1400 after release |
| `tap(p, {text, delay})` | `try await tap(r, text:, delay:)` | the hint plus a prompt armed after 350 (raw); ignores taps on controls |
| `choose([[b, v]])` | `try await choose([(row.button(0), true), ...])` | first press wins; buttons stay enabled, as on the web |
| `clicked(b)` | `try await clicked(b)` | |
| `hold(el, {ms, accumulate, onProgress, onDown, onUp})` | `try await hold(item, ms:, accumulate:, hint:)` | progress lives in `item.progress`, written by the view; scenes read it instead of `onProgress`; FAST finishes on press |
| `el.done` | `try await line.done` | |
| `el.classList.add(x)` | `set(el, .x)` | |
| `el.replaceWith(n)` | `replace(el, with: ...)` | |
| `centreOf(el)` + fx at points | `fx.flare(at: .centre(of: item), ...)` | symbolic anchors; views resolve them with anchor preferences |
| `Promise.race([asked, wait(16000)])` | `try await value(of: asked, within: 16000)` | proven in the prototype |
| `new Promise(() => {})` | `try await park()` | |
| `api.event(name, props)` | `api.event(.door(door, hit:))` | typed `FunnelEvent`; never throws |
| `local.get()` / `local.set({...})` | `phone.get()` / `phone.set { $0.lamp = ... }` | the same write points |
| `new Date()` | `day.now()` | injected `DayClock` (3.4) |
| `x.catch(() => null)` | `try? await x` | but never swallow `CancellationError`: use `await api.quiet { ... }`, which rethrows cancellation |

### 3.3 Prompts and answers

```swift
// Stage/Asks.swift (spine)
public struct Prompt: Identifiable, Sendable { public let id: Int; public let ask: Ask; public let at: StageMS; public let armAt: StageMS }
public enum Ask: Sendable, Equatable {
    case tap(hint: String, delay: StageMS)
    case choose(item: Int, labels: [String])
    case clicked(ButtonRef)
    case hold(item: Int, ms: StageMS, accumulate: Bool)
    case breath(orb: Int)                          // press and hold the light; answer: held ms
    case take(grid: Int)                           // pick, maybe switch, then "Take it"
    case dates(item: Int)                          // wheels plus a give button
    case field(item: Int)                          // text plus send, or cancel
    case notice(item: Int)                         // two ticks plus Agree, or Keep
    case wipe(plate: Int, need: Double)
    case eyes(plate: Int)                          // two touches, nearest unopened eye within 64 pt
    case ring(item: Int)                           // drag; answer: release velocity
    case trace(mark: Int)
    case swipe(item: Int, past: Double)            // send-off: drag up past -70
    case gather(item: Int, ms: StageMS)            // callback: hold while lights come home
    case buy(packs: Int)                           // StoreKit sheet result
    case keep(mark: Int)                           // share sheet: kept or not
    case parked
}
public enum Reply: Sendable, Equatable {
    case tap, index(Int), held([StageMS]), breath(StageMS), take(TakePick), dates(DateParts), text(String?),
         notice(agreed: Bool), done, velocity(Double), bought(BuyOutcome), kept(Bool)
}
```

Who answers:
- **Live:** views call `stage.answer(promptID, reply)`. For example, `DoorsView`'s button finds the pending
  `.choose` whose item is its own.
- **Headless:** the `WalkPolicy` takes the next walk answer when the prompt is posted (`onPrompt`) and schedules it
  on the virtual clock with the dwell rule (2.7).

Cancellation of the waiting task resumes the continuation with `CancellationError`. The prototype has this in
`Stage.ask`.

Holds and gestures report progress live through `item.progress`, observed by the scene views. In headless runs
the policy writes the same values at the answer's press times, so snapshots of a half-done burn exist.

### 3.4 Clocks: stage time, day time, pace

**Stage time** (`StageClock`, milliseconds since the stage began; the numbers the JS passes to `wait`):

```swift
public protocol StageClock: AnyObject {
    var now: StageMS { get }
    func sleep(until t: StageMS) async throws
    @discardableResult func schedule(at t: StageMS, _ fire: @escaping () -> Void) -> TimerID
    func cancel(_ id: TimerID)
    var ledger: Ledger { get }
}
public final class Ledger { public var live = 0; public var blocked = 0; public var quiet: Bool { live == blocked } }
public final class LiveClock: StageClock { public init(pace: Pace); public func pause(); public func resume(); public var pace: Pace }
public final class VirtualClock: StageClock { public init(); public func advance() -> Bool }
public struct Pace: Sendable, Equatable { public var factor: Double; public var holdsAreTaps: Bool
    public static let normal = Pace(factor: 1, holdsAreTaps: false)
    public static let reduced = Pace(factor: 0.5, holdsAreTaps: false)     // Reduce Motion: waits and fades
    public static let fast = Pace(factor: 0.12, holdsAreTaps: true) }     // DEBUG launch argument -fast
```

**`LiveClock`**:
- One timer heap and one driver task. It sleeps in real time until the next wake, `(t - now) x factor`.
- `pause()` stops stage time while the app is inactive. It is resumed on `.active`.
- So waits, the 16 s reading deadline and every timestamped animation resume where they stopped. Nothing is
  removed mid-fade, and the reading is not given up while the phone was locked.

**`VirtualClock`**:
- The prototype's version: sleepers and timers in one map; `advance()` wakes the earliest.
- `WalkRunner` advances only when `ledger.quiet`. The quiet rule is "every tracked task is parked on the clock, a
  prompt or a race". Every waker decrements `blocked` at the moment it resumes a task. That is what makes concurrent
  runs deterministic (proven: race at 5200, 21000 and 21200 ms).
- Real I/O (a live server) keeps `live > blocked`, so virtual time stops until the response arrives.

**Day time** (`DayClock`, the wall-clock date the rules see; JS `new Date()`):

```swift
public protocol DayClock: AnyObject { func now() -> Date; var zone: TimeZone { get } }
public final class SystemDayClock: DayClock                        // Date(), TimeZone.current
public final class ShiftedDayClock: DayClock { var offsetDays: Int } // DEBUG time travel only (#if DEBUG)
public final class WalkDayClock: DayClock { init(start: Date, zone: TimeZone, stage: StageClock) } // start + stage ms
```

- Rules take `Date` and `TimeZone` explicitly: `civilOf(_ d: Date, in zone: TimeZone) -> DayKey`. They never use
  `Calendar.current`.
- The civil night is the local Gregorian date of (instant - 4 h), in absolute time. Across DST the boundary lands
  at 05:00 or 03:00, as the web.
- Pace never touches day time. The network deadline is in stage time, so it pauses with the stage.

### 3.5 The concurrency the JS really has

There are only a few places:
- `turnAndRead`: `asked` runs while `turnSky` plays, then races a 16 s deadline;
- the callback act: the hold races `lights.done`;
- `Promise.all` of vanish;
- `boot`'s fire-and-forget `api.profile`;
- `api.event`.

Rules:
1. Scripts are single tasks.
2. `Promise.all` of fades becomes the variadic `vanish`.
3. A real concurrent request becomes `stage.spawn { try await api.reading(...) }` with
   `value(of:within:)`. Spawned tasks are counted in the ledger.
4. Fire-and-forget calls (`event`, `profile`) go through `Flow.background { }`. That is counted too, and also
   records the call in the transcript at the moment of calling, as the JS logs at fetch time.
5. No `async let`, `TaskGroup` or `Task {}` in scripts. The lint enforces this for `Scripts/`. Untracked tasks would
   break virtual-time determinism.

### 3.6 Who owns state

| Owner | Holds | Lifetime |
|---|---|---|
| `AppModel` (StillburnKit, `@Observable`) | the services (API, PhoneStore, TokenStore, Purchases, DayClock, Haptics, Links, Share, Storefront), the current `Stage`, the run `Task`, scene phase, the privacy cover | the process |
| `Flow` (StillburnFlow) | per-run deps (`stage`, `api`, `phone`, `day`, `purchases`, ...), `me` (the api.js cache), `flags` (fast, reset, invite, DEBUG switches), sheet guards (`openSheet`, `showing`) | one boot run |
| Script locals | her told words, probe answers, the plan, the reading under construction, gift words | one function call; gone when the task ends or is cancelled |
| `PhoneStore` | `stillburn.v1` (section 4) | on disk |
| The server | account, consent, wallet, lamps | remote |

JS module-level state maps to these:
- `current` in ui.js -> `Stage.screens`;
- `me` in api.js -> `Flow.me`;
- `openSheet` in keeping.js and `showing` in mark.js -> `Flow`.

`Flow` methods are `extension Flow` per JS file. Inside them, `say`, `tap`, `wait`, `screen`, `vanish` and the rest
are forwarding methods to `stage`, so a ported line reads like the JS line.

### 3.7 What a port looks like

From the prototype (`proto-script/swift/Sources/Flow/Asking.swift`); its transcript equals the web's:

```js
export async function shadows(door) {                          // web/js/asking.js
  const el = await screen('top');
  el.append(h('div.meta', {}, DOOR_NAMES[door]));
  const v = say(el, ASK.shadow, { cls: 'voice small' });
  const list = h('div.cards.fade');
  const btns = SHADOWS[door].map((s) => { const b = h('button.card', {}, s.label); list.append(b); return [b, s.key]; });
  el.append(list);
  await v.done;
  list.classList.add('on');
  const key = await choose(btns);
  ...
```

```swift
// js: asking.js#shadows 9c04e1d7
func shadows(_ door: Door) async throws -> ShadowKey {
    let el = try await screen(.top)
    add(el.main, .meta(DOOR_NAMES[door]!, red: false))
    let v = say(el.main, ASK.shadow, style: .small)
    let list = add(el.main, .cards(SHADOWS[door]!.map { Card(key: $0.key, label: $0.label) }))
    try await v.done
    set(list, .on)
    let key = try await choose(SHADOWS[door]!.indices.map { (list.button($0), SHADOWS[door]![$0].key) })
    ...
```

### 3.8 Boot and resume

`boot()` is the port of main.js `boot`. It runs on every launch and is the only resume mechanism. There are no
saved "positions". Like the web, the phone file says where she is:

| `stillburn.v1` on launch | Where the run starts | Notes |
|---|---|---|
| empty | arrival | |
| `warm`, no `chart` | arrival again (the web re-collects warm) | killed between take and birth |
| `chart`, no `invited` | `inviteGuardian` | |
| `invited`, no `lamp` | `askAndRead` -> doors | her words in flight are lost by design; they were never stored |
| `lamp`, same civil night | `nightly` -> `resting` (park) | |
| `lamp`, later night | `nightly`: opener, ask, tend, ... | |
| `lamp.night >= 7` | `seventh`, `returnVow` or `letGo` | |
| `lamp.id == nil` | as above, plus the outbox retries `lightLamp` | native `pending-lamp` |

**Pending lamp.** This covers a kill between the server lighting the lamp and the phone saving it.
- `firstLamp` saves `{ id: nil, night: 1, ... reading }` before calling `api.lamp`, then fills in `id`.
- On relaunch, a nil id goes to the outbox.
- A `409 lit` is resolved by adopting the lit lamp from `/api/me` whose `sealedDay` matches. A lamp she has paid for
  is never lost.

**Kill points.** Every `await` in a script is a potential kill point. `KillTests` (7.4) kills at each prompt of
each walk, relaunches with the same phone file, server state and day, and checks the invariants.

### 3.9 Foreground, background, cancellation, errors, sheets

**Scene phase** (`AppModel.onScenePhase`):
- `.inactive`: show the privacy cover (plain ground; the app switcher never shows her words, E3); pause the
  `LiveClock`.
- `.background`: the system cancels the touch; `@GestureState` resets. A non-accumulating hold restarts at 0 (the
  web's `pointercancel`), an accumulating one keeps its progress, a breath counts as released. The script is **not**
  cancelled.
- `.active`: resume the clock; flush the outbox and resend unfinished transactions (5.5); `refreshDay()`: if the civil
  night changed while the script was parked in `resting` or `sanctuary`, restart (a lamp left open overnight moves to
  the next night). Mid-reading or mid-telling she simply continues. A timer at the next 04:00 does the same while the
  app is active and parked.

**Cancellation** happens only on restart (new night, Erase, DEBUG travel, reset). `AppModel.restart()` cancels the
run task, awaits it (every prompt and sleep throws `CancellationError`), clears the stage, builds a new `Flow`, and
calls `boot()`. Scripts never catch `CancellationError`; the lint bans bare `catch {}` in `Scripts/`.

**Errors**: anything else escaping `boot()` shows `screen(.err)` with "Something went quiet. Come back in a moment.";
a tap or the next foreground restarts (`err-retry`).

**Sheets**: the corner entry opens independently of the waiting script, as `keepingEntry` does. `Flow.openKeeping()`
runs as a ledger-tracked child task that drives `stage.sheet` with prompts tagged `.sheet`, while the main script
stays suspended. Erase everything = `deleteAccount`, `phone.clear()`, `tokenStore.clear()`, "It is all erased.",
then `AppModel.restart()` (the web reloads). `showMark` from `resting` works the same way, with its `showing` guard.

### 3.10 DEBUG time travel and fast mode

`#if DEBUG` only; compiled out of Release (E8, guideline 2.5.19).
- `DebugPanel` (three-finger triple tap, or launch argument `-debugPanel`): "+1 night at this time", "+1 night at
  21:30", "to 03:59 / 04:01", "+7 nights", "reset phone", "Fast on/off", "Reduce Motion pace". Each change sets
  `ShiftedDayClock.offsetDays` and/or the pace, then `AppModel.restart()`.
- Against a real server: lighting accepts +-2 days and restate +-1 day, so travel forward only while a lamp burns
  (enough for tend and close). Lighting after travel needs S13, a dev-only window switch the server refuses with
  `COOKIE_SECURE=1`. The panel shows the server's refusal instead of hiding it.
- Launch arguments: `-fast` (`Pace.fast`, holds are taps), `-reset` (the web's `?reset`), `-walk <name>` (a walk's
  answers played live, for demos and later UI tests).

-----------------------------------------------------------------------------------------------------------------------

## 4. Phone storage

**`PhoneState`** (`Store/PhoneState.swift`, spine) keeps the web's JSON keys, so either platform could read the file:

```swift
public struct PhoneState: Codable, Equatable, Sendable {
    public var v: Int = 1
    public var warm: Warm?            // { bucket, ms, object, first, switched }
    public var chart: Chart?          // { birth: DayKey, natal: Int, guardian: GuardianKey }
    public var invited: Bool?
    public var lamp: StoredLamp?      // { id: String?, night, lastDay, lastAt (epoch ms), vow: "yes"|"no"?, reading }
    public var past: [PastLamp]?      // [{ day, outcome }]
}
public struct StoredReading: Codable, Equatable, Sendable { /* compose()'s fields + plan, matter, mark{label, day};
    no `text`: her told words are not part of it, as on the web */ }
public protocol PhoneStore: AnyObject { func get() -> PhoneState; func set(_ patch: (inout PhoneState) -> Void); func clear() }
```

- `FilePhoneStore`: `Application Support/Stillburn/phone.json`, `Data.write(options: [.atomic, .completeFileProtection])`,
  `isExcludedFromBackup = true`, cached in memory. `MemoryPhoneStore` for tests.
- Writes happen exactly where the web writes: `warm` (main.js:83), `chart` (:86), `invited` (:92), `lamp` (lamp.js:42,
  :154, :263, :369), `past` (archive), plus `pending-lamp`. Each logs `store <keys>` to the transcript.
- An unreadable file reads as empty (as `local.get` with bad JSON) and is overwritten on the next `set`.
- Versioning: `v` starts at 1; `PhoneStateMigrations.migrate(_:)` runs on load when `v` is lower. A higher `v` (a
  downgrade) reads as empty and is never written over. Unknown keys are ignored.

**Never stored** (script locals only): her told words, the probe answer, "say it your way" text before it is sealed
(the sealed `line` is stored, as on the web), their birth date (`theirStar` keeps only the mansion), the night's gift
words, the mark PNG (rendered on demand).

**Never leaves the phone**, enforced by tests (7.7): the birth date (`/api/profile` gets only `mansion` and
`guardian`; `ProfileRequest` has exactly those keys); gift words; `warm` details (events carry only enumerated
bucket and object); anything before AI consent (`restate` and `reading` run only when `aiAllowed`).

**Elsewhere on the phone**:
- the token: `TokenStore`, D3 default (a), a file `Application Support/Stillburn/session` with complete protection,
  excluded from backup; (b) the Keychain with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` sits behind the same
  protocol, so the decision is one line;
- the outbox: `outbox.json`, same attributes; pending `tend`, `close`, `lightLamp`, `profile`; no free text;
- nothing sensitive in `UserDefaults`; no `@AppStorage` or `@SceneStorage` for her words (E3);
- `OSLog` with `.private`; never her text, the birth date or the token (E4).

-----------------------------------------------------------------------------------------------------------------------

## 5. Server and store

### 5.1 The API client

`StillburnWire` uses the wire types and names of `swift/StillburnAPIContract.swift` (580 lines, checked against the
real handler):

```swift
public protocol StillburnAPI: AnyObject {
    func health() async throws -> HealthResponse
    func join(invite: String?) async throws -> SessionResponse          // invite nil once S2 exists
    func me() async throws -> MeResponse?                               // nil on any HTTP error, throws on network (as api.js)
    func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse
    func setProfile(_ r: ProfileRequest) async throws
    func restate(_ r: RestateRequest) async throws -> RestateResult
    func reading(_ r: ReadingRequest) async throws -> ReadingResult
    func lightLamp(_ r: LampRequest) async throws -> LampLitResponse
    func tend(_ r: TendRequest) async throws -> TendResult
    func close(_ r: CloseRequest) async throws -> CloseResponse
    func verifyPurchase(_ signedTransaction: String) async throws -> VerifyResponse
    func record(_ e: FunnelEvent)                                       // never throws, never blocks
    func deleteAccount() async throws                                   // 401 counts as done
    func logout() async throws
    #if DEBUG
    func giftLamp() async throws -> GiftResponse
    #endif
}
```

`HTTPStillburnAPI(base: <API_BASE_URL>, tokens: TokenStore)`:
- an ephemeral `URLSession` (no cookie store, no URL cache, E2); `Authorization: Bearer <token>`; `Content-Type:
  application/json` on every POST (else 415); no `Origin` (else 403); `X-Stillburn-Client: ios/<build>` once S14
  exists;
- the token from `SessionToken.from(HTTPURLResponse)` (`Set-Cookie` on the 201), or proposed by the app with S3
  (32 random bytes, base64url);
- `{error, reason?}` -> `ServerError` (the contract's cases, `auth` ... `purchasesOff`, `unexpected`); `URLError` ->
  `APIFailure.offline`; decoding -> `APIFailure.decoding`;
- request timeout 20 s, above the server's 15 s model timeout; the 16 s reading deadline is the script's, in stage
  time;
- no retry inside the client: the scripts decide, as on the web; the outbox (5.4) is the only retrier.

`RequestLog` (DEBUG and tests) records method, path, header names and the canonical body for `TapeAPI` and live
tests; never header values.

### 5.2 Account bootstrap on iOS

- **Today's server:** a session needs an invitation.
  - DEBUG and TestFlight builds keep the ported `gate()`: code input, `GATE.wrong` or `GATE.busy` for 429.
  - A dev invitation comes from `npm run invite` on the local server.
- **Target (D2 default (a), with S2 and S3):** `SessionBootstrap.ensure()` runs before `boot()`'s first `api.me()`.
  - With no token, or `me` answering 401, it creates the account silently: `POST /api/session` with the proposed
    bearer token and no body.
  - This is retry-safe, because the token is the identity.
  - The app opens straight into arrival (14a: no sign-in).
- **Offline at first launch:** the opening runs anyway; it needs no server.
  - `AppModel` keeps retrying `ensure()` with backoff and refreshes `flow.me` when it succeeds.
  - Scripts read `flow.me` at each use, as the JS reads its cache.
- **Profile resend:** at each launch, if `me.user.mansion == nil` and the phone has a chart, call `setProfile` again
  (the fire-and-forget at main.js:87 may have been lost).
- **Notice version (S1):** AI counts as off when `me.ai.version != AI_NOTICE.version` (the bundled copy). App
  Store lag can never send her words under a notice she was not shown.

### 5.3 How each call's failure behaves in the scripts

| Call | Script | On failure |
|---|---|---|
| `me` | boot | null (gate today, bootstrap later); a network error is the same as null |
| `answerNotice` | `notice` | returns false: AI stays off for this matter |
| `setProfile` | boot (background) | ignored; resent next launch |
| `restate` | `confirm` | `RESTATE_FALLBACK[block]` with `source: template`; floor W1800 from the call's start |
| `reading` | `turnAndRead` | late (16 s) or any error -> offline composition (`blockFor`, `chooseRemedy`) |
| `lightLamp` | `firstLamp` | `402` -> paywall then retry (native); `409 lit` -> adopt (native); other -> `id = nil`, kept on the phone, outbox |
| `tend` | `tend` | local `night + 1`; outbox; `.already` -> the server's night; `.done` -> treated as night 7 |
| `close` | `closeLamp` | outbox; `notYet` -> logged, dropped (should not happen once the close waits behind its tends) |
| `verifyPurchase` | `shop`, `lampFor` | the finish table (5.5) |
| `record` | everywhere | swallowed |
| `deleteAccount` | `forgetView` | `KEEPING.forgetFailed`; nothing erased locally |

### 5.4 Offline, the outbox, retries

**`Outbox`** (`Store/Outbox.swift`): ordered records `{ kind: tend|close|lightLamp|profile, body, firstTried }`.

Flushed:
- at launch, after `ensure()`;
- on `.active`;
- after any successful call.

Each record is retried with backoff (30 s, 2 m, 10 m, then each launch). A record is dropped:
- on a definitive answer: 2xx, `already`, `lampNotFound`, `notYet` (logged);
- after 14 days (the server lapses the lamp anyway).

**Ordering.** `lightLamp` comes before the `tend`s of the same lamp. A `close` waits behind the lamp's queued `tend`s,
because the server closes a lamp only after its seventh tend (amended 2026-12-10; it used to cancel them).

**Why the web does not need this:** a tab is rarely killed between two awaits; an app is.

Tend and close are idempotent by `day` and `outcome`. A duplicated `lightLamp` is caught by the adopt rule.

**D5 (b).** With `me == nil`, `lampFor()` lets the **first** lamp start offline (the web's behaviour). For a later
lamp it shows the `offline-gate` screen, "This needs the connection." (D8 copy), with a retry.

### 5.5 StoreKit 2

```swift
// Services.swift (spine)
public protocol Purchases: AnyObject {
    func offers() async throws -> [PackOffer]                                 // displayPrice from StoreKit, never hard-coded
    func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome       // .purchased(jws, txID) | .pending | .cancelled
    func unfinished() async -> [SignedPurchase]                               // Transaction.unfinished
    func updates() -> AsyncStream<SignedPurchase>                             // Transaction.updates
    func finish(_ txID: UInt64) async
}
```

- `StoreKitPurchases` (`#if canImport(StoreKit)`; StoreKit 2 exists on macOS 14, so it type-checks here): consumables
  `stillburn.lamp.one` (1) and `stillburn.lamp.three` (3); `product.purchase(options: [.appAccountToken(...)])` with
  `me.appAccountToken`; `jwsRepresentation` to `/api/iap/verify`.
- `FakePurchases` (TestSupport) is driven by walk answers (`{"buy": {"product": "one", "outcome": "purchased"}}`); the
  tape holds the server's verify answer, made with the stand-in CA in `server/test/helpers/apple.js`.
- Purchases happen in `shop` (after a returned vow), in `lampFor`'s paywall (balance < 1; "Not now" -> sanctuary),
  and on the Lamps page if D4 picks (a).
- `AppModel` owns the `updates()` listener and the resend of `unfinished()` at launch and on foreground. Each
  transaction goes through `verifyPurchase`, then:

| Server answer | finish()? | Then |
|---|---|---|
| 200 counted or already counted | yes | refresh `me.wallet` |
| 400 purchase (not ours, not this app) | yes | log |
| 409 owned (another account) | yes | log; see open questions |
| 403 account (bought under an erased account) | **no** (E6) | keep; needs the server change in map-requirements' appendix |
| 503 purchases off, 5xx, offline | no | retry later |
| 401 | no | bootstrap, then retry |

The contract map and map-requirements disagree on 400 and 403; the table follows map-requirements (E6) (9, Q5).
Ask to Buy (pending) shows a quiet note (D8 copy) and returns her where she was; the balance updates when `updates()`
delivers. Consumables need no restore button. The balance is the server's (1 free + bought - refunded + given -
used); the app never computes it.

### 5.6 Notifications, haptics, sharing, links

- **Notifications: none in 1.0** (D23 default). No `UNUserNotificationCenter`, no entitlement, no prompt.
  `EveningReminder` is deleted.
- **Haptics.** `protocol Haptics { func play(_ k: HapticKind) }` with kinds `.stamp`, `.flare`, `.tick`, `.lit`.
  - The default is `SilentHaptics` until the user decides.
  - Conflict: D26's defaults vs map-look 7.8, "off unless agreed". It sits behind one switch in `AppModel`.
  - The iOS version uses `UIImpactFeedbackGenerator` behind `#if os(iOS)`. Calls are placed where the JS flares.
- **Sharing the mark.**
  - The `keep` prompt shows a `ShareLink` with the 1080x1620 PNG from `MarkImage.render(...)`.
  - "Save Image" needs `NSPhotoLibraryAddUsageDescription`.
  - The reply is `kept(true/false)`, which feeds `event mark {saved}`.
- **Links** (E11): privacy, terms, health data, the crisis page, the help directory, Apple's refund page.
  - They open in Safari through `Links.open(URL)`, built from `<API_BASE_URL>` paths.
  - `tel:` for the help lines, first number of "Call x or y".

-----------------------------------------------------------------------------------------------------------------------

## 6. Visual layer

### 6.1 The root

`StillburnRoot` -> `StageView(stage:)`. The layers follow map-look 1.7, bottom to top:

1. `Ground`: the night `#0B0C0E` plus the radial gradient.
2. `Dust`: 46 motes, a `TimelineView(.animation)` + `Canvas`. Not drawn under Reduce Motion.
3. Screens: `ForEach(stage.screens)` -> `ScreenView`.
4. `FX`: one `Canvas` with `.blendMode(.plusLighter)`, reading `stage.fx` and frame-capped as the web (48 ms).
5. `Grain`: a tiled noise image at .06.
6. The sheet (Privacy & help, the mark again).
7. `PrivacyCover` when inactive.

### 6.2 Views are functions of stage time

- `StageTime` is the only time source for views.
  - Live: `TimelineView(.animation(minimumInterval: nil, paused: !stage.isMoving(at: now)))`, which supplies
    `stage.clock.now`.
  - Snapshots: `EnvironmentValues.fixedStageTime`, a hand-written `EnvironmentKey`; there is no `@Entry` without
    Xcode.
- Every opacity, blur and offset is computed from the item's timestamps:
  - sentence i: opacity and blur 7 -> 0 over 1200 x pace from `revealAt[i]`;
  - a fade-in on `.on`;
  - `vanish` from `fade.at` over `fade.ms`;
  - a screen in or out from `enteredAt` or `leftAt`.
  This makes every frame reproducible in a snapshot, and lets the clock pause cleanly.
- `stage.isMoving(at:)` is true while any transition window is open. When nothing moves, the timeline pauses and
  SwiftUI stops redrawing. Dust and particles have their own timelines.
- **Sentence reveal:** the layered-copies recipe (map-look 3.4). A `ZStack` of N copies of the whole paragraph; copy
  i colours sentence i and clears the rest. Each copy animates its own opacity and blur. It works on iOS 17.
- **`BalancedText`:** a one-child `Layout` that binary-searches the narrowest width keeping the same line count.

### 6.3 Screen families

Map-look 2. Paddings are relative to the top safe-area inset T and the viewport height (vh).

| Family | Kind | Layout |
|---|---|---|
| default column | `.centred` | centred column, T+28, max width 460 |
| from the top | `.top` | top-aligned, T+9vh |
| scroll | `.scroll` + `.reading` / `.notice` | `ScrollView`, T+7vh; the reading's button listens only after the reveal |
| lamp room | `.night` | fixed regions: lamp, `slot` (talk) and `below`; T+5vh; lifts for the keyboard (map-look 7.5) |
| plate | `.plate` | the guardian image fills the screen; haze, eyes and zoom; T+4vh |
| help | `.help` | crisis and help lines; no network needed |
| sheets | `stage.sheet` | T+7vh, scrolls |
| err | `.err` | the one line |

`Metrics.swift` carries the clamp table for widths 375-440, and "compact" for heights of 700 or less.

### 6.4 Content views and scenes

| Content | View (owner) | Technique |
|---|---|---|
| voice, meta, note, hint, title, anchor, matter, bigDate, caption | `SayView`, `Text` styles (E) | time-driven fades; `HintView` fades in over 1 s, then breathes (map-look 7.4) |
| buttons, field, dates, notice, helpLines, links, packs | `Buttons`, `Fields`, `DateWheels`, `NoticeView`, `HelpView` (E) | native controls in the house style; fields lift for the keyboard; `.privacySensitive()` on her words |
| doors, cards, objects | `Doors`, `Cards`, `Objects` (E) | lit door spill, open, chosen dims to .12; cards hide others; objects bob (off under Reduce Motion) |
| orb | `Scenes/Orb` (F) | breath growth `1+3.4(1-e^(-t/3.4))`, halo, settle to 1.5 |
| lamp, seal, hexagram | `LampView`, `Seal`, `Hexagram` (F) | pre-rendered seal rings; the stamp; night dots |
| ring | `SkyRing` (F) | `Canvas`, 27 stars, R 148 of 400; drag velocity from the last 120 ms; spin with turns `1+min(3,|v|*1.2)` over `min(5600, 2600+|delta|*1.6)` ms (600 under Reduce Motion), ease `1-(1-k)^4` |
| plate | `Plate` (F) | `Canvas` haze with `.destinationOut` brush; `HazeGrid` coverage; eyes open within 64 pt; zoom 2.8 about the face |
| readingPart | `ReadingView` (E) | parts 250 or 650 ms apart; draw the two rules (map-look 7.4 recommendation) |
| paper, knot, lights | `Scenes/Acts/*` (F) | burn: embers every 45 ms while held; untie: the knot drawn by progress; send-off: drag past -70, snap back animated; callback: 70 scattered lights pulled home |
| mark | `MarkCanvas`, `MarkImage` (F) | the trace model; drawMark constants; 1080x1620 PNG via `ImageRenderer` |
| giftWords | `GiftWords` (F) | wrap 24; dissolve 220 ms apart, 1900 ms each, via `TextSampler` |
| fx | `FX/Particles` (F) | flare, embers, dissolveToPoint, scattered per map-look 4.5; seeded RNG in tests |

Gestures:
- Holds: `DragGesture(minimumDistance: 0)` + `@GestureState`. `HoldTracker` (pure) measures real time and is
  unscaled by pace, as the web. `Pace.fast` finishes on press.
- Drags (ring, send-off) and traces (mark) feed pure models (`RingDrag`, `TraceModel`). Those models are the
  tested parts; the views are thin.

### 6.5 Accessibility, Dynamic Type, motion, contrast

**VoiceOver:**
- A line's accessibility label is its full text from the start. Hidden sentences take their place, as on the web.
- The hint is the accessibility hint of the screen's tap area.
- Ring labels are hidden (map-look 7.4).
- Every gesture prompt has a named accessibility action that answers it:

| Prompt | Action | Answer |
|---|---|---|
| hold | "Hold" | completes |
| wipe | "Clear the haze" | |
| eyes | "Open the eyes" | |
| ring | "Turn the sky" | velocity 0.6, the web's small-velocity default |
| trace | "Trace the mark" | |
| swipe | "Send it off" | |
| gather | "Call them home" | |
| burn | "Burn it" | the old `burnWithoutHolding` |

Which breath bucket the breath action gives is a product question (9).

**Dynamic Type.**
- Fixed sizes (`Font.custom(_, fixedSize:)`) per map-look 7.2 until decided.
- Bold Text is honoured (Cormorant Medium, Inter Medium).

**Reduce Motion.** Read live from `accessibilityReduceMotion`. On a change, `LiveClock.pace = .reduced`. It then:
- halves waits **and** fades (`fades-paced`);
- stops the loops (bob, pulse, flicker, door breathing, hint breathing);
- turns dust off;
- makes the ring spin take 600 ms.
The glint, and going further than the web, are open questions.

**Increase Contrast.** Faint (.40) is drawn as dim (.66), and the hint stops breathing (map-look 7.1). This is the
default-preserving middle way; raising contrast everywhere needs the user.

-----------------------------------------------------------------------------------------------------------------------

## 7. Testing on this Mac without Xcode

### 7.1 Commands

`ios/test.sh [--walks] [--snapshots <dir>] [--live] [<swift test args>]`:

```sh
export DEVELOPER_DIR=/Library/Developer/CommandLineTools        # until the Xcode license is accepted
export SDKROOT=$DEVELOPER_DIR/SDKs/MacOSX26.5.sdk               # the 27.2 SDK lacks the @State plugin
node ios/tools/sync.mjs --check                                  # words, fixtures, script map, goldens (2.8)
node ios/tools/lint.mjs ios/StillburnKit                         # 7.7
[ --walks ] && node ios/tools/walk/run.mjs . --all --out ios/StillburnKit/Tests/StillburnFlowTests/Walks/golden
cd ios/StillburnKit && swift test <CLT Testing flags from the brief>
[ --snapshots ] && swift run StillburnSnapshots --out <dir> --sizes pro,se
[ --live ] && ios/tools/local-server.sh -- swift run StillburnWalk --all --server <LOCAL_URL>
```

### 7.2 Unit and parity

- `StillburnRulesTests`: every fixture (2.3), the JSString and JSNumber helpers, and the words checks.
- `StillburnWireTests`: decode the 54 contract fixtures; error mapping per status; token parsing; request headers
  (no Origin, content type, bearer).
- `StillburnKitTests`, the pure models:
  - `RingDrag` velocity and angle;
  - `HazeGrid` coverage reaching .55;
  - `TraceModel` against map-flow-back's `mark-edge.mjs` vectors;
  - `HoldTracker` accumulate and reset;
  - `Pace` scaling;
  - `MarkImage` 1080x1620 and a stable hash for the golden mark (birth 1994-03-02, sealed 2026-12-10);
  - `LayoutTests`: `BalancedText` widths.

### 7.3 Headless end-to-end: the walk catalogue

Every walk runs in both runners (web golden vs Swift); nights run as `advance` launches.

| Walk | Covers |
|---|---|
| F01 | first run, AI off, the guessed door; plus 16 short walks (4 doors x 4 shadows) ending at `tell` |
| F02 / F03 | AI on, notice agreed, model line accepted first time / notice "Keep": local path, zero restate or reading calls |
| F04 | probe (needMore) -> option -> line -> yes; and "None of these" |
| F05 / F06 | two rejections -> say it your way / template source rejected once -> say it your way |
| F07 / F08 | crisis caught locally -> crisis -> "I'm safe" -> doors / crisis from `restate`, and from `reading` |
| F09 | each local `DeclineKind`; declined by the server |
| F10 / F11 / F12 | route when (each `Act`) / route between, given and "I don't" -> knot / occasion in 0..30 days |
| F13 | F13a: reading after 17 s, still inside the 16 s wait counted from the end of the turn -> the model's reading (the late path is ClockTests' reading race); F13b: reading 500 -> offline |
| F14 | balance 0: the doors note, `lampFor` paywall -> buy; Not now -> sanctuary -> Bring something |
| F15 / F16 | the gate (today's server): wrong code, 429, right code / birth under 18 by days (native) |
| F17 / F18 | each remedy act / the mark traced, kept or not; Light the lamp vs Back to the lamp |
| F19 | the corner sheet mid-flow: Stop AI, read the notice, help lines, Erase everything -> fresh start |
| N01 / N02 | same-night relaunch -> resting / night 2: worse -> clearAgain -> give to the lamp -> tend -> rest |
| N03 / N04 / N05 | earlier and later openers, better and same, "Not tonight" / missed nights / crisis words given to the lamp |
| N06 | night 7 with the act tonight (route when) -> tellMe |
| N07 / N08 / N09 / N10 | vow yes -> returnVow -> shop -> buy or later -> sanctuary / vow no -> letGo / "Not yet" -> tied / 8th day, vow undecided |
| N11 / N12 / N13 / N14 | still lot / DST between nights in New York, and 03:30 opening the night before / lapsed on the server / `lightLamp` fails -> `id nil` -> outbox -> adopt |
| N-golden | the golden matter of map-flow-back section 8 (birth 1994-03-02 -> natal 15, amitabha; sealed 2026-12-10, love/left; lot 34; untie) over all seven nights; its nights table must equal map-flow-back's |

### 7.4 Kill and resume (Swift only)

`KillTests.everyPromptOfEveryWalk` runs each walk to its k-th prompt for every k. It then:
1. cancels the run (`ScriptedRun.kill`, proven in the prototype);
2. relaunches with the same `MemoryPhoneStore`, server state (`FakeServer`) and day;
3. continues with the remaining answers where they apply, or with a resume policy.

It asserts:
- no crash, and no prompt left dangling;
- the relaunch starts where the 3.8 table says;
- `PhoneState` never contains walk sentinel strings (her words, gift words, their birthday);
- server and phone agree after the outbox flushes (lamp id, night, status);
- the wallet is never charged twice for one lamp.

`FakeServer` is a behavioural model of the server's rules (wallet, lamps, windows, limits). It is checked against
every tape by `FakeServerTests.matchesTapes`, so it cannot drift silently.

### 7.5 The real local server

`ios/tools/local-server.sh` starts `server/` with:
- a temp `DB_PATH`;
- the model off;
- `PREVIEW_FREE_LAMPS=1`;
- the test Apple root from `server/test/helpers` (`APPLE_ROOT_CA_PATH` set to a temp copy);
- a free port.

It prints `<LOCAL_URL>` and an invite code, and stops on exit.

- `StillburnWireTests.LiveServerTests`, gated by `STILLBURN_LIVE=1`:
  - session from Set-Cookie;
  - `me`, consent, profile, restate (template), reading, lamp;
  - tend, close (after travel within the windows);
  - verify with a stand-in signed transaction;
  - delete.
- `swift run StillburnWalk --walk F02 --server <LOCAL_URL>`:
  - runs a walk with the real HTTP client and virtual stage time;
  - compares the transcript with the web golden, excluding `api` lines whose bodies the model changes;
  - nights beyond +-2 days need S13.

### 7.6 Snapshots and contact sheets

`swift run StillburnSnapshots --out <dir>`:
- runs every walk with `WalkRunner`;
- at each prompt, at the moment of answering, and at named checkpoints (mid-burn 0.5, mid-spin, the mark half
  traced), it renders `StageView` with `fixedStageTime` via `ImageRenderer` at scale 3;
- sizes: Pro 402x874 with insets T62 B34, and SE 375x667 with T20 B0;
- files: `<walk>/<nn>-<ask>-<size>.png`.

Then it writes:
- `<walk>/sheet-<size>.png`: a contact sheet, 6 columns, with the prompt and time under each frame (CoreGraphics);
- `pairs/<ref>.png`: side by side with the 68 web reference renders in `ref/` (map-look naming, e.g. `02-arrival`),
  for the eye. There is no pixel diff: fonts render differently.

Checks done on snapshots, beyond the eye: no text item laid out wider than its column, and no fixed region
overflowing the screen. Views report this through a preference read by the renderer.

### 7.7 Mechanical checks

- **Every staged string, across all walks** (`StringChecks`, inside `WalkTests`):
  - no Han, kana or CJK punctuation (U+2E80-9FFF, U+F900-FAFF, U+3000-303F, U+20000 up); Devanagari only inside
    `bija` and `deva` content;
  - no zodiac animal word (Rat, Ox, Tiger, Rabbit, Hare, Dragon, Snake, Horse, Goat, Sheep, Ram, Monkey, Rooster,
    Dog, Pig, Boar, and plurals), except the copy's set phrases in one user-owned allowlist ("Two tigers, one bowl",
    "the other tiger", "The Tiger's Tail", "The Ram at the Fence");
  - no tone-marked pinyin vowels; no IAST outside `deva` and `bija`; no unfilled `[LLM_PROVIDER_NAME]`.
- **Privacy, over every tape and every request the Swift client builds**: `ProfileRequest` encodes exactly
  `{mansion, guardian}`; no body contains the walk's birth date in any format (YYYY-MM-DD, "March 2", "1994"), their
  birthday or the gift sentinel; with consent off, zero `restate` and `reading` requests; event props match
  `^[a-z0-9_-]{1,24}$`.
- **Static lint** (`ios/tools/lint.mjs`, from check-screens.py): Han anywhere in Swift sources; zodiac identifiers
  (`zodiac`, `signsLabel`, `branch` in UI strings); `Font.system(` outside the debug panel; hex colours outside
  `Palette.swift`; faint text below the palette levels unless marked `// checker: <why>`; in `Scripts/`: `Task {`,
  `async let`, `withTaskGroup`, `DispatchQueue`, `Date()`, `Calendar.current`, `print(`, bare `catch {}`; secrets:
  IP literals, URLs other than `<API_BASE_URL>`, Apple and `tel:`, key-shaped strings; `NativeWords` without a
  decision id.

### 7.8 What must wait for Xcode (license accepted plus an iOS simulator runtime)

- the app target build for iOS (`ios/App`, the `.xcodeproj`), and code under `#if os(iOS)`;
- real gestures and their feel (hold timing, the ring's flick, haze wiping speed), keyboard avoidance in the lamp
  room and when telling, the share sheet and Save Image;
- VoiceOver order and actions, Dynamic Type and Bold Text in place, Increase Contrast;
- StoreKit in the sandbox or with `Stillburn.storekit`, Ask to Buy, refunds;
- haptics, the launch screen, the app icon pipeline (`make-icon.sh`), portrait lock, the status bar;
- performance: particle canvases and the per-frame timeline at 120 Hz, memory with the plates;
- privacy manifest validation, App Store Connect upload, TestFlight.

Until then, the `-walk <name>` launch argument and the snapshot catalog are the closest substitutes.

-----------------------------------------------------------------------------------------------------------------------

## 8. Work split

Six streams, each a sub-session with its own files. The spine comes first and is owned by the lead.

### 8.1 The spine (lead, first commit, 1-2 days)

Everything **bold** in 1.2, with the signatures of 3.1-3.4, 4 and 5.1:
1. `Package.swift` with every target compiling (one placeholder file each).
2. `StillburnWire/Contract.swift` (the contract file, copied as is) and `StillburnAPI.swift`.
3. `StillburnFlow/Stage/*`: `Stage`, `Screen`, `Item`, `Line`, `Region`, `Flag`; `Content` complete (3.1) with
   `signature`; `Ask` and `Reply` complete; `StageClock`, `LiveClock`, `VirtualClock`, `Ledger`, `Pace`, `Spawned`,
   `Transcript`; `FXQueue` with its request types (flare, embers, dissolve, scattered, knot, spin, zoom), logging only.
4. `Flow.swift` (context, forwarding primitives, `FlowFlags`, the `me` cache), `Services.swift` (`DayClock`,
   `Purchases`, `Haptics`, `Share`, `Links`, `Storefront`, `PhoneStore`), `PhoneState.swift`.
5. `StillburnTestSupport`: `ScriptedRun` (the prototype's, with `kill`), `Walk`, `WalkPolicy` (tap, choose, clicked,
   hold, text, dates; B and C add the bespoke asks), `TapeAPI`, minimal `FakeServer`, `FakePurchases`,
   `MemoryPhoneStore`, `WalkDayClock`, `StringChecks`.
6. `ios/tools/walk/`: the prototype shim grown with the loader hook, the in-process server and the tape.
7. `ios/tools/script-map.mjs`, `ios/tools/sync.mjs`, `ios/test.sh`, and a first `make-words.mjs` run so B and C can
   write `ASK.bring` on day one; `ios/StillburnKit/README.md` (how to run everything; no hosts).

Acceptance: `ios/test.sh` green on this Mac; the doors -> shadows walk (already proven) passes `WalkTests` through
`run.mjs` with a tape, and passes `KillTests`.

### 8.2 The streams

| Stream | Owns | Done when |
|---|---|---|
| **A. Rules and Words** | `Sources/StillburnRules/**`, `Tests/StillburnRulesTests/**`, `ios/tools/make-words.mjs`, `ios/tools/fixtures/**` | every fixture test green (1900-2100 calendar days, 2,461 safety rows, 1,028 bounds rows, 11 zones of civil nights); words generated with no `Any`; 33 copy functions ported; inline words checked; the lunar decision wired either way (2.4); `sync.mjs --check` green |
| **B. Front scripts** | `Scripts/{Main,Opening,Asking,Consent,Paywall,Help}.swift`, the front half of `Native.swift`, walks F01-F19 and goldens, the breath/take/dates/wipe/eyes/notice/field cases in `WalkPolicy` and `policy.mjs` | every F walk equals its web golden, or a reviewed iOS golden with a `DEVIATIONS.json` entry; no stale or missing script-map entries for its files; kill and privacy tests green; zero model calls without consent |
| **C. Back scripts** | `Scripts/{Reading,Clearing,Mark,Lamp,Keeping}.swift`, the back half of `Native.swift`, walks N01-N14 and N-golden, the ring/hold/trace/swipe/gather/keep/buy policy cases | every N walk and N-golden matches; the nights table equals map-flow-back section 8; shop, sanctuary and Erase work; pending-lamp and outbox resumes pass `KillTests` |
| **D. Platform and server** | `StillburnWire/{HTTPStillburnAPI,APIFailure,SessionToken,TokenStore,RequestLog}.swift`, `Store/{PhoneStore,Outbox}.swift`, `StillburnKit/Store/StoreKitPurchases.swift`, `Platform/*`, `Sources/StillburnWalk`, `Tests/StillburnWireTests`, `ios/tools/local-server.sh`, the full `FakeServer` | the 54 contract fixtures decode; live tests pass against the local server (session, consent, profile, restate, reading, lamp, tend, close, verify with the stand-in CA, delete); finish table and outbox ordering unit-tested; `FakeServer.matchesTapes`; backup exclusion checked (protection classes noted for Xcode) |
| **E. Look and app shell** | `StillburnKit/{App,Theme,Primitives}/**`, `Sources/StillburnSnapshots/**`, `ios/tools/lint.mjs`, `ios/App/**` | every `Content` case has a view (the compiler enforces it); each screen family within 2 pt of map-look's measured positions at both sizes (on the snapshot pairs); contact sheets for all walks; Reduce Motion, Increase Contrast and Bold Text rendered in snapshots; lint green; the debug panel works under `swift run` on macOS |
| **F. Scenes and effects** | `StillburnKit/{Scenes,FX,Models}/**`, `Resources/Art/**`, `Tests/StillburnKitTests/{RingDrag,HazeGrid,Trace,Hold,MarkImage}Tests.swift`, the `FXQueue` consumers | the pure models pass their vectors; each act has frames at progress 0, .5 and 1; the mark PNG matches the golden hash; particles deterministic with a seed; every gesture has its accessibility action |

B and C depend only on the spine; F depends on E's `StageView` and `StageTime`.

### 8.3 Integration order and rules

1. **Spine merged.** The streams start from it.
2. **A, D, E start at once. B and C start on the spine's stub rules.**
   - B and C goldens come from the web and do not depend on A.
   - Their Swift transcripts match only once A's words and rules are real. Until then they compare the script
     skeleton: the `screen`, `+ <head>`, `on`, `choose` and `tap` lines with text masked. `WalkTests` has a
     `--structure` mode for this.
3. **A lands.** B and C turn on full comparison.
4. **E lands its primitives.** F starts its scenes, and E's snapshots include F's views as they land.
5. **D's `HTTPStillburnAPI` lands.** Live walks run.
6. **Xcode becomes available.** The app shell is built, and the 7.8 list is worked through.

Rules for parallel work:
- Shared files are spine-owned: `Contents.swift`, `Asks.swift`, `Services.swift`, `PhoneState.swift`,
  `Contract.swift`. A stream needing a change asks the lead, who makes it in one commit that everyone rebases on.
- Goldens are regenerated only by `run.mjs`, never edited.
- `DEVIATIONS.json` entries need the lead's review.
- No stream edits `web/` or `server/`. A needed web or server change (S-items, the lunar table, D8 copy) goes to
  the lead as a written request.

-----------------------------------------------------------------------------------------------------------------------

## 9. Risks and open questions

### Risks

| Risk | Mitigation |
|---|---|
| The Node oracle grows hard to keep (fx swap, pointer policies, in-process server) | it runs unmodified web code, and only fx.js is swapped. If a script needs a DOM feature the shim lacks, the walk fails loudly at the call. Worst case: B and C fall back to hand-derived goldens for that walk, as the prototype's first test did |
| Timeline drift between script waits and view animations (the web runs CSS transitions on their own clock) | views are functions of stage time, so a fade and the wait that follows share one clock. Map-look's motion tables give the durations, and transcripts pin the waits |
| ICU lunar divergence (447 days) | decide option B (2.4); until then JSC fixtures, plus a test listing the known divergent days so a change is noticed |
| Swift 6 concurrency friction (non-Sendable values crossing isolation) | default MainActor isolation for Flow and Kit (verified); rules are nonisolated value types; `Line` and similar stage types are MainActor (a prototype error fixed this way) |
| `ImageRenderer` limits: blur, `plusLighter` and Canvas-in-TimelineView may render differently headless | snapshots use `fixedStageTime` (no TimelineView); effects get frame tests; anything that renders wrong headless goes on the 7.8 list, not faked |
| Golden churn on every copy edit (the user is testing and editing the web now) | regeneration is one command; text-masked structure mode keeps B and C moving during churn; a copy-only change regenerates words and goldens together and passes with no Swift edit |
| The required native deviations erode "the web is the oracle" | each has an id, a reason, a function and reviewed goldens; the parts of a walk before the first deviation still compare with the web |
| Hidden data leaks (her words in logs, tapes, caches) | ephemeral URLSession; transcripts in DEBUG only; tapes from the stub model only, normalised; privacy assertions over every tape; a lint for `print(` in Scripts and Wire |
| Tooling under an unaccepted Xcode license breaks everything that is not pointed at the CLT | `ios/test.sh` exports `DEVELOPER_DIR`; every sub-session brief says so |
| Sub-sessions stepping on shared files | the ownership in 8.2; the spine pre-declares every `Content` and `Ask` case from the JS inventory |

### Open questions for the lead or the user

1. **Lunar table**: option B (a shared table; a web change) or A (ICU; web and app disagree on 447 days)?
2. **D2/D3**: no-invite sessions with a client-proposed token (S2, S3), and the file vs the Keychain? Defaults: (a)
   and (a). S3 is needed for a retry-safe bootstrap.
3. **D4**: a Lamps page that sells (a) or only shows (b)? Decides whether purchases happen outside shop and paywall.
4. **D5**: confirm (b), the first lamp offline only; it needs `offline-gate` copy (D8).
5. **Finishing transactions**: the contract map and map-requirements differ on 400 `purchase` and 403 `account`; 5.5
   follows map-requirements (E6) and needs the server change listed there.
6. **Age**: copy for the under-18 stop screen, and whether the web's year list should also check to the day.
7. **Breath under VoiceOver**: which bucket the accessibility action gives, or another gesture.
8. **Haptics**: on (D26) or off unless agreed (map-look 7.8)?
9. **Dynamic Type**: fixed sizes as specified, or scale inside the layouts?
10. **Contrast**: keep the web's faint levels (a WCAG fail for small text) with the Increase Contrast fallback, or
    raise them?
11. **Reduce Motion beyond the web**: the eyes' glint, the paper's flight, the plate's zoom.
12. **iPad**: iPhone-only, or the centred 460 pt column?
13. **Doc 14's pending changes** (reading order, the menu, the timing sentence D6): land them in the web first, so the
    oracle carries them; the iOS port follows the web, never the doc directly.
14. **Stale docs** (`AGENTS.md`, `docs/v1-core-framework.md`, `docs/product-and-ui-spec.md`): sub-session briefs say
    to ignore them; update them, or add a pointer to this design?
15. **The license**: accepting the Xcode license and downloading an iOS simulator runtime are the user's actions.
    Until then everything here runs with `DEVELOPER_DIR` set to the Command Line Tools.

## Appendix: the prototype (in this folder)

`proto-script/swift/` (Package.swift; `Sources/Flow/{Clock,Stage,Asking,ScriptedRun}.swift`;
`Sources/StageUI/StageView.swift`; `Sources/proto-snap/main.swift`; `Tests/FlowTests/TranscriptTests.swift`),
`proto-script/js/{dom-shim.mjs, walk-asking.mjs, asking.transcript.txt}`, `proto-script/shots/*.png`. To rerun:
export `DEVELOPER_DIR` and `SDKROOT` as in 7.1, then `swift test` with the CLT Testing flags from the brief in
`proto-script/swift`, `swift run proto-snap ../shots`, and `node ../js/walk-asking.mjs <repo>`.