# Stillburn on iOS: design from the shared-core angle

Proposal for the lead, 2026-12-10. Angle: how the web's own modules (rules.js, copy.js, safety.js,
bounds.js, where.js, and the flow scripts) get into a native SwiftUI app and stay in step with it.

Reads with the maps in this folder: map-requirements.md (decisions D1-D28, E1-E16, server changes),
map-flow-front.md (ui.js primitives, screens S1-S25), map-flow-back.md (reading, nights, edge cases),
map-logic-words.md (exports, porting traps, fixture plan), map-server-contract.md (routes, wire types),
map-look.md (tokens, layouts, motion, assets). Repository paths are relative to the repo root (branch
move-star). The repository is public: this design and the code it describes carry no host, address,
key, model provider account or deploy detail. Placeholders: `<API_BASE_URL>`, `<WEB_BASE_URL>`.

---

## 0. The answer

### 0.1 Recommendation: generate the data, hand-port the verbs, keep JavaScriptCore as the judge

1. **Data is generated.** Every table, enum and static string in `web/js/{rules,copy,safety,bounds,where}.js`
   (the 685 strings of copy.js, the mansion, lot, shadow, remedy and kind tables, the crisis phrase
   lists, the decline rules' regex sources, the help lines, the zone tables) becomes committed Swift,
   written by `ios/tools/gen-core.mjs`, with a manifest of source hashes and a `--check` mode. A copy
   edit on the web is a one-command sync; a renamed or removed key is a generator failure or a Swift
   compile error at the use site, never a blank on her screen.
2. **Verbs are hand-ported.** About 35 functions of rules.js, the 33 copy functions, `normalised`,
   `flagsCrisis`, `declineOf`, `countryOf`, and the pure helpers inside the flow modules (`compose`,
   `actNight`, `markOf`, `markOfLamp`, `markFor`, the night router in `nightly`) are written in Swift
   by hand: about 1,100-1,300 lines. They keep the JS names (`Rules.skeleton`, `Words.tonightLine`,
   `Safety.flagsCrisis`) and each carries its source tag (`// web: rules.js skeleton`).
3. **JavaScriptCore judges, in tests only.** The web modules run in Apple's JavaScriptCore to make
   fixtures (one process per time zone) and, in process, as a differential oracle (`JSOracle`) that
   fuzzes each Swift port against the JS with seeded inputs. JavaScriptCore is linked only into
   `StillburnTestSupport`, the test targets and the `stillburn-parity` tool. The shipped app contains
   no JavaScript.
4. **The flow is native.** main.js and the step modules are DOM-bound; they are ported as Swift
   `async` functions with the same names, driving a typed `Stage` (a typed DOM) that SwiftUI renders.
   Flow parity is checked by transcripts: the web flow run headless under stubs against the Swift flow
   run headless under `ScriptedStage`, modulo a named list of native deviations. If the web recorder
   takes more than a day, fall back to transition tests written from the map tables.
5. **Everything on screen is SwiftUI**: Canvas, TimelineView, gestures, no web views.

### 0.2 The options weighed

| | A. Run web modules in JSC at runtime | B. Hand-port all | C. Generate all (transpile JS to Swift) | D. Hybrid (this design) |
|---|---|---|---|---|
| Parity | same code, different environment: the phone's zone, locale and ICU (0.3) | by care only; 685 strings retyped | right where the transpiler is right; regex and Date semantics drift silently | data identical by construction; verbs proven by fixtures and fuzzing against JSC |
| Type safety | lost at the boundary: JSON in, JSON out; a renamed field fails at run time on her phone | full | full | full; renamed key fails generation or the build |
| Debugging | JS stack inside the app; Web Inspector needs `isInspectable` (iOS 16.4+) and a Mac; crash logs show JSC frames; no breakpoints across the boundary | Swift only | you debug the generator | Swift only; the oracle prints the JS answer beside the Swift one |
| App Review | allowed while the JS is bundled (2.5.2 forbids downloading code that changes features), so no over-the-air gain | nothing to review | nothing | nothing: no JS in the binary |
| Performance | fine (0.3) | best | best | best |
| Concurrency | `JSContext`/`JSValue` are not Sendable: one context per actor; every copy lookup in a view body is an actor hop or a MainActor-bound context | plain values | plain values | plain values |
| Time, locale | zone frozen per process (measured); default locale follows the phone (zh-CN on this Mac): any `Intl` call without `'en'` can put Chinese characters on screen | injectable | injectable | injectable `WallClock`; `TimeZone` passed in |
| Effort | small engine; the flow still needs a native host; a bundler anyway (no public module loader) | largest | a compiler for ~1,200 lines of logic: not worth owning | generator ~600 lines JS; ports ~1,200 lines Swift |
| Staying in step | automatic for logic | manual | automatic while the generator keeps up | strings automatic; verbs flagged by manifest, fixtures, oracle |

Running the **flow scripts** in JSC with JS driving SwiftUI through a bridge was weighed and rejected:
the flow modules touch the DOM everywhere (`h()`, `classList`, canvases, listeners, `history`); the
bridge would be a second UI framework with every awaited primitive a Promise crossing it, and any
product change would still ship as an app update. The stubs such a bridge needs are built anyway, but
only for the test-time transcript recorder (3.8).

### 0.3 Measured on this Mac today (probe: jsc-probe/ in this folder; bundle.mjs, probe.swift, obs.swift, t.js)

| Measure | Result |
|---|---|
| JSVirtualMachine + JSContext create | 1.4-3.9 ms |
| Evaluate rules+copy+safety+bounds+where as one classic script (99 KB) | 6.7-10.5 ms |
| `chartOf` through a JSON shim | 7-8 us per call (948 calls in 6.8-7.7 ms) |
| `skeleton`, first call | 0.17-0.22 ms |
| `flagsCrisis` | about 72 us per call (500 calls in 36 ms) |
| `TZ` + `tzset()` + `NSTimeZone.default` changed mid-process | not seen by JSC, not even by a new JSVirtualMachine |
| JSC default locale | zh-CN (follows the system) |
| `toLocaleTimeString('en-US', {hour:'numeric', minute:'2-digit'})` | `10:05 AM` with U+0020, in JSC and in Node 22 |
| Public module loader in the SDK's JavaScriptCore headers | none; a 30-line bundler turned the five ES modules into one classic script |

These are Mac numbers with JIT; third-party JSContext on iPhone runs without JIT, so expect several
times slower. Performance decides nothing here; types, time, locale and debugging do.

### 0.4 Facts found while writing this, which every stream needs

1. **Xcode 27.2 appeared in /Applications today** (iPhoneOS and iPhoneSimulator 27.2 SDKs), its
   license is not accepted, and `xcode-select` points at it. Plain `swift`, `swiftc`, `git` and even
   `/usr/bin/python3` now exit 69. Until the user accepts the license themselves
   (`sudo xcodebuild -license`, theirs to run), every command runs with
   `DEVELOPER_DIR=/Library/Developer/CommandLineTools`. After that, simulator builds open up (7.6).
2. With the CLT and `SDKROOT=.../MacOSX26.5.sdk`, Swift 6 language mode, `@Observable`, `@State`,
   StoreKit 2 types and `ImageRenderer` compile and run (probe rendered 402x874 at 2x = 804x1748).
3. Swift `String.lowercased()` turns "ΣΑΣ" into "σασ"; `NSString.lowercased` gives "σας", like JS
   `toLowerCase`. Ports lowercase through `JSText.lower` = `(s as NSString).lowercased`.
4. The web modules use no lookbehind. bounds.js has four `$` anchors. safety.js uses `/u` once
   (`\p{L}\p{N}`); every other pattern is non-`u` (ASCII `\w`, `\b`, `\d`; JS `\s` is Unicode).
5. `Calendar(identifier: .chinese)` in Asia/Shanghai says 2027-02-06 is month 1 day 1 (Apple ICU, as
   JSC). Related year from Foundation = (era - 1) x 60 + year - 2637.
6. rules.js uses `Math.round` once, mark.js four times, lamp.js `toFixed` twice. JS rounds half up
   (`floor(x + 0.5)`); Swift `.rounded()` rounds half away from zero; `toFixed` is not `String(format:)`.
7. **guardians.json carries a `zodiac_signs` field with all twelve animal names.** The app must not
   bundle it (1.3, 2.2). The server only serves `Plates/` and `Fonts/` from that folder
   (`/assets/plates/`, `/assets/fonts/`), so those two paths must not move.
8. where.js says the app should use the App Store country for help lines; StoreKit's
   `Storefront.countryCode` is alpha-3 (`USA`, `GBR`), the web table is alpha-2 (2.3.6).

---

## 1. Package layout

### 1.1 Targets

```swift
// ios/StillburnKit/Package.swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "StillburnKit",
  defaultLocalization: "en",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "StillburnKit", targets: ["StillburnKit"]),
    .executable(name: "StillburnSnapshots", targets: ["StillburnSnapshots"]),
    .executable(name: "stillburn-walk", targets: ["StillburnWalk"]),
    .executable(name: "stillburn-parity", targets: ["StillburnParity"]),
  ],
  targets: [
    // Foundation only. Generated data, ported verbs, wire types, phone model, the interfaces.
    .target(name: "StillburnCore"),
    // Foundation, Security, StoreKit. The server client, the session, the shop.
    .target(name: "StillburnServices", dependencies: ["StillburnCore"]),
    // Foundation, Observation. The journey (main.js and the step modules), phone store, pacing, clock.
    .target(name: "StillburnFlow", dependencies: ["StillburnCore"]),
    // SwiftUI. Everything on screen. Resources stay where the server reads them (IOS_RESOURCES).
    .target(name: "StillburnKit",
            dependencies: ["StillburnCore", "StillburnServices", "StillburnFlow"],
            exclude: ["Resources/guardians.json"],           // carries the animal names: never bundled
            resources: [.copy("Resources/Fonts"), .copy("Resources/Plates"), .copy("Resources/FX")]),
    // Tests and tools only. The only place JavaScriptCore is imported.
    .target(name: "StillburnTestSupport",
            dependencies: ["StillburnCore", "StillburnServices", "StillburnFlow"],
            resources: [.copy("Oracle/oracle.js")]),
    .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnKit", "StillburnTestSupport"]),
    .executableTarget(name: "StillburnWalk", dependencies: ["StillburnFlow", "StillburnServices", "StillburnTestSupport"]),
    .executableTarget(name: "StillburnParity", dependencies: ["StillburnCore", "StillburnTestSupport"]),
    .testTarget(name: "StillburnCoreTests", dependencies: ["StillburnCore", "StillburnTestSupport"],
                resources: [.copy("Fixtures")]),
    .testTarget(name: "StillburnServicesTests", dependencies: ["StillburnServices", "StillburnTestSupport"],
                resources: [.copy("Fixtures")]),
    .testTarget(name: "StillburnFlowTests", dependencies: ["StillburnFlow", "StillburnTestSupport"],
                resources: [.copy("Transcripts")]),
    .testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit", "StillburnTestSupport"]),
  ],
  swiftLanguageModes: [.v6]
)
```

Rules that hold the layout together:
- Core, Services and Flow import no SwiftUI and no UIKit, so all three build and test on macOS with
  the CLT. Kit puts iOS-only calls behind `#if canImport(UIKit)` with macOS no-ops, so snapshots render
  on the Mac.
- Dependency direction: Core <- Services, Flow <- Kit <- app. Flow never imports Services: it talks to
  the `ServerAPI` and `Shop` protocols in Core; Kit's `AppModel` wires the real ones.
- `import JavaScriptCore` only in `Sources/StillburnTestSupport/Oracle/` and `Sources/StillburnParity/`
  (lint in `ios/test.sh`).
- Swift 6 language mode everywhere (the old package used Swift 5 mode).

### 1.2 Folders and files (stream letter in brackets, section 8)

```
ios/
  test.sh                          adapt [F]  DEVELOPER_DIR, SDKROOT, swift-testing flags, generators --check, lints
  check-screens.py                 adapt [F]  Han, animals, banned words, palette and font rules (7.5)
  make-icon.sh                     keep  [D]  renders AppIconArt through StillburnSnapshots
  README.md                        rewrite [lead]
  tools/                           new
    gen-core.mjs                   [A] web modules -> Sources/StillburnCore/Generated/*.swift; --check
    core-schema.mjs                [A] how each export is typed in Swift; unknown keys fail
    make-fixtures.mjs              [A] from scratchpad tools-proposal/; JSC per zone -> Tests/StillburnCoreTests/Fixtures
    fixture-engine.mjs             [A] from tools-proposal/engine.mjs
    bundle-oracle.mjs              [A] five modules -> Sources/StillburnTestSupport/Oracle/oracle.js
    lunar-table.mjs                [A] only if the lead picks lunar option B (2.6)
    record-web.mjs                 [F] web flow transcripts under stubs (3.8)
    web-stubs/{ui,api,fx,glyphs}.js[F] what record-web.mjs swaps in for the DOM-bound modules
    sync.sh                        [A] gen-core + make-fixtures + bundle-oracle; --check
  Config/Local.xcconfig            [E] untracked (gitignored): API and web base URLs for local builds
  Stillburn/                       app shell [E]; builds only with Xcode
    StillburnApp.swift             rewrite: @main, WindowGroup { RootView(model: .live()) }
    Stillburn.entitlements         adapt: In-App Purchase; no push; associated domains only if D2 picks links
    PrivacyInfo.xcprivacy          adapt: no tracking; required-reason APIs actually used
    Stillburn.storekit             rewrite: consumables stillburn.lamp.one and stillburn.lamp.three, test prices
    Assets.xcassets                keep; icon regenerated
  Stillburn.xcodeproj              adapt once Xcode runs [E]: app target + local package, scheme
  StillburnKit/
    Package.swift                  rewrite [lead, day 0]
    Sources/
      StillburnCore/
        Interfaces/                [lead, day 0] Time.swift Lunar.swift ServerAPI.swift Shop.swift Storage.swift Stage.swift Haptics.swift
        Generated/                 [A, written only by gen-core.mjs] Enums.swift RulesTables.swift Copy.swift
                                   SafetyTables.swift BoundsTables.swift WhereTables.swift Manifest.swift
        Rules/                     [A] Civil.swift FoundationLunar.swift Chart.swift Kinds.swift Lot.swift Shadow.swift
                                   Nights.swift Tonight.swift Moon.swift Door.swift
        Words/                     [A] Words.swift TimeText.swift JSText.swift
        Safety/                    [A] JSRegex.swift Normalise.swift Crisis.swift Bounds.swift
        Where/                     [A] Where.swift HelpLines.swift
        Wire/                      [C] Contract.swift (from scratchpad swift/StillburnAPIContract.swift; its enums
                                   replaced by Generated/Enums.swift), FunnelEvent.swift
        Model/                     [B; skeleton by lead day 0] SavedState.swift Warm.swift LampRecord.swift Migrations.swift
      StillburnServices/           [C] APIClient.swift HTTPTransport.swift SessionBootstrap.swift KeychainTokenStore.swift
                                   RetryPolicy.swift ErrorMap.swift StoreKitShop.swift Storefront.swift Reminder.swift (D23 only)
      StillburnFlow/               [B] Journey.swift Account.swift PhoneStore.swift Pace.swift Commit.swift Resume.swift
                                   TravelClock.swift (#if DEBUG)
        Steps/                     [B] Opening.swift Asking.swift Reading.swift Clearing.swift Marks.swift Lamp.swift
                                   Paywall.swift Consent.swift Help.swift Keeping.swift
        Pure/                      [B] ReadingRules.swift MarkRules.swift AskingRules.swift LampRules.swift NightRouter.swift
      StillburnKit/
        Design/                    [D] Theme.swift (adapt) Fonts.swift FluidType.swift Ornaments.swift (adapt)
                                   AppIconArt.swift (adapt) NativeCopy.swift
        Effects/                   [D] DustLayer.swift Particles.swift GrainLayer.swift HazeCanvas.swift KnotCanvas.swift
                                   MansionRing.swift Glyphs.swift LampFlame.swift GuardianPlate.swift FXRandom.swift
        Components/                [D] VoiceBlock.swift BalancedText.swift ChoiceStack.swift HoldPad.swift PaperField.swift
                                   MetaLine.swift Buttons.swift
        Host/                      [E] StageModel.swift LiveStage.swift SceneView.swift A11yActions.swift
        Screens/                   [E] one view per SceneKind (3.2)
        App/                       [E] RootView.swift AppModel.swift DebugTravelPanel.swift (#if DEBUG)
        Resources/                 Fonts/ and Plates/ keep paths (server reads them); FX/ new (grain tile, seal rings
                                   from scratchpad ref/assets); guardians.json stays on disk, excluded from the bundle
      StillburnTestSupport/
        Oracle/                    [A] JSOracle.swift oracle.js (generated) Differential.swift SeededRNG.swift
        Fixtures.swift             [A]
        FakeServer.swift RecordingAPI.swift LocalServer.swift FakeShop.swift   [C]
        FixedClock.swift MemoryPhoneStore.swift                                [B]
        ScriptedStage.swift Transcript.swift Scenarios/*.swift                  [F]
      StillburnSnapshots/          [F] main.swift (adapt) Catalog.swift ContactSheet.swift
      StillburnWalk/               [F] main.swift
      StillburnParity/             [A] main.swift
    Tests/
      StillburnCoreTests/          [A] Fixtures/ (13 JSON + meta.json) and one test file per Rules/Words/Safety/Where file,
                                   GeneratedTests DifferentialTests LintTests
      StillburnServicesTests/      [C] Fixtures/contract/ (54 bodies + INDEX.json), DecodeTests ClientTests RetryTests
                                   SessionTests ShopTests LocalServerTests
      StillburnFlowTests/          [B] Transcripts/ (from record-web.mjs, owned by F), NightRouterTests JourneyTests
                                   ResumeTests CancelTests PrivacyTests TranscriptTests StoreTests
      StillburnKitTests/           [E] StageContractTests LayoutTests A11yTests
```

### 1.3 The old iOS code: keep, adapt, delete

| Old file (lines) | Verdict | Where it goes / why |
|---|---|---|
| Package.swift (18) | rewrite | 1.1 |
| Design/Theme.swift (203) | adapt [D] | palette renamed to the web token names (map-look), font registration kept |
| Design/Ornaments.swift (138) | adapt [D] | keep `CentredGlyph`; delete the rest |
| Design/AppIconArt.swift (44) | adapt [D] | repaint in the new palette; make-icon.sh keeps using it |
| Core/Mansions.swift (188), Core/Almanac.swift (67) | delete | replaced by the rules.js port; any golden vector that agrees with the fixtures moves into ChartTests |
| Core/Guardian.swift (99) | adapt [A] | `GuardianKey` comes from Generated/Enums.swift; plate lookup moves to Effects/GuardianPlate; no animal field anywhere |
| Core/AppStore.swift (417) | rewrite | its old `SafetyCheck` is superseded by Safety/; its store part by StoreKitShop |
| Core/Membership.swift (165), Core/AppStoreSubscriptions.swift (89) | delete | no subscription, ever |
| Core/Readings.swift (86), Core/Evenings.swift (71) | delete | no daily reading |
| Core/EveningReminder.swift (72) | delete, or adapt into Services/Reminder.swift if D23 says yes |
| Shell/AppShell.swift (172) | delete | RootView + LiveStage |
| Sanctuary/DustField.swift (244) | adapt [D] | Effects/DustLayer.swift, haze .55 |
| Sanctuary/GuardianPlate.swift (113) | adapt [D] | no `scaleEffect` |
| Sanctuary/{SanctuaryScreen (668), ShrineArt (47), ShrineCard (196), Smoke (143), SpeechListener (173)} | delete | old shrine skin, censer smoke, speech |
| Ward/WardScreen.swift (522) | adapt [D] | lift `Sparks` and `burnWithoutHolding` into Effects/Particles.swift; delete the screen |
| Book/* (3 files), Keeper/* (2), Compass/* (2), Onboarding/* (2) | delete | old flows and looks |
| Resources/Fonts/* (5 fonts, 4 OFL texts) | keep, same path | served by the server at /assets/fonts/ |
| Resources/Plates/*.jpg (8) | keep, same path | served at /assets/plates/ |
| Resources/guardians.json | keep on disk, exclude from the app bundle | has `zodiac_signs`; a test checks its bija fields against copy.js GUARDIANS (2.2) |
| Resources/{Book, Compass, Sanctuary (censer.png, seal.png), Ward} images | delete | new seal rings come from scratchpad ref/assets per map-look |
| StillburnSnapshots/main.swift (211) | adapt [F] | sizes 402x874 (safe top 62, bottom 34) and 375x667 (top 20, bottom 0) |
| Tests/CoreTests.swift (538) | replace | keep vectors that pass the fixtures |
| Tests/MembershipTests.swift (93) | delete | |
| test.sh (15), check-screens.py (94), make-icon.sh (13) | adapt [F]/[F]/[D] | 7.1, 7.5 |
| Stillburn/StillburnApp.swift (18) | rewrite [E] | |
| Stillburn/Stillburn.storekit (98) | rewrite [C] | drop the subscription group; add the two consumables |
| Stillburn/Stillburn.entitlements, PrivacyInfo.xcprivacy | adapt [E] | |
| Stillburn.xcodeproj | adapt [E] once Xcode runs | |
| README.md (140) | rewrite [lead] | |

---

## 2. Behaviour and copy parity with web/js

### 2.1 What moves, and how

| Web module (lines) | Generated into Swift | Hand-ported | Proof |
|---|---|---|---|
| rules.js (495) | MANSIONS, MANSION_STARS, TRIGRAMS, SHADOWS, OBJECT_REMEDY, REMEDY_KEYS, KIND_NAMES, GRADES, GOOD_BETWEEN, DOOR_NAMES, DOORS, BLOCK_NAMES, ACT_NIGHTS, GUARDIAN_KEYS and the internals MONTH_OPENS, GUARDIAN_BY_BRANCH, KIND_BY_REMAINDER, SWEET_DEW, DIAMOND_PEAK, RAKSHASA, KW_ORDER, KING_WEN, GENERATES, OVERCOMES, LOOSEN_TARGETS, SYNODIC, NEW_MOON_REF | about 35 functions (list in 2.3.2) | fixtures civil, calendar, kinds, lots, moon, nights, tonight; oracle |
| copy.js (792) | every static export (685 strings), CRISIS lines and emergency numbers | 9 exported functions + function-valued fields (33 in all) | fixture copy.json; oracle; inventory test |
| safety.js (184) | PHRASES, GUARDED, HARMLESS, DANGER sources, ABSENT, ABSENT_NEXT, FOREVER, ABSENT_WORSE source, WISHES, NEGATORS, ORDINARY_NEXT, LEET | `unLeet`, `normalised`, `placesOf`, `flagsCrisis` (~70 lines) | fixture safety.json (incl. server eval cases); oracle |
| bounds.js (171) | DECLINES, every rule's pattern sources (`re`, `unless`, `unlessText`) rewritten for ICU | `hits`, `declineOf` (~30 lines) | fixture bounds.json; oracle |
| where.js (34) | ZONES, REGIONS, US, CA, SILENT sources | `countryOf` | fixture where.json; oracle |
| glyphs.js (52) | OBJECT_SVG path data | `seal`, `hexagram` as Canvas drawing [D] | fixture glyphs.json (geometry) |
| reading.js, mark.js, asking.js, lamp.js (pure parts) | | `compose`, `actNight`, `markOf`, `markOfLamp`, `markFor`, `PLAIN_PLAN`, `evening`, night router [B] | fixtures readings.json, nights.json; NightRouterTests |
| main.js, opening, asking, reading, clearing, mark, lamp, keeping, consent, paywall, help (DOM parts) | | Swift flow (section 3) [B] | transcripts (3.8) |
| ui.js, fx.js, api.js | | Stage, effects, client (sections 3, 5, 6) | Stage contract tests; contract fixtures |

### 2.2 The generator: `ios/tools/gen-core.mjs`

`node ios/tools/gen-core.mjs [--check]` (Node 22; reads `web/js`, writes
`ios/StillburnKit/Sources/StillburnCore/Generated/`). It never edits web/js:

1. **Reading internals without touching the web.** Many tables are module-private (`PHRASES`,
   `RULES`, `GUARDIAN_BY_BRANCH`). The generator loads each module's source text, applies the same
   transform as the oracle bundler (strip `export`, turn `import {..} from './x.js'` into a lookup,
   wrap in a function that returns the exports plus a named list of internals), and evaluates it with
   `node:vm`. The internals list lives in core-schema.mjs; a missing name (renamed upstream) fails
   loudly with the module and name.
2. **Typing from a schema.** core-schema.mjs says, per export, the Swift shape: namespaced constants
   (`NIGHTLY.missed` -> `Copy.Nightly.missed`), arrays, or dictionaries keyed by a domain enum
   (`NIGHT_REPLY[cls][answer]` -> `[ShadowClass: [Answer: String]]`). For keyed tables the schema says
   total or partial: a total table must have every enum case (checked at generation; emitted with a
   non-optional subscript), a partial one (`NIGHT_ASK[block]`, looked up with a truthiness test in the
   web) is emitted as an optional lookup. A key the schema does not know fails generation.
3. **Enums from the tables.** `Door`, `ShadowKey`, `ShadowClass`, `Block`, `Grade`, `Remedy`,
   `WarmObject`, `GuardianKey`, `Kind`, `Route`, `Act`, `Answer`, `DeclineKind`, `Country` and the
   object keys are emitted once in Enums.swift (raw values = the JS strings) and the hand-written
   contract file uses them instead of its own copies. Internal keys that are pinyin (`KW_ORDER`) stay
   raw values and never reach a `Copy` string; the screen lint (7.5) would catch a leak.
4. **Strings** are emitted as Swift literals with `\`, `"` and control characters escaped and every
   non-ASCII scalar written as `\u{...}`, so the generated file is pure ASCII and diffs stay readable.
5. **Function-valued fields** are not emitted. They are listed in `CopyInventory.handPorted`
   (for example `"NIGHTS.line"`); `WordsInventoryTests` fails if any listed path has no Swift
   implementation registered in `Words.registry`, and the generator fails if a function appears that
   is not in the inventory. A new copy function on the web therefore breaks the build until ported.
6. **Regex sources are rewritten**, not code-generated. A small tokenizer turns JS non-`u` syntax into
   ICU syntax with the same meaning: outside classes `\w` -> `[A-Za-z0-9_]`, `\W`, `\d` -> `[0-9]`,
   `\D`, `\s` -> the JS space set `[\t\n\u000B\f\r \u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000\uFEFF]`
   (ICU's `\s` lacks U+000B and U+FEFF), `\b` -> `(?:(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])|(?<![A-Za-z0-9_])(?=[A-Za-z0-9_]))`,
   `\B` -> its complement, `$` -> `\z` (ICU `$` also matches before a final line break), `.` ->
   `[^\n\r\u2028\u2029]`; inside classes the same expansions without brackets. An `i` flag is
   accepted only on ASCII letter classes and expanded (`[a-z]` -> `[A-Za-z]`; ICU folds U+017F and
   U+212A, JS non-`u` does not); anything else fails generation. Every emitted pattern is compiled
   by `GeneratedTests.patternsCompile` through `NSRegularExpression`.
7. **No animal names.** `GeneratedTests.noAnimals` scans every generated string and resource in the
   built bundle for the twelve animal words (plus hare, boar, sheep, ram, rooster variants), allowing
   only the lot idioms listed in check-screens.py ("Two Tigers, One Bowl", "The Tiger's Tail",
   "The Ram at the Fence"). `branchOf` stays numeric (0..11) end to end. guardians.json is excluded from
   the bundle; `GeneratedTests.bijaMatchesGuardiansJSON` reads it from disk (path from `#filePath`) and
   compares `bija_devanagari`/`bija_iast` with copy.js GUARDIANS, reading no other field.
8. **Manifest.** `Manifest.swift` holds the sha256 of each source module and of core-schema.mjs, and
   the generator version. `--check` regenerates in a temp folder and diffs.

Size: about 3,000 generated lines, of which Copy.swift is about 1,800.

### 2.3 The hand-ported verbs

#### 2.3.1 Conventions

- One caseless enum per web module: `Rules`, `Words`, `Safety`, `Bounds`, `Where`; in Flow/Pure:
  `ReadingRules`, `MarkRules`, `AskingRules`, `LampRules`, `NightRouter`. Function names are the JS
  names. A JS object parameter becomes a struct named after the function (`SkeletonInput`); a JS
  object result becomes a `Codable` struct whose coding keys are the JS field names, so every parity
  test is one comparison of canonical JSON (sorted keys; numbers compared by value, doubles to 1e-9).
- Never `Date()`, `Calendar.current`, `TimeZone.current`, `Locale.current` outside
  `SystemClock` and `TimeText` (lint in LintTests). The instant and the zone are parameters.
- JS semantics live in `Words/JSText.swift` and nowhere else:

```swift
public enum JSText {
  public static let spaces: Set<Unicode.Scalar>          // the JS \s set (2.2.6)
  public static func trim(_ s: String) -> String           // String.prototype.trim
  public static func splitSpaces(_ s: String) -> [String]  // s.split(/\s+/)
  public static func lower(_ s: String) -> String          // toLowerCase: (s as NSString).lowercased (Final_Sigma)
  public static func round(_ x: Double) -> Double          // Math.round: (x + 0.5).rounded(.down), keeps -0 rule
  public static func toFixed(_ x: Double, _ digits: Int) -> String   // Number.prototype.toFixed: decimal half-up
  public static func mod(_ a: Double, _ b: Double) -> Double         // JS %: a.truncatingRemainder(dividingBy: b)
  public static func parseInt10(_ s: String?) -> Int?      // parseInt(s, 10): leading digits after JS-trim, else nil
}
```

#### 2.3.2 rules.js

```swift
public struct CivilDate: Hashable, Comparable, Codable, Sendable { public var y: Int, m: Int, d: Int }

public enum Rules {
  // civil days: civilOf = the local date of (instant - 4 h). Subtract 14,400 s of absolute time, then read
  // the date in `zone` (Gregorian, that zone). On DST days the boundary lands at 03:00 or 05:00, as on the web.
  static func civilOf(_ instant: Date, zone: TimeZone, boundaryHour: Int = 4) -> CivilDate
  static func addDays(_ c: CivilDate, _ n: Int) -> CivilDate          // UTC arithmetic, as Date.UTC
  static func dayKey(_ c: CivilDate) -> String                         // "2026-12-10"
  static func parseDayKey(_ s: String?) -> CivilDate?
  static func daysBetween(_ a: CivilDate, _ b: CivilDate) -> Int
  static func weekdayOf(_ c: CivilDate) -> Int                         // 0 = Sunday
  // sky
  static func lunarOf(_ c: CivilDate, _ lunar: LunarSource) -> LunarDate
  static func mansionOf(_ c: CivilDate, _ lunar: LunarSource) -> Int   // 0..26
  static func branchOf(_ c: CivilDate, _ lunar: LunarSource) -> Int    // 0..11, never shown
  static func chartOf(_ birth: CivilDate, _ lunar: LunarSource) -> Chart   // {natal, guardian}
  static func mansionName(_ i: Int) -> String
  static func steps(_ natal: Int, _ day: Int) -> Int
  static func kindOf(_ s: Int) -> Kind
  static func kindOfNight(_ natal: Int, _ c: CivilDate, _ lunar: LunarSource) -> Kind
  static func specialNight(_ c: CivilDate, _ lunar: LunarSource) -> SpecialNight?
  static func isStillNight(_ natal: Int, _ c: CivilDate, _ lunar: LunarSource) -> Bool
  // the lot
  static func gradeOf(_ body: String, _ use: String) -> Grade
  static func matterNumber(_ line: String) -> Int                      // JSText.splitSpaces, never isWhitespace
  static func castLot(_ i: CastLotInput) -> Lot
  static func lotFor(_ i: LotForInput, _ lunar: LunarSource) -> Lot
  // the shadow, the remedy, the nights
  static func shadowOf(_ door: Door, _ key: ShadowKey) -> Shadow?
  static func blockFor(_ shadow: Shadow, _ grade: Grade) -> Block
  static func chooseRemedy(_ i: ChooseRemedyInput) -> Remedy
  static func loosenNight(_ i: LoosenInput, _ lunar: LunarSource) -> Loosen
  static func lampNights(_ i: LampNightsInput, _ lunar: LunarSource) -> [LampNight]
  static func whenToAct(_ i: WhenToActInput, _ lunar: LunarSource) -> WhenToAct?
  static func tonightOf(_ i: TonightInput, _ lunar: LunarSource) -> Tonight
  static func betweenOf(_ hers: Int, _ theirs: Int) -> Between
  static func currentOf(_ p: CurrentInput) -> Current
  static func skeleton(_ i: SkeletonInput, _ lunar: LunarSource) -> Skeleton
  // moon, holidays, the guessed door (Date-based ones take the zone explicitly)
  static func moonAge(_ instant: Date) -> Double
  static func moonPhase(_ instant: Date) -> MoonPhase
  static func isFullMoon(_ instant: Date) -> Bool
  static func holidayOf(_ c: CivilDate) -> Holiday?
  static func guessDoor(_ instant: Date, zone: TimeZone) -> Door
}
```

Exact signatures and result fields follow map-logic-words.md; the shapes above are the contract the
streams code against. `lunarOf` reads the Chinese calendar at 04:00 UTC of the civil date in
Asia/Shanghai, clamps the month to 1..12 and lets a leap month count as the month it repeats.

#### 2.3.3 copy.js functions

`Words.arrivalLine`, `Words.arrivalMeta` (time by `TimeText.hm(_:zone:)`: "h:mm AM" built by hand
with U+0020, because DateFormatter may emit U+202F and the web shows U+0020), `Words.breathOf`,
`Words.hesitationLine`, `Words.article` (uppercase vowels only, as the web), `Words.loosenLine`,
`Words.ordinal`, `Words.dayLabel`, `Words.tonightLine`, and each function-valued field in the
inventory, registered in `Words.registry: [String: WordsFunction]` so the oracle can fuzz them by path.

#### 2.3.4 safety.js and bounds.js

```swift
public enum Safety {
  static func normalised(_ text: String) -> String   // lower, drop ' and U+2019, [^\p{L}\p{N}]+ -> " ", trim, squeeze
  static func flagsCrisis(_ text: String) -> Bool    // unLeet, HARMLESS, " \d+ kms", PHRASES, DANGER, GUARDED, ABSENT, WISHES
}
public enum Bounds {
  static func declineOf(_ text: String) -> DeclineKind?   // whole text, then each part split on [.?!;\n]+
}
```

Both work on `unicodeScalars` and `NSString` ranges, never `Character` (grapheme clusters would
merge a combining mark into a letter and change word splits). `JSRegex` wraps `NSRegularExpression`
(`@unchecked Sendable`, immutable, compiled lazily once) with `test(_:)` only. The phone and the
server run the same checks; the phone's verdict only decides what the phone shows and counts
(`where: phone`).

#### 2.3.5 Pure flow helpers [B]

`ReadingRules.compose(_:)`, `ReadingRules.actNight(_:)`, `MarkRules.markOf(_:)`,
`MarkRules.markOfLamp(_:_:)`, `AskingRules.markFor(_:_:)`, `AskingRules.plainPlan`,
`LampRules.evening(_:zone:)` and:

```swift
public enum NightEntry: Equatable, Sendable {
  case rest                                   // tended already today (gap <= 0)
  case returnVow                              // night >= 7, vow == yes
  case letGo                                  // night >= 7, vow == no
  case seventhPast(opener: Opener)            // night >= 7, not yet asked whether it gave
  case night(opener: Opener, ask: Bool, actTonight: Bool)
}
public enum Opener: String, Sendable { case missed, same, earlier, later }   // NIGHTLY.<opener>
public enum NightRouter {
  static func entry(lamp: LampRecord, chart: Chart?, now: Date, zone: TimeZone, lunar: LunarSource) -> NightEntry
}
```

`entry` is lines 80-131 of lamp.js without the screens: gap from `lastDay`, the 30-minute
evening comparison on `lastAt`, `tonightOf` for the ask and the act night.

#### 2.3.6 Where and the help lines

```swift
public enum Where {
  static func countryOf(zone: String, languages: [String]) -> Country   // the web rule, unchanged
  static func helpCountry(storefront: String?, zone: String, languages: [String]) -> Country
}
```

`helpCountry` follows where.js's note: the App Store country first (`Storefront.current?.countryCode`,
alpha-3 mapped by a generated table: USA, GBR, CAN, AUS, IRL, NZL), then `countryOf`. `languages`
comes from `Locale.preferredLanguages` reduced to `language-REGION` (iOS gives `zh-Hans-CN`; the web's
`split(/[-_]/)[1]` would read `Hans`), so the fallback behaves as on Safari. `HelpLines.lines(for:)`
returns the generated CRISIS rows; `tel:` and `sms:` links open through `openURL`; the public page is
`<WEB_BASE_URL>/crisis.html` in an in-app Safari view.

### 2.4 Proof

1. **Fixtures** (map-logic-words fixture plan; preview in scratchpad fixtures-preview/, 13 files,
   about 3.6 MB): bounds, calendar, civil, copy, glyphs, kinds, lots, moon, nights, readings, safety,
   tonight, where, plus meta.json with the engine, source and file hashes. Made by
   `make-fixtures.mjs`, which runs `jsc -m fixture-engine.mjs` (the system JavaScriptCore helper) once
   per zone with `TZ` set, eleven civil zones plus the DST edges. Loaded with `Fixtures.load("civil")`
   from the test bundle; every case is one `#expect(canonical(swift) == canonical(js))`.
2. **The oracle.** `JSOracle` (test support only):

```swift
public final class JSOracle {                 // not Sendable: one per suite, used from one task
  public init() throws                         // loads Oracle/oracle.js into a fresh JSContext
  public func callJSON(_ module: String, _ fn: String, argsJSON: String) throws -> String
  public func call<R: Decodable>(_ module: String, _ fn: String, _ args: some Encodable) throws -> R
}
public struct Differential {
  public static func run<I: Sendable, O: Equatable>(_ name: String, count: Int, seed: UInt64,
      input: (inout SeededRNG) -> I, swift: (I) -> O, js: (I) throws -> O) throws -> DifferentialReport
}
```

   In-process fuzzing covers the zone-free functions (safety, bounds, copy functions with explicit
   inputs, lot, skeleton, tonight, nights with CivilDate inputs): 100,000 cases each in seconds.
   Zone-bound functions (civilOf, arrivalMeta, guessDoor, moon with instants) are covered by the
   per-zone fixtures and by `stillburn-parity --zone <id>`, which re-executes itself with `TZ` set,
   because JSC freezes the zone per process. Text inputs start from server/eval/cases/*.jsonl and are
   mutated: case flips, straight and curly apostrophes, leetspeak, every JS-space and non-space
   look-alike (U+FEFF, U+0085, U+202F, U+00A0, U+000B), emoji, combining marks, Greek capital sigma,
   Turkish dotted I, CJK text typed by her. A failure is shrunk (drop words, then characters) and
   printed with both answers.
3. **Unit traps**, one named test each: DST boundary in civilOf (spring and fall, three zones);
   `matterNumber` with U+FEFF and U+0085; `normalised("ΣΑΣ")`; `article` with lowercase vowels;
   `Math.round(-2.5)`; `toFixed(0.125, 2)`; the four `$` anchors; `\b` beside `é`; `arrivalMeta`
   contains no U+202F; lunar related year at the four guardian-year boundary days.

### 2.5 Staying in step

- `ios/tools/sync.sh` regenerates Swift, fixtures and the oracle bundle; `sync.sh --check` (run by
  `ios/test.sh`) fails with "web/js/copy.js changed: run ios/tools/sync.sh, then fix what fails".
- `ManifestTests.sourcesMatch` hashes `../../web/js/*.js` from `#filePath` and compares with
  `Manifest.swift`, so drift shows even when someone runs `swift test` alone.
- web/js is the source of truth for rules and words. Swift never edits a generated string. Native-only
  strings (StoreKit buttons and states, permission prompts, accessibility labels and hints, the
  Release-build fallbacks for a failed load) live in `Design/NativeCopy.swift` under the same lint,
  and each is proposed to the web owner for copy.js when the web has the same moment.
- The web keeps evolving while the app is built (copy.js changed 2026-12-10). The cost of a web
  change in this design: regenerate; strings flow through; a changed function shows as a fixture or
  oracle failure naming the function.

### 2.6 The lunar calendar: a lead decision

Measured earlier (map-logic-words): JSC and Foundation agree on all 73,414 days 1900-2100; Node and
Chrome (ICU 78.3) differ on 447 of them (436 mansion days and 4 guardian-year days: 1916-02-03,
1954-02-03, 2027-02-06, 2030-02-02), and the near-term window 2027-02-06 to 2027-03-07 is one of them.
The server stores whatever mansion the client sends. So someone who reads on the web in Chrome and on
an iPhone sees different nights for a month in early 2027, and a few birth dates get a different
guardian.

- **Option A (default now):** `FoundationLunar: LunarSource` = `Calendar(identifier: .chinese)`,
  zone Asia/Shanghai. Matches the JSC fixtures; differs from Chrome in those windows.
- **Option B:** a bundled table of lunar month starts with leap flags (2,489 rows, 1900-2100), made by
  `lunar-table.mjs` from Apple's ICU, read by both rules.js and `TableLunar: LunarSource`. Identical
  everywhere; needs a rules.js change, which is the web owner's call.

Build A now behind `LunarSource`; `LunarTests.tableEqualsFoundation` keeps B ready.

---

## 3. Flow architecture

### 3.1 Shape

The web flow is one sequential program: `boot()` awaits `screen`, `say`, `tap`, `hold`, `choose`, a
text field, a haze or knot, and calls the server in between. Swift keeps that shape: `Journey.run()`
and the step functions are `async` Swift with the same names and order, so a reviewer can read them
beside the JS. Screens hold no logic; the flow drives a `Stage`, and SwiftUI renders what the stage
holds.

### 3.2 The Stage: a typed DOM

Every `el.append(h('div.meta', ...))` in the web becomes `stage.append(.meta(...))`. The mapping is a
table, so the web recorder (3.8) emits the same ops from the same calls.

| Web | Stage |
|---|---|
| `screen(...classes)` (fade out W560, fade in .55 s) | `show(_ scene: SceneSpec) async throws` |
| `el.append(h('div.meta'))`, `h('p')`, `h('h1')`, `h('div.note')`, `h('a')`, seal, hexagram, ring, plate | `append(_ element: Element)` |
| `say(el, text, {cls, stagger})` and its `.done` | `say(_ text: String, style: VoiceStyle, stagger: Int) async throws` |
| `vanish(el, ms)` | `vanish(_ target: Slot, ms: Int) async throws` |
| `hint`, `holdHint` | `hint(_ text: String, after: Int, forHold: Bool)` |
| `tap(el, {text, delay})` | `tap(label: String, hintAfter: Int) async throws` |
| `choose([[btn, value]...])`, `clicked(btn)` | `choose(_ options: [Option<V>]) async throws -> V` |
| `hold(el, {ms, accumulate})` | `hold(_ spec: HoldSpec) async throws -> HoldOutcome` |
| text inputs built in opening, asking, lamp | `field(_ spec: FieldSpec) async throws -> String` |
| `haze(canvas, need)`, `knot(canvas)` | `clear(_ canvas: Interactive, need: Double) async throws` |
| `embers`, `flare`, `dissolveToPoint`, `scattered`, `startDust` | `effect(_ fx: Effect) async throws` |
| `wait(ms)` | `pace.wait(ms)` (Task.sleep, scaled; a cancellation point) |

`SceneKind` has one case per web screen builder (gate, arrival, breath, take, warmClose, birth,
invite, doors, shadows, tell, confirm, declined, plan, theirStar, turn, reading, clearing, mark,
lampRoom, paywall, shop, notice, help, keeping, resting, sanctuary, quiet), covering screens S1-S25 of
map-flow-front.md (its screens table names the builder of each). Two implementations:
- `LiveStage` [E]: `@MainActor`, owns `StageModel` (`@Observable`: scene, elements, revealed
  sentences, pending input). Each awaited primitive parks one continuation; a tap, hold end or field
  submit resumes it. Pacing follows ui.js: `say` done after W(60 + (k - 1) x stagger + 800) for k
  sentences; tap armed after a raw 350 ms, hint after 2,400 ms scaled; Reduce Motion halves waits and
  fades; network timeouts never scale.
- `ScriptedStage` [F]: answers from a scenario, waits zero, appends every op to a `Transcript`.

`StageContractTests` [E] run the same op sequences against both and assert the same resolutions and
the same cancellation behaviour.

### 3.3 The journey, ported

```swift
// StillburnFlow/Journey.swift: web/js/main.js
@MainActor public final class Journey {
  public let stage: any Stage, api: any ServerAPI, shop: any Shop, store: any PhoneStorage
  public let clock: any WallClock, lunar: any LunarSource, pace: Pace, haptics: any Haptics
  public let account: Account

  public func run(invite: String?) async throws {
    var me = try? await api.me()
    if me == nil { try await Opening.gate(self, invite: invite); me = try await api.me() }
    account.update(me)
    var saved = store.load()
    if let lamp = saved.lamp { try await Lamp.nightly(self, lamp); saved = store.load() }
    var chart = saved.chart, warm = saved.warm
    if chart == nil {
      try await Opening.arrival(self)
      let b = try await Opening.breath(self), t = try await Opening.take(self)
      warm = Warm(bucket: b.bucket, ms: b.ms, object: t.object, first: t.first, switched: t.switched)
      try store.patch { $0.warm = warm }                                   // checkpoint C1
      try await Opening.warmClose(self)
      let c = try await Opening.birth(self)
      try store.patch { $0.chart = c }; chart = c                          // checkpoint C2
      Task { try? await api.profile(.init(mansion: c.natal, guardian: c.guardian)) }   // never the birth date
    }
    if saved.invited != true {
      try await Opening.inviteGuardian(self, chart: chart!, warm: warm ?? Warm())
      try store.patch { $0.invited = true }                                // checkpoint C3
    }
    while true {
      switch try await askAndRead(chart: chart!, warm: warm ?? Warm()) {
      case .again: continue
      case .rested: try await Lamp.sanctuary(self)
      case .crisis(let caughtHere):
        if caughtHere { await api.event(.crisis(where: .phone)) }
        try await Help.crisis(self)
      case .done: return
      }
    }
  }
  func askAndRead(chart: Chart, warm: Warm) async throws -> AskOutcome   // main.js askAndRead, line for line
}
```

Step files mirror the modules: `Opening` (gate, arrival, breath, take, warmClose, birth,
inviteGuardian), `Asking` (doors, shadows, tell, confirm, declined, planAhead, theirStar), `Reading`
(turnAndRead, showReading), `Clearing` (clearing, clearAgain), `Marks` (giveMark, showMark),
`Lamp` (firstLamp, resting, nightly, seventh, returnVow, letGo, tend, giveToLamp, shop, sanctuary,
archive), `Paywall` (lampsLeft, lampFor), `Consent` (beforeTelling, notice), `Help` (crisis),
`Keeping` (openKeeping). Where the app differs from the web preview on purpose, the code says so with
a `// native:` comment that names an entry in `NativeDeviations.swift` (3.8). The known ones:
`lampFor` and `shop` buy with StoreKit instead of the preview gift; the invitation arrives by typed
code or link instead of `?i=`; `history.replaceState` has no counterpart; help lines use the
storefront country.

### 3.4 Who owns what

| State | Owner | Lifetime |
|---|---|---|
| `SavedState` (chart, warm, invited, lamp, past) | `PhoneStore`; written only by Journey steps, at the web's seven `local.set` points | on the phone |
| In-flight matter: door, shadow, her words, plan, reading before the lamp | local variables of the step functions, as on the web | memory only; lost on kill, as on the web |
| Account: `me`, wallet, AI notice state, `appAccountToken` | `Account` (`@Observable @MainActor`), refreshed by `api.me()` | memory; the server is the truth |
| What is on screen | `StageModel` | memory |
| Session token | `TokenStore` (4.3) | Keychain |

The seven checkpoints: C1 warm, C2 chart, C3 invited (main.js); C4 lamp lit (lamp.js 42), C5 tended
(369), C6 vow answered (154), C7 closed into `past` (263). Server first, phone second, as one
`Commit` that cancellation cannot split:

```swift
public enum Commit {
  /// Runs `server`, then `local`, in an unstructured task the journey's cancellation does not reach.
  @MainActor static func serverThenPhone<T: Sendable>(_ server: @escaping @Sendable () async throws -> T,
                                                      phone: @escaping @MainActor (T) throws -> Void) async throws -> T
}
```

A failed lamp call is not an error at C4: `firstLamp` catches any failure and lights the lamp on the
phone with `id: null` ("kept on this phone even if the server missed it"); later calls check
`if (lamp.id)`. `LampRecord.id` is optional for the same reason.

### 3.5 Resume: a later night, or after a kill

`run()` re-derives everything from `SavedState`, like a page reload: a burning lamp goes to
`Lamp.nightly`, which asks `NightRouter.entry` what tonight is; no chart means the opening; not invited
means the invitation again; otherwise the doors. Anything between checkpoints starts again from the
last one, exactly as on the web. Two cases the web cannot meet and the app can:
- Killed between the server's 201 for the lamp and C4: on the next launch `me` reports a lit lamp that
  the phone does not hold. The reading never left the phone, so it cannot be restored. Proposed: follow
  whatever the web does on 409 `lit`, and list this as open question Q7.
- Killed mid-tend: tend is idempotent on the server for the same day (`already: true`), so nightly
  runs again and rests if the server says already.

### 3.6 The clock and time travel

```swift
public protocol WallClock: Sendable { func now() -> Date; func zone() -> TimeZone }   // not `Clock`: that is Swift's
public struct SystemClock: WallClock { /* Date(), TimeZone.autoupdatingCurrent */ }
```

All day logic takes the instant and the zone from the journey's clock, never from the system. Tests
use `FixedClock` (settable instant and zone). DEBUG builds add `TravelClock` (offset + zone override)
and `DebugTravelPanel` (triple tap on the meta line): +1 night, +6 nights, set 21:30, set 03:59 and
04:01 around the boundary, switch zone, reset. While a lamp burns, travel only goes forward (going back
makes negative gaps the web never sees). Both types sit inside `#if DEBUG`; `ios/test.sh` builds
release and fails if `nm` finds `TravelClock`, `DebugTravelPanel` or the gift route in the binary.
The real server checks days (lamp within 2 days, restate within 1, tend 0-14 days after sealing,
close windows), so travel beyond that needs FakeServer or server change S13 (dev relax).

### 3.7 Cancellation and the background

- The journey runs in one `Task` owned by `AppModel`. Every awaited Stage primitive and `pace.wait`
  is a cancellation point (`withTaskCancellationHandler` resumes the parked continuation with
  `CancellationError`).
- Going to the background cancels nothing. Coming back (`scenePhase == .active`):
  `Resume.check(since:)` cancels the journey and calls `run()` again from `SavedState` when the civil
  day changed while away, or when the app was away more than 30 minutes; otherwise everything
  continues where it was, and a hold in progress resets to empty (her thumb left the glass).
- The day turning while she is in the foreground cancels nothing: like the web, a night computes
  `today` once at its start, and the server's day windows absorb it.
- `Commit` runs are never cancelled; their result is saved even if the journey restarts. Network
  calls outside a commit may finish after cancellation; their results are dropped.

### 3.8 Flow parity: transcripts

- `ios/tools/record-web.mjs` [F] copies web/js to a temp folder, swaps ui.js, api.js, fx.js and
  glyphs.js for `web-stubs/` (same exports; `h()` returns a recording proxy; each primitive logs the
  op of the 3.2 table and answers from the scenario; `api` answers from FakeServer fixtures; `Date` is
  fixed by the scenario), then runs main.js under `jsc -m` with `TZ` set (Apple ICU, as the fixtures)
  and prints the transcript as JSON lines, collected by Node into
  `Tests/StillburnFlowTests/Transcripts/<scenario>.jsonl`.
- `ScriptedStage` + `FakeServer` + `FixedClock` produce the same format in Swift. `TranscriptTests`
  compares op kinds, texts and choices in order (timings and pure effects ignored), modulo
  `NativeDeviations.swift`: each entry names the scenario point, the web op, the app op and the reason.
- Time box: one day. If the stubs fight the DOM code, drop the recorder and write transition tests
  from the screens table of map-flow-front.md and the states table of map-flow-back.md instead.

---

## 4. Phone storage

- **File.** `Application Support/Stillburn/state.json`, the Swift form of localStorage `stillburn.v1`.
  Written whole and atomically (`Data.write(options: [.atomic, .completeFileProtection])`), folder
  excluded from backup (`isExcludedFromBackup`), so the birth date and the matter never ride a cloud
  backup. Cost: a new phone starts with no chart and no lamp (Q6). Only the foreground app touches it.
- **Shape.** Field names exactly as the web keeps them, so a web state and an app state are the same JSON:

```swift
public struct SavedState: Codable, Sendable, Equatable {
  public var schema: Int = 1
  public var chart: Chart?          // natal, guardian, and the birth date exactly as opening.js birth() keeps it
  public var warm: Warm?            // bucket, ms, object, first, switched
  public var invited: Bool?
  public var lamp: LampRecord?      // id?, night, lastDay, lastAt, vow?, reading
  public var past: [PastLamp]?      // day, outcome: what stays after a lamp closes
}
public protocol PhoneStorage: Sendable {
  func load() -> SavedState
  @discardableResult func patch(_ change: (inout SavedState) -> Void) throws -> SavedState   // local.set
  func wipe() throws                                                                         // local.clear
}
```

  `FilePhoneStore` guards the file with `OSAllocatedUnfairLock` (iOS 16+; `Mutex` needs iOS 18).
  `MemoryPhoneStore` for tests.
- **Versions.** Decoding is lenient (unknown keys ignored, missing keys nil). `Migrations.migrate`
  turns an older `schema` into the current one before decoding. A file that will not decode is moved
  to `state.broken-<time>.json` on the phone and the app starts fresh; the token is untouched.
- **Never leaves the phone, enforced by types and tests:**
  - The birth date: no request type has a field that can carry it; `ProfileRequest` is
    `{mansion, guardian}`.
  - Words given to the lamp at night: held in a local `let` inside `giveToLamp`, checked by
    `Safety.flagsCrisis` and dropped; never written, never sent; the `night` event carries `gave: Bool`.
  - Her words for the matter go to restate and reading only after the AI notice is accepted and only
    to `<API_BASE_URL>`; they are not written to the phone either (the lamp keeps the restated line,
    as on the web).
  - `PrivacyTests` [B] runs every scenario with `RecordingAPI` and fails if any request body or header
    contains the birth date in any format (`1990-05-17`, `1990`, `May 17`), any gift text, or any
    reading or restate call while consent is off.
- **Settings.** No user data in `UserDefaults`; only DEBUG toggles there.
- **Account deletion.** After `POST /api/account/delete` answers, wipe `state.json`, the token and any
  cache, and go back to the gate.

---

## 5. Server and store

### 5.1 The client

- Start from scratchpad `swift/StillburnAPIContract.swift` (wire types, lenient enums, `ServerError`,
  `SessionToken`) and the 54 bodies in `contract-fixtures/` (decode tests).

```swift
public protocol ServerAPI: Sendable {
  func health() async throws -> HealthResponse
  func startSession(invite: String?) async throws -> UserDTO          // POST /api/session (201 + token)
  func me() async throws -> MeResponse
  func consent(_ r: ConsentRequest) async throws -> ConsentDTO
  func profile(_ r: ProfileRequest) async throws                      // mansion and guardian only
  func restate(_ r: RestateRequest) async throws -> RestateResult     // 5 shapes
  func reading(_ r: ReadingRequest) async throws -> ReadingResult     // 3 shapes; 402 after crisis or decline
  func lightLamp(_ r: LampRequest) async throws -> LampLitResponse    // 201; 409 lit; 402
  func tend(_ r: TendRequest) async throws -> TendResult
  func close(_ r: CloseRequest) async throws -> CloseResponse
  func verify(_ r: VerifyRequest) async throws -> VerifyResponse      // POST /api/iap/verify
  func event(_ e: FunnelEvent) async                                  // fire and forget, never throws
  func deleteAccount() async throws
  #if DEBUG
  func gift() async throws -> GiftResponse                            // POST /api/lamp/gift, preview only
  func logout() async throws                                          // tests
  #endif
}
public actor APIClient: ServerAPI {
  public init(base: URL, tokens: any TokenStore, transport: any HTTPTransport = URLSessionTransport())
}
```

- **Wire rules** (map-server-contract): `Authorization: Bearer <token>`; the token is read once from
  the 201's `Set-Cookie: sb_session=<43-char base64url>`; ephemeral `URLSession`, cookies never stored
  (`httpShouldSetCookies = false`, accept policy never); no `Origin`; `Content-Type: application/json`
  on every POST (415 otherwise); error bodies `{error, reason?}` mapped by `ErrorMap` to `ServerError`.
- **Base URL.** `StillburnAPIBaseURL` in Info.plist, filled from the untracked `ios/Config/Local.xcconfig`
  (and the release config the lead keeps outside the repo); `<API_BASE_URL>` in docs. Tests pass the
  URL of the local server they started.
- **Session on iOS.** `SessionBootstrap.ensure(invite:)`: token present -> `me`; 401 -> drop the token
  and go to the gate. The gate takes a typed code (the web gate has the same `input.code` field) or a
  link if D2 picks links. App Review
  needs a way in without a code: server change S2 (session without invite) or a reviewer code in the
  review notes (Q4).
- **Retry** (`RetryPolicy`, per route): `me`, `tend(day)`, `close(day)`, `event`: three tries,
  0.5/1.5/4 s, on transport errors and 5xx. `restate`, `reading` (model cost): one retry, only when no
  response arrived. `lightLamp`: retry on transport errors (the server's 409 `lit` rules out a second
  lamp); any final failure keeps the lamp on the phone with no id, as the web does. `verify`: retry
  until answered; the transaction stays unfinished meanwhile. 429 is shown, never retried in a loop.
  Timeouts: 20 s per request, 30 s for restate and reading (the server falls back to its prewritten
  lines when the model is slow); never scaled by Pace.
- **Offline.** Steps keep the web's behaviour: `lampsLeft` returns nil and `lampFor` goes on (the lamp
  is kept on the phone); a failed reading says the web's quiet line with a retry tap. A 402 is never
  shown from a cached state: the shop appears only on a real 402 or a real wallet of zero.
- **Notice version (S1).** If `me.ai.version` is not the version the app was built with, treat AI as
  off and show the notice again.

### 5.2 StoreKit 2

```swift
public struct LampPack: Sendable, Equatable, Identifiable { public let id: ProductID; public let lamps: Int; public let displayPrice: String }
public enum BuyOutcome: Sendable, Equatable { case credited(balance: Int), pending, cancelled, failed(String) }
public protocol Shop: Sendable {
  func packs() async -> [LampPack]                                   // [] if canMakePayments is false or loading fails
  func buy(_ pack: LampPack, accountToken: UUID) async -> BuyOutcome
  func settleUnfinished() async                                      // launch and every foreground
  func startListening()                                              // Transaction.updates, from launch
}
```

- Products `stillburn.lamp.one` (1 lamp) and `stillburn.lamp.three` (3 lamps), consumables. Prices
  from `Product.displayPrice`; the names and notes from copy.js `VOW.packs`.
- `buy` uses `product.purchase(options: [.appAccountToken(token)])` with the token from `me`; buy
  buttons stay disabled until `me` has it. `.success(.verified(t))`: POST `/api/iap/verify` with
  `signedTransaction: result.jwsRepresentation`; on 200, `await t.finish()` and refresh the wallet.
  `.pending` (Ask to Buy): the pending line, back to the screen. `.userCancelled`: back.
- `finish()` on 400 `purchase` and on 403 `account`: the maps disagree (Q3). Until decided: finish
  only on 200; keep the rest unfinished and retry on the next foreground.
- No Restore button (consumables). `AppStore.canMakePayments == false`: no buy buttons; the web's
  preview-off note.
- Where the shop appears, as the web: `Paywall.lampFor` (a new matter, wallet zero, after "This is
  it", before the lot) and `Lamp.shop` (after a returned vow, and only then). Never at the tying of a
  lamp, never at night 7's "not yet", never between the reading and its lamp. No subscription screen.
- Tests without Xcode: `FakeShop` for flow walks; for the server path, `LocalServer` starts the real
  server with a test root made by `server/test/helpers/apple.js` (`APPLE_ROOT_CA_PATH`,
  `APPLE_BUNDLE_ID`, `APPLE_ENVIRONMENTS`), and `ShopTests` post transactions signed by that helper to
  `/api/iap/verify`. Real sandbox purchases wait for Xcode (7.6).

### 5.3 Notifications and haptics

- Notifications: none unless D23 says yes. If yes: local only (`UNUserNotificationCenter`), scheduled
  on the phone for the lamp's usual evening, generic words (nothing of her matter on the lock screen),
  no push and no server change.
- Haptics: `@MainActor protocol Haptics { func play(_ e: HapticEvent) }`, events
  `touch, holdFull, release, seal, tick, warn`; iOS through `.sensoryFeedback` and
  `UIImpactFeedbackGenerator`, macOS no-op. Mapped: hold start soft, hold full rigid, seal success,
  haze and knot strokes selection ticks.

---

## 6. Visual layer

Everything follows map-look.md (tokens, type, layouts, motion, assets, reference shots in scratchpad
ref/).

- **Root.** `RootView` = `ZStack`: `GroundLayer` (gradient) / `DustLayer` (TimelineView + Canvas,
  haze .55) / `SceneView` (switch on `StageModel.scene.kind`) / `ParticleLayer` (`.blendMode(.plusLighter)`)
  / `GrainLayer` (tiled grain, opacity .06) / sheet layer (keeping, notice, help).
- **Tokens.** `Theme.Palette` uses the web's CSS token names; `Fonts` registers Cormorant Garamond
  (regular, italic), Inter, JetBrains Mono, Noto Serif Devanagari from `Bundle.module` with
  `CTFontManagerRegisterFontsForURL`; `FluidType.size(min:max:width:)` mirrors the CSS clamps; compact
  layout when the height is 700 pt or less.
- **Screen families and their parts:**
  - Voice screens (`say` + `tap`): `VoiceBlock` splits with the web's sentence pattern
    `[^.!?]+[.!?]+["'’”]?|[^.!?]+$`, reveals sentence by sentence (layered copies with per-sentence
    opacity; `TextRenderer` is iOS 18 only), inside `BalancedText`, a `Layout` that balances line
    lengths like `text-wrap: balance`.
  - Choices (doors, shadows, take, answers, vow, shop): `ChoiceStack`, primary and quiet buttons.
  - Holds (breath, light the lamp, tend): `HoldPad` = `DragGesture(minimumDistance: 0)` with its own
    timer for `accumulate`, a progress ring, haptics.
  - Text (tell, birth, their star, gift to the lamp, code): `PaperField`; the birth entry as the web
    lays it out.
  - Sky and ring: `MansionRing` (Canvas; `ring({natal, small, labels})`).
  - Clearing: `HazeCanvas` (wipe; cleared share counted on a 64x64 grid against `need`),
    `KnotCanvas` (trace to untie), `Particles` (embers, flare, dissolve to a point, scatter, the old
    Sparks and burn-without-holding).
  - Glyphs: `Glyphs.seal`, `Glyphs.hexagram`, object glyphs from glyphs.js path data; the seal rings
    pre-rendered from ref/assets.
  - Lamp room: `LampFlame` (TimelineView + Canvas), night count; guardian: `GuardianPlate`.
- **Determinism for snapshots.** All randomness through `FXRandom(seed:)`; animated views read the
  frame time from `@Environment(\.frameTime)`; the snapshot tool sets it, the app leaves it live.
- **Accessibility.**
  - Every gesture has an `accessibilityAction` that completes the same step: "Hold the light",
    "Clear the haze", "Untie the knot", "Give it to the lamp".
  - VoiceOver gets the whole say text at once (no reveal wait) and a clear label on each glyph and
    plate; glyphs that only decorate are hidden.
  - Dynamic Type: the type scale is fixed by design, so text follows `@ScaledMetric` up to a cap and
    the screen scrolls past it instead of clipping; `A11yTests` render the largest size and fail on
    truncation.
  - Reduce Motion: Pace.reduced (waits and fades halved), particles become fades, haze and knot still
    work. Reduce Transparency: no grain.
  - Contrast: meta and quiet text at least 4.5:1 on the ground, checked from the palette in `A11yTests`.

---

## 7. Testing on this Mac without Xcode

### 7.1 The toolchain, in `ios/test.sh`

```sh
export DEVELOPER_DIR=/Library/Developer/CommandLineTools        # Xcode.app is present, license not accepted
export SDKROOT="$DEVELOPER_DIR/SDKs/MacOSX26.5.sdk"             # the default 27.2 SDK breaks the @State macro
CLT="$DEVELOPER_DIR"
F=(-Xswiftc -F -Xswiftc "$CLT/Library/Developer/Frameworks"
   -Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing"
   -Xlinker -F -Xlinker "$CLT/Library/Developer/Frameworks"
   -Xlinker -rpath -Xlinker "$CLT/Library/Developer/Frameworks"
   -Xlinker -rpath -Xlinker "$CLT/Library/Developer/usr/lib")
node tools/gen-core.mjs --check && tools/sync.sh --check
(cd StillburnKit && swift build "${F[@]}" && swift test "${F[@]}" --parallel)
(cd StillburnKit && swift run "${F[@]}" stillburn-walk --all --fake)
(cd StillburnKit && swift run "${F[@]}" StillburnSnapshots --out ../.snapshots)
python3 check-screens.py .snapshots                            # works only with DEVELOPER_DIR set, as above
(cd StillburnKit && swift build -c release "${F[@]}" &&
  ! nm .build/release/StillburnSnapshots | grep -Eq 'TravelClock|DebugTravelPanel' &&
  ! strings .build/release/StillburnSnapshots | grep -q '/api/lamp/gift')
```

swift-testing only (XCTest is not in the CLT). `--real` walks and long fuzz runs are separate
commands (`test.sh --real`, `test.sh --fuzz`).

### 7.2 Unit and parity tests

| Target | What | Bar |
|---|---|---|
| StillburnCoreTests | 13 fixture files; traps (2.4.3); generated tables (patterns compile, totals, no animals, bija match); manifest; inventory; lints (no `Date()` etc.) | 100% of fixture cases |
| StillburnCoreTests DifferentialTests | oracle fuzz for safety, bounds, copy functions, lot, skeleton, tonight, nights | 100,000 cases per function, zero differences; `stillburn-parity --zones all` for zone-bound ones |
| StillburnServicesTests | decode the 54 contract bodies; client rules (bearer, no cookies, content type, no origin); error map; retry matrix with `StubTransport`; LocalServer for every route incl. verify | every route, every documented status |
| StillburnFlowTests | NightRouter table (gap, evening, night, vow); each step against ScriptedStage; resume at C1-C7; cancel and resume rules; privacy; transcripts vs web | every scenario of 7.3 |
| StillburnKitTests | Stage contract (Live vs Scripted); layout math (FluidType, BalancedText, compact); a11y actions exist for every gesture component | |

### 7.3 Headless walks: `stillburn-walk`

- One walk = Journey + `ScriptedStage` + `FixedClock` + a server: `--fake` (`FakeServer`, an actor
  that keeps the contract's rules: wallet, first lamp free, 402 and 409, day windows, crisis and
  decline through the same Swift Safety and Bounds, prewritten lines from the contract fixtures) or
  `--real` (`LocalServer`: `node server/src/server.js` with `PORT` (a free loopback port), `DB_PATH`
  (temp), `PRINT_INVITE` to read an invitation from its output, `PREVIEW_FREE_LAMPS` for the gift path,
  no model settings so the server uses its prewritten lines, the test Apple root from 5.2).
- Scenarios are generated from `Scenarios/Matrix.swift` [F]: 4 doors x their shadows x route (knot,
  when, between with and without their star) x consent (accept, refuse, notice version lag) x crisis
  at tell, confirm, reading and the night gift x the 6 decline kinds x paywall (wallet zero: buy one,
  buy three, later, cancelled, pending, cannot pay) x nights 1-7 (missed nights, same, earlier, later
  evening; worse, better, same; clear again) x vow yes (return, shop, later) and vow no (let go) x
  night 7 "not yet" x sanctuary, keeping, account deletion x offline at each server call x kill at
  C1-C7 x day turning while away. Pairwise reduction keeps it near 300 walks; the seven-night spine is
  walked in full for every remedy.
- Every walk checks: no Han character, no animal word, no `undefined`, `null`, `NaN`, `{` or `}` in
  any text; every `say` ends with sentence punctuation; every scene has a way on; `SavedState` decodes
  after every op; server calls in an allowed order; privacy (4); the seven nights reach a close.
- `--real` covers what the real server can do within its day windows (session, consent, profile,
  restate, reading, lamp, one tend, close, verify, delete); the full seven nights against the real
  server wait for S13 or a server clock override.

### 7.4 Snapshots: `StillburnSnapshots`

- `Catalog.swift` lists every SceneKind with its variants: say mid-reveal and done; hold at 0, 50,
  100%; haze at 0 and 60%; lamp nights 1-7 lit and resting; paywall with and without prices, pending;
  help for each country; notice; errors; Reduce Motion; the largest text size.
- Rendered with `ImageRenderer` at 402x874 (safe area top 62, bottom 34) and 375x667 (top 20, bottom
  0), scale 2, into `ios/.snapshots/<size>/<scene>-<variant>.png`, plus `contact-<size>.png` grids
  (CoreGraphics), `compare-<scene>.png` beside the web reference shot in scratchpad ref/ when one
  exists, and `texts.json` (every string on every frame, for the lints).
- What ImageRenderer will not show truthfully: `TextField` editing state, materials and blur, some
  blend modes, real safe areas (simulated with padding), live TimelineView motion (one frame by
  `frameTime`). Those are checked in the simulator later.

### 7.5 Mechanical checks (`check-screens.py`, LintTests)

- No Han characters (`[\u2e80-\u2fdf\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]`) in generated Swift,
  NativeCopy, `texts.json` and every bundled resource.
- No animal words outside the allowed lot idioms, in the same places.
- Banned words of the old skin and the old model: lot tube, censer, incense, shrine, yellow paper,
  brush, subscription, subscribe, daily reading, horoscope, zodiac.
- No pinyin in screen text: the internal pinyin keys (`KW_ORDER`, trigram keys) must not appear in
  `texts.json`.
- Palette and fonts: no `Color(red:` and no font names outside `Theme.swift` and `Fonts.swift`.
- Sources: no `import JavaScriptCore` outside the oracle; no `Date()`, `Calendar.current`,
  `TimeZone.current`, `Locale.current` outside SystemClock and TimeText; no URL literals but
  `<API_BASE_URL>` and `<WEB_BASE_URL>` lookups; no `print` of user text.

### 7.6 What waits for Xcode and the simulator

Once the user has accepted the Xcode license: building the app target for iOS 17+, running in the
Simulator (this environment has a simulator tool), StoreKit with `Stillburn.storekit` and then
sandbox, Keychain and file protection on iOS, keyboard and safe areas, haptics, links, VoiceOver and
Dynamic Type for real, frame rate of the canvases on the smallest phone, App Store Connect products,
TestFlight. Everything else above runs today.

---

## 8. Work split

### 8.1 Day 0: the lead commits the interfaces (half a day)

`Package.swift` with all targets; `StillburnCore/Interfaces/*.swift` exactly as below;
`Model/SavedState.swift` with `Chart`, `Warm`, `LampRecord`, `PastLamp` in the web's field names; a
first `Generated/Enums.swift` written by hand with the enums the interfaces use (`Door`, `ShadowKey`,
`GuardianKey`, `WarmObject`, `ProductID`), which stream A's generator then owns and must reproduce
case for case; bodies `fatalError("stream X")` where needed; `ios/test.sh` green on the empty
skeleton. Streams branch from that commit; nobody changes an interface without the lead.

```swift
// Interfaces/Time.swift
public struct CivilDate: Hashable, Comparable, Codable, Sendable { public var y: Int; public var m: Int; public var d: Int }
public protocol WallClock: Sendable { func now() -> Date; func zone() -> TimeZone }
public struct Pace: Sendable {
  public var speed: Double                      // 1 normal, 0.5 reduce motion, 0.12 fast, 0 instant (tests)
  public func wait(_ ms: Int) async throws      // Task.sleep(for: .milliseconds(ms x speed))
}

// Interfaces/Lunar.swift
public struct LunarDate: Hashable, Codable, Sendable { public var year: Int; public var month: Int; public var day: Int }
public protocol LunarSource: Sendable { func lunarOf(_ c: CivilDate) -> LunarDate }

// Interfaces/Storage.swift
public protocol PhoneStorage: Sendable {
  func load() -> SavedState
  @discardableResult func patch(_ change: (inout SavedState) -> Void) throws -> SavedState
  func wipe() throws
}
public protocol TokenStore: Sendable { func read() -> String?; func write(_ token: String) throws; func delete() throws }

// Interfaces/Stage.swift
public enum SceneKind: String, Codable, Sendable { case gate, arrival, breath, take, warmClose, birth, invite, doors, shadows,
  tell, confirm, declined, plan, theirStar, turn, reading, clearing, mark, lampRoom, paywall, shop, notice, help, keeping,
  resting, sanctuary, quiet }
public struct SceneSpec: Sendable, Equatable {
  public var kind: SceneKind; public var top: Bool = false
  public var night: Int? = nil; public var lit: Bool = false; public var guardian: GuardianKey? = nil
}
public enum VoiceStyle: String, Sendable { case voice, small, line, whisper }
public enum Slot: String, Sendable { case voice, meta, note, row, glyph, all }
public enum Element: Sendable, Equatable {
  case meta(String), title(String), paragraph(String), note(String)
  case link(text: String, detail: String?, url: URL)
  case seal(bija: String, small: Bool), hexagram(lines: [Int], moving: Int?), object(WarmObject)
  case ring(natal: Int, small: Bool, labels: Bool), plate(GuardianKey), lamp(night: Int, lit: Bool)
  case packs([LampPack])
}
public struct Option<V: Sendable & Hashable>: Sendable { public var label: String; public var value: V; public var quiet: Bool = false; public var enabled: Bool = true }
public struct HoldSpec: Sendable { public var ms: Int; public var accumulate: Bool = false; public var hint: String? = nil }
public struct HoldOutcome: Sendable, Equatable { public var ms: Int }
public enum FieldKind: String, Sendable { case matter, date, gift, code, name }
public struct FieldSpec: Sendable { public var kind: FieldKind; public var prompt: String; public var submit: String; public var maxLength: Int }
public enum Interactive: String, Sendable { case haze, knot }
public enum Anchor: String, Sendable { case lamp, voice, plate, seal, centre }
public enum Effect: Sendable { case embers(Anchor, count: Int), flare(Anchor, radius: Double, ms: Int),
  dissolve(from: Anchor, to: Anchor, ms: Int), scatter(Anchor, count: Int), dust(Bool) }
@MainActor public protocol Stage: AnyObject {
  func show(_ scene: SceneSpec) async throws
  func append(_ element: Element)
  func say(_ text: String, style: VoiceStyle, stagger: Int) async throws
  func vanish(_ slot: Slot, ms: Int) async throws
  func hint(_ text: String, after: Int, forHold: Bool)
  func tap(label: String, hintAfter: Int) async throws
  func choose<V: Sendable & Hashable>(_ options: [Option<V>]) async throws -> V
  func hold(_ spec: HoldSpec) async throws -> HoldOutcome
  func field(_ spec: FieldSpec) async throws -> String
  func clear(_ canvas: Interactive, need: Double) async throws
  func effect(_ fx: Effect) async throws
  func open(_ url: URL)
}

// Interfaces/ServerAPI.swift, Shop.swift, Haptics.swift: as in 5.1, 5.2, 5.3.
```

### 8.2 Streams (each a sub-session with cwd = the stillburn repo, its own branch and worktree)

| Stream | Owns (only these files) | Needs | Acceptance |
|---|---|---|---|
| **A Core and parity** | ios/tools/{gen-core, core-schema, make-fixtures, fixture-engine, bundle-oracle, lunar-table}.mjs, sync.sh; Core/{Generated, Rules, Words, Safety, Where}; TestSupport/Oracle, Fixtures.swift; StillburnParity; StillburnCoreTests | day 0 | `sync.sh --check` clean; all 13 fixture files pass; 100k fuzz cases per function with zero differences; parity across all zones; no animal words, no Han in generated code; no JavaScriptCore outside the oracle |
| **B Flow** | Flow/** (Journey, Account, Steps, Pure, PhoneStore, Pace, Commit, Resume, TravelClock); Core/Model; TestSupport/{FixedClock, MemoryPhoneStore}; StillburnFlowTests | day 0; A's verbs (stubs until they land) | every scenario walks to its end on FakeServer; transcripts match the web or a named deviation; resume at C1-C7; cancel rules; PrivacyTests green; NightRouter table complete |
| **C Services and store** | Services/**; Core/Wire; TestSupport/{FakeServer, RecordingAPI, LocalServer, FakeShop}; StillburnServicesTests; Stillburn.storekit | day 0 | 54 contract bodies decode; every route against LocalServer with each documented status; retry matrix; no cookie stored; verify path with the test Apple root; FakeServer passes the same route tests as the real server |
| **D Visual kit** | Kit/{Design, Effects, Components}; Resources/FX; make-icon.sh | day 0 | kit gallery snapshots beside the ref/ shots reviewed by the lead; every gesture component has its accessibility action; Reduce Motion variants; seeded, repeatable frames |
| **E Screens and app** | Kit/{Host, Screens, App}; ios/Stillburn/**; Stillburn.xcodeproj; Config; StillburnKitTests | D's components, B's Journey (ScriptedStage until then) | a view for every SceneKind; StageContractTests green (Live = Scripted); DEBUG travel panel; scene phase handling; app builds in Xcode once the license is accepted |
| **F Harness** | StillburnSnapshots, StillburnWalk, TestSupport/{ScriptedStage, Transcript, Scenarios}; ios/tools/record-web.mjs, web-stubs/; check-screens.py; test.sh; Tests/StillburnFlowTests/Transcripts | day 0; B and E for full runs | `test.sh` one command, green; about 300 walks; snapshots of every catalog entry at both sizes with contact sheets; web transcripts for the scenario spine (or the fallback tests) |

Integration order: day 0 interfaces; A, C, D in parallel at once; B from day 1 against stubs, then
A's verbs; F from day 1 (ScriptedStage, scenarios, recorder), full walks when B lands; E when D's
components land; the lead merges into one integration branch at least daily and keeps `test.sh`
green. Merge order when two land the same day: A, C, B, D, E, F.

Rough sizes: A 1,300 hand-written Swift + 3,000 generated + 800 JS; B 2,500; C 1,200; D 1,800;
E 2,500; F 1,200 Swift + 400 JS.

Rules for every stream: never write a host, address, key or deploy detail into code, comments or
commits; run `ios/test.sh` before handing back; strings change only in web/js (then sync) or in
NativeCopy.swift; report deviations from the web in `NativeDeviations.swift`, not in prose.

---

## 9. Risks and open questions

### 9.1 Risks

1. **Flow port fidelity.** About 2,000 lines of DOM-bound flow JS are rewritten by hand; it is the
   largest manual surface. Mitigation: same names and order, transcripts, the scenario matrix.
2. **Lunar divergence** between Chrome and Apple (2.6), near-term window 2027-02-06 to 03-07.
3. **Regex semantics.** The rewrite covers `\w \b \d \s $ .` and ASCII `i`; a future web pattern
   with lookbehind of unbounded length, named groups or the `v` flag fails generation on purpose.
4. **Case mapping and Unicode.** `NSString.lowercased` matches JS on the cases tested; the oracle
   keeps checking with Greek, Turkish and combining-mark inputs.
5. **The web keeps moving.** Every web change costs a sync and possibly a port; the manifest makes it
   loud, not cheap.
6. **Snapshots are not the device.** ImageRenderer misses blur, some blend modes, text editing and
   real safe areas; the simulator pass is required before any release.
7. **StoreKit untested end to end** until Xcode runs; FakeShop and the test Apple root cover the
   server half only.
8. **Server changes the app needs**: S1 (notice version), S2 (session without an invitation, for App
   Review), S13 (dev relax for seven-night runs on the real server); S3 and S9 per map-requirements.
9. **Backups.** Excluding state.json from backup keeps the birth date on the phone, and loses the
   chart and a burning lamp on a new phone; the wallet survives only while the session token does.
10. **App Review beyond this design.** The shared-core choice adds no review risk (no JS ships). The
    product itself may meet guideline 4.3(b) (fortune telling is a saturated category) and the
    crisis and age-gate checks (18+); that is the lead's and GTM's to plan, noted here only so it is
    not mistaken for a JSC question.
11. **Performance on the smallest phone.** Dust, particles and grain together; budget 300 particles,
    dust at 30 fps, check in the simulator and on a device.
12. **The Xcode license.** Until the user accepts it, every tool needs `DEVELOPER_DIR` set; a session
    that forgets it sees exit 69 from swift, git and python3.

### 9.2 Open questions for the lead

- Q1 Lunar option A or B (2.6).
- Q2 Session token in the Keychain (this design; the contract map) or a container file (the
  requirements default, D3).
- Q3 `finish()` on 400 `purchase` and 403 `account`: the maps disagree; this design finishes on 200
  only until decided.
- Q4 App Review entry: server change S2, or a reviewer invitation in the review notes (D2).
- Q5 Evening reminders (D23): none, or local notifications only.
- Q6 Keep state.json out of backups (birth date never leaves the phone) or allow device-only
  encrypted backups.
- Q7 A lamp lit on the server but lost on the phone (killed between 201 and save, or a new phone):
  what she sees.
- Q8 Whether the web transcript recorder is worth its one-day box, or the map-table transition tests
  are enough.
- Q9 Native strings that have no web twin (StoreKit states, permission text): who writes them, and do
  they go back into copy.js.
- Q10 A DEBUG-only "paste a web state" import (same JSON as stillburn.v1) to reproduce a web state in
  the app: allowed, given it moves the birth date by hand between two of her own devices?
