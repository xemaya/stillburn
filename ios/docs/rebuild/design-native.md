# Stillburn native: architecture of the SwiftUI rebuild

Proposal of 2026-12-10, for the lead and the Swift sub-sessions. The angle is idiomatic SwiftUI state:
- The flow is a set of explicit states and events, run by a pure reducer.
- Each screen family has one view and one `@Observable` view model.
- Parity with the web prototype is proved by tests, not by copying the JavaScript's shape: generated tables, fixture rows from the real web modules, reducer tables, walk transcripts, and runs against the real server code.

Inputs, all in this folder:
- The six maps, cited by short names: `map-requirements.md` (req), `map-flow-front.md` (front), `map-flow-back.md` (back), `map-logic-words.md` (words), `map-server-contract.md` (contract) and `map-look.md` (look). "front S17" means section S17 of the front map.
- The prototypes: `swift/StillburnAPIContract.swift`, `tools-proposal/` (fixture generator), `fixtures-preview/`, `contract-fixtures/`, `ref/` (68 web renders) and `ref-src/`.
- The repository, on branch `move-star` at 10ea427, read and never changed.

Placeholders used here: `<API_BASE_URL>`, `<PUBLIC_SITE_URL>`, `<BUNDLE_ID>`, `<TEAM_ID>`, `[PROVIDER]`, `[PRICE_1]`, `[PRICE_3]`. The repository is public. No host, address, key, account or vendor name appears in this document, and none may appear in code, config or commit messages.

---

## 0. In one page

1. **Targets.** A chain of libraries: `StillburnCore` (Foundation only: the wire types, rules, words, safety checks, the flow reducer and the phone's state), then `StillburnPlatform` (URLSession, the session token, StoreKit 2, files and the outbox), then `StillburnKit` (SwiftUI). Beside them sit test support, a headless walker, a snapshot renderer and a macOS preview window. `StillburnKit` keeps its path, because the web serves the fonts and plates from its `Resources` folder.
2. **Parity by generation.** Every static string and data table in `web/js/{copy,rules,safety,bounds}.js` is generated into Swift. Only the 33 copy functions and the rule algorithms are written by hand, and each is checked row by row against fixtures that the real web modules make under JavaScriptCore. `--check` and a hash test fail when the web changes and Swift does not follow.
3. **The flow has two levels.** A pure `FlowReducer.reduce(&state, event, env) -> [FlowEffect]` owns every branch, checkpoint and server call. Family view models run the web's choreography (`say`, `tap`, `hold`, `choose`) through a `Beats` protocol, and each returns exactly one outcome per step.
4. **One owner for each kind of state.** `FlowStore`, held in `@State` at the root, owns the flow and is the only writer of the phone's file. Family models own only what is on screen. Her told words live in memory until the first lamp is lit; the night's gift never reaches the store.
5. **Resume** from the web's checkpoints (`warm`, `chart`, `invited`, `lamp`, `past`), deciding again at launch, on return to the foreground and at the 04:00 turn. Going to the background cancels the running beats, and the step replays from its top.
6. **Time** is injected: `Now` (the wall clock and zone, which DEBUG time travel can shift), `Pace` (1, or .5 with Reduce Motion, or .12 in DEBUG fast mode) and `Timers`. Network budgets never scale with pace.
7. **Phone storage.** One JSON file shaped like `localStorage['stillburn.v1']`, plus `"v"`, with complete file protection and excluded from backup, and a separate outbox for tends, closes, the profile and events. Nothing goes in UserDefaults.
8. **Server.** One `StillburnAPI` protocol: an ephemeral, cookie-less HTTP client that sends a Bearer token, and an in-memory mock with the server's rules. Tests also run the client against the real server code on this Mac, with a temporary DB, a stand-in model and a stand-in App Store.
9. **Store.** Two consumables, using the `appAccountToken` from `/api/me` and `/api/iap/verify`; one merged table says when to call `finish()`. No notifications.
10. **Testing on this Mac.** swift-testing suites for parity and the reducer; headless walks of every branch and all seven nights, against the mock and the real local server; PNG snapshots of every state at 402×874 and 375×667, with contact sheets; mechanical checks for Han characters (in text, and by OCR on images), the zodiac, prices and banned props.
11. **Xcode.** Xcode 27.2 with the iOS 27.2 SDK is in `/Applications` (dated 10:50 today), but its licence is not accepted and no iOS simulator runtime is installed. Until the user accepts the licence, every `/usr/bin` developer tool, git, python3 and swift included, stops at the licence prompt, so the scripts set `DEVELOPER_DIR=/Library/Developer/CommandLineTools` (7.1, 7.7, R4).
12. **Work split.** A spine commit by the lead first; then six streams with disjoint files (rules and words, flow engine, network and store, look kit, front screens, back screens); then lead integration.

---

## 1. Package layout

### 1.1 Package.swift

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StillburnKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "StillburnKit", targets: ["StillburnKit"])],
    targets: [
        .target(name: "StillburnCore"),
        .target(name: "StillburnPlatform", dependencies: ["StillburnCore"]),
        .target(name: "StillburnKit", dependencies: ["StillburnCore", "StillburnPlatform"],
                exclude: ["Resources/guardians.json"],     // kept for data/guardians.json; not shipped
                resources: [.process("Resources")]),
        .target(name: "StillburnTestSupport", dependencies: ["StillburnCore", "StillburnPlatform"]),
        .target(name: "StillburnWalkKit", dependencies: ["StillburnKit", "StillburnTestSupport"]),
        .executableTarget(name: "StillburnWalk", dependencies: ["StillburnWalkKit"]),
        .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnWalkKit"]),
        .executableTarget(name: "StillburnDesk", dependencies: ["StillburnKit"]),   // macOS window, a DEBUG aid
        .testTarget(name: "StillburnCoreTests", dependencies: ["StillburnCore", "StillburnTestSupport"],
                    resources: [.copy("Fixtures")]),
        .testTarget(name: "StillburnPlatformTests", dependencies: ["StillburnPlatform", "StillburnTestSupport"],
                    resources: [.copy("ContractFixtures")]),
        .testTarget(name: "StillburnKitTests", dependencies: ["StillburnWalkKit"]),
    ],
    swiftLanguageModes: [.v6]
)
```

Dependency rules. The checker enforces them (7.6).

- **`StillburnCore` imports Foundation only.**
  - Not allowed: SwiftUI, StoreKit, URLSession, `Date()`, `TimeZone.current`, `Calendar.current`, `Locale.current`, UserDefaults and os logging.
  - Everything it needs from the world arrives as arguments (`FlowEnv`) or events, so every rule and branch is testable here.
- **`StillburnPlatform`** adds URLSession, StoreKit, Security, Network and file I/O. It never imports SwiftUI.
- **`StillburnKit`** adds SwiftUI. Views reach Platform only through `FlowStore`.
- **iOS-only code** sits in files named `*+iOS.swift`, inside `#if os(iOS)`, each with a macOS stand-in. So `swift build` on this Mac type-checks everything else (req E9). The checker lists these files; they are the "not compiled here" set in 7.7.
- **Swift 6 language mode everywhere.** `FlowStore`, models, `Beats` and views are `@MainActor`. A target may fall back to `.swiftLanguageMode(.v5)` only with an entry in section 9.

### 1.2 Files

Each entry ends with the stream that owns it (8.2). "Spine" means the lead commits it first.

```
ios/StillburnKit/
  Package.swift                                                    spine
  Sources/StillburnCore/
    Wire/Wire.swift              the prototype's wire types, ServerError, FunnelEvent, SessionToken;
                                 its enums are removed (they come from Keys)                   C
    Wire/NetFailure.swift        offline | timeout | server(ServerError) | decoding             spine
    Model/Keys.generated.swift   Door ShadowKey Block Grade Remedy WarmObject GuardianKey NightKind
                                 Act Route DeclineKind Special (raw value = the JS key)         A
    Model/CivilDate.swift        y/m/d; dayKey; adding(days:); days(from:to:); weekday          A
    Model/Chart.swift  Model/Lamp.swift    Chart, Warm; KeptLamp, LampReading, PastLamp     spine
    Model/Plan.swift (E)   Model/Reading.swift: Lot, ComposedReading, When, Between, Mark (F)
    Rules/RulesTables.generated.swift  LunarTable.generated.swift                           A
    Rules/Lunar.swift            Lunar.of(_:) -> LunarDate, the only door to the lunar calendar  A
    Rules/Civil.swift            Civil.night(of:in:turnHour:), Civil.nextTurn(after:in:)         A
    Rules/Chart+Rules.swift  Kinds.swift  Lots.swift  Matter.swift  Nights.swift  Moon.swift
          Holiday.swift  Skeleton.swift      (rules.js, one file per concern; signatures in 2.4) A
    Words/Words.generated.swift  `W`, every static string and table of copy.js               A
    Words/Words.swift            the 33 copy.js functions                                     A
    Words/Composed.swift         words composed outside copy.js (words 2.3)                   A
    Words/NativeWords.swift      inline web strings (front App. B), accessibility labels      A (E, F add through A)
    Words/Wrap.swift  Words/JSString.swift   wrap; lowercase with Final_Sigma, JS whitespace, UTF-16 length  A
    Safety/SafetyTables.generated.swift  BoundsTables.generated.swift                        A
    Safety/Safety.swift  Bounds.swift  HelpLines.swift
                                 Safety.normalised/flagsCrisis; Bounds.declineOf; HelpKey     A
    Flow/Step.swift  FlowEvent.swift  FlowEffect.swift  FlowState.swift  FlowEnv.swift     spine
    Flow/FlowReducer.swift       dispatch, lifecycle, overlays, erase, guards                 B
    Flow/Boot.swift              Boot.decide(...), Reconcile.plan(...)                        B
    Flow/Front/OpeningFlow.swift  GuardianFlow.swift  AskingFlow.swift  HelpFlow.swift
               KeepingFlow.swift                                                              E
    Flow/Back/SkyFlow.swift  ReadingFlow.swift  ClearingFlow.swift  MarkFlow.swift
              LampFlow.swift  PurchaseFlow.swift  NightRouter.swift                          F
    Phone/PhoneState.swift  PhoneStore.swift (protocol, MemoryPhoneStore)                  spine
    Phone/Outbox.swift           OutboxItem, OutboxPolicy (pure)                              B
    Time/Now.swift  Pace.swift  Timers.swift                                               spine
  Sources/StillburnPlatform/
    Net/StillburnAPI.swift (spine)  HTTPStillburnAPI.swift  MockStillburnAPI.swift           C
    Session/TokenStore.swift (spine: protocol; C: File, Keychain, Memory)  SessionBootstrap.swift  C
    Phone/FilePhoneStore.swift  OutboxRunner.swift  PhoneWriter.swift                      B
    Store/LampStore.swift (spine: protocol; C: StoreKitLampStore)  FakeLampStore.swift
          PurchaseCoordinator.swift                                                          C
    Device/Storefront.swift  Reachability.swift  BackgroundTask+iOS.swift                    C
    Runtime/FlowRuntime.swift    FlowRuntime.live(config:), .walk(...), .desk(...); AppConfig   B
  Sources/StillburnKit/
    Resources/                   KEEP THIS PATH: Fonts/ Plates/ guardians.json (excluded)
                                 Art/ (new: grain tile, seal rings and disc, @2x and @3x)
    Design/Theme.swift  Typography.swift  Metrics.swift                                     D
    Components/Voice SBButton Hint Meta Orb NightDots Seal ObjectGlyph Glyphs.generated Door
               ShadowCard LotLines SkyRing Plate Haze Eyes KnotCanvas PaperCard MarkCanvas
               GiftField TellBox DateWheels DateWheels+iOS PackRow TickRow CornerWord HelpCard
               BalancedText (.swift)                                                          D
    Effects/FXEngine FXLayer FXAnchors TextToPoints Dust Grain Ground (.swift)               D
    Gestures/HoldGesture PressTimer WipeGesture RingDrag TraceGesture SwipeUp (.swift)       D
    Beats/Beats.swift (spine: protocols, VoiceSlot, PromptState, specs, Person)  LiveBeats.swift (D)
    Screens/Opening/  OpeningScreen OpeningModel GateView ArrivalView BreathView TakeView WarmView
                      BirthView UnderAgeView                                                  E
    Screens/Guardian/ GuardianScreen GuardianModel;  Screens/Help/ HelpScreen HelpModel;
    Screens/Keeping/  KeepingSheet KeepingModel                                               E
    Screens/Asking/   AskingScreen AskingModel DoorsView ShadowsView NoticeView TellView
                      ListeningView ProbeView IsThisView YourWayView SealedView PlanView
                      TheirsView DeclinedView                                                 E
    Screens/Sky/ SkyScreen SkyModel SpinPlan;  Screens/Reading/ ReadingScreen ReadingModel     F
    Screens/Clearing/ ClearingScreen ClearingModel BurnAct SealAct UntieAct LampAct SendOffAct
                      CallBackAct                                                             F
    Screens/Mark/ MarkScreen MarkModel MarkImage;  Screens/Purchase/ PurchaseScreen PurchaseModel  F
    Screens/Lamp/ LampScreen LampModel LampRoomView RestingView VowView                       F
    Stage/StillburnRoot StageView ScreenHost OverlayHost FailureView PrivacyCover (.swift)   lead
    Debug/TimeTravel TimeTravelPanel DebugMenu (.swift; each file inside #if DEBUG)           lead
  Sources/StillburnTestSupport/ FixtureJSON TestClock ManualNow (spine)  VirtualScheduler (B)
                                LocalServer Live (C)
  Sources/StillburnWalkKit/     WalkRunner InstantBeats ScriptedPerson Scenario Transcript
                                Invariants ModelHost (B);  Scenarios/Front* (E)  Back* (F)  Golden (lead)
  Sources/StillburnWalk/main.swift       run scenarios, write transcripts                     B
  Sources/StillburnSnapshots/main.swift  gallery, states, contact sheets, vs-web, OCR, icon    D
  Sources/StillburnDesk/main.swift       the app in a 402×874 macOS window (DEBUG aid)       lead
  Tests/StillburnCoreTests/     Fixtures/ (generated) Parity/ Golden/ (A)  Flow/Engine* Phone/ (B)
                                Flow/Front* (E)  Flow/Back* (F)
  Tests/StillburnPlatformTests/ ContractFixtures/ (54 + INDEX.json) Contract/ HTTP/ Purchase/ Live/ (C)
  Tests/StillburnKitTests/      Beats/ Components/ Snapshots/ (D)  Models/Front* (E)  Models/Back* (F)
                                Walks/ (B, E, F)
```

### 1.3 Outside the package

| Path | What it is | Origin |
| :--- | :--- | :--- |
| `ios/tools/make-fixtures.mjs`, `engine.mjs` | parity fixtures; the worker runs under JavaScriptCore | this folder's `tools-proposal/`; the default `--out` becomes `Tests/StillburnCoreTests/Fixtures` |
| `ios/tools/make-words.mjs`, `words-schema.mjs` | write every `*.generated.swift`; the schema maps each export to a Swift shape | new; reuses `engine.mjs` (new parts `words`, `tables`) |
| `ios/tools/jsregex.mjs` | translates JS patterns (no `u` flag) into ICU patterns with the same meaning (2.4) | new |
| `ios/tools/serve-local.mjs` | the real server handler on 127.0.0.1 (7.1) | new; reads `server/src/*` and `server/test/helpers/*` without changing them |
| `ios/tools/ref/` | headless-Chrome renders of the web screens, into `ios/.ref/` | this folder's `ref-src/` |
| `ios/test.sh`, `ios/snap.sh`, `ios/walk.sh` | tests and checks; snapshots and sheets; walks (7.1) | `test.sh` adapted; the others new |
| `ios/check-screens.py` | the mechanical checks of 7.6 | adapted |
| `ios/Config/Base.xcconfig`, `Secrets.example.xcconfig` | `SB_API_BASE_URL = $(SB_API_BASE_URL_SECRET)`, `SB_PUBLIC_SITE_URL`, `SB_SESSION_POLICY`; placeholders only | new, tracked |
| `ios/Config/Secrets.xcconfig` | the real `<API_BASE_URL>` | untracked |
| `ios/Stillburn.xcodeproj`, `ios/Stillburn/` | the app shell (see 1.4) | adapted |
| `.gitignore` | `ios/.snapshots/`, `ios/.ref/`, `ios/.walks/`, `ios/Config/Secrets.xcconfig`, `ios/StillburnKit/.build/` | lines added |

How the server address reaches the code (req E5):
- In the app: a partial `ios/Stillburn/Info.plist` holds `SBAPIBaseURL = $(SB_API_BASE_URL)`, merged into the generated plist. `AppConfig.load(from: .main)` reads it.
- On this Mac: `StillburnDesk`, the walker and the live tests read `SB_API_BASE_URL`, or the info file that `serve-local.mjs` writes.
- Release builds refuse plain `http`. Local networking is allowed in Debug only.

### 1.4 The old code: keep, adapt or delete

| Old part | Verdict | Notes |
| :--- | :--- | :--- |
| `Package.swift` | adapt | the targets of 1.1; same name, path and platforms |
| `Resources/Fonts` (4 variable fonts, OFL texts) | keep | same path; the web serves them; the OFL texts ship |
| `Resources/Plates/*.jpg` | keep | same path; the web serves them; better masters wanted (Q15) |
| `Resources/guardians.json` | keep the file, exclude it from the bundle | `data/guardians.json` links to it; the bija syllables now come from `copy.js GUARDIANS` |
| `Resources/Book`, `Compass`, `Sanctuary`, `Ward` | delete | unused; `Sanctuary/censer.png` is a banned prop |
| `Core/AppStore.swift` | delete | replaced by `FlowStore` + `PhoneState`; the UserDefaults keys `sb.*` need no migration (never shipped) |
| `Core/Almanac.swift` | replace | the `CivilDate` idea survives; the `Branch` enum names animals and goes; `Lunar.of` replaces `natalBranch` |
| `Core/Mansions.swift` | delete after the port | names and stars come from `rules.js` (straight apostrophe in "Orion's Belt"); `essence` was placeholder copy |
| `Core/Guardian.swift` | adapt into `Components/Plate.swift` | plate loading stays; fields come from `W.GUARDIANS`; `zodiacSigns` and `signsLabel` go |
| `Core/Readings`, `Evenings`, `EveningReminder`, `Membership`, `AppStoreSubscriptions` | delete | no daily reading, no subscription, no reminder (D23) |
| `Design/Theme.swift` | adapt | see the note below this table |
| `Design/Ornaments.swift` | adapt | keep `CentredGlyph` only |
| `Design/AppIconArt.swift` | delete | the old gilt look; the icon is open (look 7.9) |
| `Sanctuary/DustField.swift` | adapt into `Components/Haze.swift` | .55 threshold, 24×32 grid, brush max(26, 10 % of width), grey .93 with 140 blobs |
| `Sanctuary/GuardianPlate.swift` | adapt into `Components/Plate.swift` | remove `scaleEffect(1.055)` and `PlaceholderEngraving`; add the eyes |
| `Sanctuary/SanctuaryScreen`, `ShrineArt`, `ShrineCard`, `Smoke`, `SpeechListener` | delete | banned props; no voice (D24); keep only the `interactiveDismissDisabled` idea |
| `Ward/WardScreen.swift` | mine it, then delete | `Sparks` → `FXEngine.embers` with the web's numbers; `burnWithoutHolding` → the accessibility path for holds |
| `Book/*`, `Compass/*`, `Keeper/*`, `Onboarding/*`, `Shell/AppShell.swift` | delete | the old product; Keeper's Restore button goes (consumables restore nothing) |
| `Tests/CoreTests.swift` | adapt | keep the dust-coverage cases for `Haze`; the rest becomes parity tests |
| `Tests/MembershipTests.swift` | delete | |
| `StillburnSnapshots/main.swift` | adapt | sizes 402×874 (T 62, B 34) @3 and 375×667 (T 20, B 0) @2; states from walks (7.5) |
| `ios/test.sh`, `ios/make-icon.sh` | adapt | `DEVELOPER_DIR`, `SDKROOT` 26.5, `-plugin-path`, the `--check`s, the live switch; the icon is rendered via `StillburnSnapshots --icon` |
| `ios/check-screens.py`, `docs/design/screen-checker.md` | adapt | the rules of 7.6; `AUDITED` becomes the new folders |
| `ios/Stillburn.xcodeproj` | adapt | see the note below this table |
| `ios/Stillburn/StillburnApp.swift` | adapt | a thin `@main` showing `StillburnRoot(runtime: .live(config:))`; no `EveningReminder` |
| `PrivacyInfo.xcprivacy` | adapt | no tracking; collected types per req 2.6; no UserDefaults reason |
| `Stillburn.entitlements` | keep (empty) | In-App Purchase is a capability, not an entitlement key |
| `Stillburn.storekit` | rewrite | two consumables at `[PRICE_1]` and `[PRICE_3]`; the subscription group goes |
| `Assets.xcassets` | keep AccentColor `#C8372D`; replace AppIcon later | |
| `ios/README.md` | rewrite | how to build, test, snapshot and walk |
| repository-root `AGENTS.md` | flag, do not edit here | it describes the old product (Q16) |

Notes on two rows:
- **`Design/Theme.swift`:** rename the palette (night = the old urushi; pearl `#EAE6DD` = the old ivory; mint = the old "pearl"); drop gilt; the meta style is 10.5 pt, .22 em tracking, pearl at .40; keep `Color(hex:)` and `SBFont` registration; drop `LacquerBackground`, `MetaRow`, `QuietLink` and `stillburnDateLine`.
- **`ios/Stillburn.xcodeproj`:** keep `GENERATE_INFOPLIST_FILE`, portrait, dark, iPhone only and iOS 17; remove the microphone and speech-recognition usage strings (no voice); add `ITSAppUsesNonExemptEncryption = NO`, `NSPhotoLibraryAddUsageDescription` (copy pending, Q8), the partial `Info.plist` (1.3) and the `Config/*.xcconfig` base configurations; raise `SWIFT_VERSION` from 5.0 to 6.

---

## 2. Behaviour and copy parity with `web/js`

### 2.1 The rule

Swift is written the Swift way, and the web is the oracle. Three mechanisms prove parity, strongest first:
1. **Generated, never typed:** every static string and data table.
2. **Fixture rows:** every pure function, over its whole domain or a seeded sample. The rows are made by the real web modules running under JavaScriptCore.
3. **Behavioural checks:** reducer tables copied from the maps; walk transcripts; request bodies and event sequences checked against the real server code.

### 2.2 What is generated, and what is written by hand

| Source | Generated file | Shape |
| :--- | :--- | :--- |
| `copy.js` static exports (36 objects or arrays, 3 strings) | `Words/Words.generated.swift` | `public enum W`, one nested enum or typed table per export: `W.ASK.sealed`, `W.GUARDIANS[.acala]`, `W.LOTS[34]`, `W.NIGHT_ASK[.hollow]`, `W.CRISIS.lines[.US]`. Every literal is explicitly typed, which keeps the type-checker fast |
| Key sets: `DOORS`, `SHADOWS`, `BLOCK_NAMES`, `GRADES`, `REMEDY_KEYS`, `OBJECTS`, `GUARDIAN_KEYS`, `KIND_NAMES`, `ACT_VERBS`, `DECLINES` | `Model/Keys.generated.swift` | `enum Door: String, Codable, CaseIterable, Sendable` and so on. The raw value is the JS key, so JSON round-trips with the web and the server |
| `rules.js` tables (see the note below) | `Rules/RulesTables.generated.swift` | `enum T` with typed arrays |
| Apple's lunar months for 1900–2100 (the `months` rows of `calendar.json`) | `Rules/LunarTable.generated.swift` | one packed `String` literal of 2,489 rows, decoded once |
| `safety.js` lists: `HARMLESS`, `PHRASES`, `DANGER`, `GUARDED`, `ABSENT`, `WISHES`, `NEGATORS` | `Safety/SafetyTables.generated.swift` | `[String]` and small structs |
| `bounds.js` `RULES` | `Safety/BoundsTables.generated.swift` | `[DeclineRule(kind:pattern:unless:)]`, patterns translated by `jsregex.mjs` |
| `glyphs.js` `OBJECT_SVG`, `asking.js` `STARS_SVG` | `Components/Glyphs.generated.swift` | `Path` builders from the SVG path data (look App. C) |

The `rules.js` tables are: `MANSIONS`, `MANSION_STARS`, `MONTH_OPENS`, `KIND_BY_REMAINDER`, `SWEET_DEW`, `DIAMOND_PEAK`, `RAKSHASA`, `TRIGRAMS`, `KING_WEN`, `GENERATES`, `OVERCOMES`, `GRADES`, `SHADOWS`, `BLOCK_NAMES`, `OBJECT_REMEDY`, `LOOSEN_TARGETS`, `ACT_NIGHTS`, `GOOD_BETWEEN`, and `GUARDIAN_BY_BRANCH`, renamed `guardianByYearIndex`.

Written by hand, each tested against fixture rows:
- the 33 copy functions, in `Words.swift`;
- the words composed outside copy.js (words 2.3), in `Composed.swift`: `compose`'s `dateLabel`, `blockName`, `verdict` and `guardianLine`; `markFor`; the stamp; the invitation line; the opener;
- every rule algorithm;
- `Safety.normalised`;
- the inline strings, in `NativeWords.swift`.

The generator's contract:
- **A header line** carries the sha256 of each source and of the generated body. The checker rejects a body that no longer matches, i.e. a hand edit.
- **No silent drift.** An export the schema does not know fails generation ("add it to words-schema.mjs"). A removed export becomes a Swift compile error.
- **Strings survive the trip.** Every non-ASCII scalar is written as a Swift unicode escape, so the Devanagari, the IAST and U+00B7 survive any editor. Apostrophes stay U+0027.
- **Animal words in copy are legitimate.** The lots "The Tiger's Tail" and "The Ram at the Fence", and the block "Two Tigers, One Bowl", are not her year's animal. The zodiac rule (7.6) is about her year.

### 2.3 Fixtures and the parity suites

The fixtures are the files of words 5.2: 13 files plus `meta.json`, 3.6 MB (0.32 MB gzipped).
- They go into `Tests/StillburnCoreTests/Fixtures/` and are committed.
- `FixtureJSON` and `expectRows` (words 5.3) live in StillburnTestSupport.
- Each `@Test` walks every row and reports the count of differences and the first eight.

| Suite (`Parity/`) | Tests | Fixture |
| :--- | :--- | :--- |
| `CalendarParity` | `mansionEveryDay`, `lunarMonths`, `specialAndHoliday`, `guardianByYear`, `dayKeyArithmetic` | calendar |
| `KindsParity`, `LotParity` | `kindsAndBetween`; `castLotDomain`, `matterNumber`, `lotFor` | kinds, lots |
| `NightsParity`, `TonightParity` | `lampNights`, `loosen`, `whenToAct`; `tonightOf`, `tonightLineFlagSpace` | nights, tonight |
| `ReadingParity` | `composeReading`, `markOf`, `markFor`, `remedyAndBlock`, `shadowOf` | readings |
| `WordsParity` | `staticWords`, `wordFunctions`, `generatedIsFresh`, `nativeWordsMatchWeb` | copy |
| `CivilParity`, `MoonParity` | `civilNight(zone:)` over the 11 zones; `moon` | civil, moon |
| `SafetyParity`, `BoundsParity` | `crisisCheck`, `normalised`; `declines` | safety, bounds |
| `HelpParity`, `GlyphParity` | `helpLinesFromCopy`, `storefrontMapping`; `objectPaths`, `bijaScalars`, `sealGeometry` | copy, glyphs |
| `Golden/GoldenVectors` | `oneMatter` (back 8.1), `whenSpeakNights` (8.2), `opener` (8.3), `civilNewYork` (8.4), `wrap` (8.5), `fiveCharts` (front D.3) | values in the test |

Notes on three of these:
- **`generatedIsFresh`** compares the sha256 of the current `web/js/*.js` (found relative to `#filePath`) with the generated headers. A plain `swift test` therefore fails when the web changed and nobody regenerated.
- **`nativeWordsMatchWeb`** checks that every `NativeWords` string tagged `.web` still occurs as a literal in its named `web/js` file.
- **`where.json` is not used.** The app takes the country from the storefront (2.6).

### 2.4 Porting rules

Each rule below has fixture rows that fail when it is broken.

- **Regex translation.** The JS regexes run without the `u` flag. `jsregex.mjs` rewrites:
  - `\w` → `[A-Za-z0-9_]`, `\d` → `[0-9]`, and `\b`/`\B` → ASCII lookarounds;
  - `\s` → the JS whitespace set: tab, LF, VT, FF, CR, space, U+00A0, U+1680, U+2000–U+200A, U+2028, U+2029, U+202F, U+205F, U+3000 and U+FEFF. It does not include U+0085 or U+200B;
  - `.` → any UTF-16 unit except LF, CR, U+2028 and U+2029.

  It refuses any construct it cannot translate exactly. `NSRegularExpression` then matches on UTF-16, as JS without `u` does.
- **Hand-ported string code** (`normalised`, `unLeet`, `matterNumber`) works on `unicodeScalars`, never on `Character`s. `\p{L}\p{N}` is tested per code point. `JSString.lowercase` applies Final_Sigma as `toLowerCase` does.
- **Lengths and word counts.** The limits (Tell 600, your way 240, gift 90) count UTF-16 units after trimming, as the server and `maxlength` do. Word counts split on the JS whitespace set.
- **Arithmetic and formatting.**
  - `Moon.age` uses `truncatingRemainder`, which matches `fmod`.
  - Times are formatted by hand: `h % 12 == 0 ? 12 : h % 12`, two-digit minutes, an ASCII space before AM or PM. `DateFormatter` may insert U+202F.
  - `article()` matches uppercase vowels only.
- **Calendars and days.**
  - Gregorian with an explicit `TimeZone` argument, always; never `Calendar.current`.
  - The civil night turns at 04:00 in absolute time: subtract 14,400 s, then take the local date.
  - `arrivalLine` takes hour and weekday numbers, never a `Date`.
- **Signatures.** Every rule takes explicit inputs. For example:
  - `Rules.mansion(of: CivilDate) -> Int`, `Rules.yearIndex(of: CivilDate) -> Int`;
  - `Rules.tonight(natal:sealed:today:loosen:actDay:markDay:) -> Tonight`;
  - `Rules.whenToAct(natal:sealed:act:) -> ActPick?`;
  - `Rules.guessDoor(hour:weekday:) -> Door`.

  The app layer alone supplies `.now` and the zone.
- **Small trap:** "Orion's Belt" keeps its straight apostrophe; the old Swift had a curly one.

### 2.5 The calendar

- **The divergence.** Apple's ICU and the ICU in Chrome and Node disagree on 447 days between 1900 and 2100 (words 4). Apple agrees with the Hong Kong Observatory, and the JSC fixtures match Foundation on all 73,414 days.
- **Proposal for the app.** `Lunar.of(_:)` reads a bundled table generated from JavaScriptCore output, so it equals Apple's ICU today on every day, and an iOS update with a newer ICU can never move a user's mansion. Foundation's Chinese calendar appears only in the test `lunarTableMatchesFoundation`, which, run on a simulator, is also the canary for a moved iOS ICU. This changes nothing in the web.
- **Open question for the web (Q1):** should `rules.js` read the same table (words 4.4, option B)? It changes the web the user is testing. Until then, Chrome differs from the app for births in the listed windows, and for nights sealed 2027-02-06..03-07.

### 2.6 Help lines and country

- **The data.** `W.CRISIS.lines` and `W.CRISIS.emergency` are generated. The `tel:` and `sms:` URLs are used exactly as copy.js writes them. All of it is bundled, so the help page works offline and with no account (E12).
- **`HelpKey.resolve(storefront:region:) -> HelpKey`** is pure:
  - The storefront `USA`/`GBR`/`CAN`/`AUS`/`IRL`/`NZL` maps to `.US`/`.GB`/`.CA`/`.AU`/`.IE`/`.NZ`. Any other storefront gives `.other`.
  - With no storefront, the phone's region is used the same way.
  - With neither, the result is `.US` (E16).
- **Inputs.** `Device/Storefront.swift` reads `Storefront.current?.countryCode` and `Locale.current.region` once per launch. The reducer gets the result in `FlowEnv.help`.

### 2.7 Staying in step

- **Before building**, `ios/test.sh` runs `make-words.mjs --check` and `make-fixtures.mjs --check`. Both need this Mac's JavaScriptCore. `generatedIsFresh` catches the same drift inside a plain `swift test`.
- **When the web changes,** the lead regenerates (`node ios/tools/make-words.mjs && node ios/tools/make-fixtures.mjs`) and runs `swift test`. A row that fails after regeneration is a behaviour change in the web: the port follows it, or the lead reports a web bug. Streams never edit generated files.
- **`meta.json`** records the engine, the OS and every source hash, so a stale fixture can be told from a broken port.

### 2.8 Flow parity

1. **Same screens, same order, for the same choices.** Reducer tests encode the web's tables row by row, one named test per row: front §4, back 7.2 (transitions 1–35) and back 7.3 (edge cases 1–19).
2. **Same lines.**
   - The walker records every line each step would say (7.3). Golden scenarios compare their transcripts with lines composed from `copy.json` rows: the 8.1 matter gives its reading parts, and the 8.2 nights give their replies.
   - Optional: the sibling prototype `proto-script/js/dom-shim.mjs` in this folder runs the web's screen scripts under Node with virtual time, and produces timed transcripts. If the lead keeps it, a `TranscriptParity` suite can compare line order per step.
3. **Same server traffic.**
   - The walker records every effect. `EventSequenceTests` assert the funnel order of front 2.5 and back 4.12: arrive, breath, take, birth, wipe, eyes, seal, door, shadow, tell, restate, confirm, plan, turn, reading, clear, mark, lamp, and so on.
   - Live walks send real bodies to the real server code, which rejects malformed ones.
4. **Optional, later.** Drive the web in headless Chrome (`?fast`) and the walker with the same `Scenario`, against two fresh local servers, and compare their rows. Deferred, because the user is testing the web personally.

---

## 3. Flow architecture

### 3.1 Shape

```
 her finger ─▶ family view ─▶ family model.perform(step, beats) ──(one outcome)──┐
                                                                               ▼
 server, StoreKit, timers, scene phase ──(result events)──────────▶ FlowStore.send(event)
                                                                               │
                                          FlowReducer.reduce(&state, event, env)   (pure)
                                                                               │
                     [FlowEffect]: save · api · outbox · timers · buy · erase ◀┘
                        run by FlowStore through FlowRuntime; results come back as events
```

The flow has two levels:
- **The durable flow decides.** It is the `Step` enum, `FlowState` and the reducer, and it holds every branch, checkpoint, request and event. It is pure, `Sendable` and `Equatable`, and is tested without UI.
- **The beats perform.** One `@Observable` model per family runs the step's choreography with the web's timings. It returns the person's outcome, and never decides where the flow goes.

### 3.2 The core types (spine)

```swift
public typealias Gen = Int                                   // bumps on boot decide, re-route and erase

public enum Step: Equatable, Sendable {
    case launching, failure                                  // SHELL, ERR
    case opening(OpeningStep), guardian(GuardianStep), asking(AskingStep), help(HelpStep)
    case purchase(PurchaseStep), sky(SkyStep), reading(ReadingStep), clearing(ClearingStep)
    case mark(MarkStep), lamp(LampStep)
}
public enum Family: Hashable, Sendable { case shell, opening, guardian, asking, help, purchase, sky, reading, clearing, mark, lamp }
public struct StepID: Hashable, Sendable { public var serial: Int }                    // every step change
public struct ScreenID: Hashable, Sendable { public var family: Family; public var serial: Int } // a fresh screen

public struct FlowState: Equatable, Sendable {
    public var step: Step = .launching
    public var stepID = StepID(serial: 0)
    public var screen = ScreenID(family: .shell, serial: 0)
    public var generation: Gen = 0
    public var phone = PhoneState()          // durable; every change is followed by a .save effect
    public var account: MeResponse?          // the last /api/me; memory only
    public var session: SessionState = .unknown       // .unknown .none .joining .ready .offline
    public var matter: MatterDraft?          // her words: memory only, dropped when the first lamp is lit
    public var reading: ReadingDraft?        // the composed reading, until firstLamp saves it in the lamp
    public var overlay: Overlay?             // .keeping(KeepingStep) | .markAgain(Mark)
    public var joins = Joins()               // what a step waits for besides her (3.4)
    public var phase: AppPhase = .active
    public mutating func go(_ s: Step, freshScreen: Bool? = nil)   // bumps stepID, and the screen when wanted
}

public enum FlowEvent: Equatable, Sendable {
    case launched(PhoneState, hasToken: Bool)
    case accountLoaded(Gen, Result<MeResponse, NetFailure>)
    case phaseChanged(AppPhase)
    case nightTurned                          // 04:00 passed while open, or the DEBUG clock moved
    case reachable
    case person(StepID, PersonEvent)          // the one outcome of a step, stamped with that step
    case restated(Gen, Result<RestateResult, NetFailure>)
    case readingAnswered(Gen, Result<ReadingResult, NetFailure>)
    case lampLit(Gen, Result<LampLitResponse, NetFailure>)
    case outbox(OutboxAnswer)                 // tend nights, close states, profile done
    case consentSaved(Gen, Result<ConsentDTO, NetFailure>)
    case timer(Gen, TimerID)
    case sessionJoined(Result<Void, NetFailure>)
    case purchase(PurchaseUpdate)
    case erased(Result<Void, NetFailure>)
}
public enum PersonEvent: Equatable, Sendable {
    case opening(OpeningEvent), guardian(GuardianEvent), asking(AskingEvent), help(HelpEvent)
    case purchase(PurchaseEvent), sky(SkyEvent), reading(ReadingEvent), clearing(ClearingEvent)
    case mark(MarkEvent), lamp(LampEvent), keeping(KeepingEvent)
    case openKeeping, openMarkAgain, closeOverlay
}
public enum FlowEffect: Equatable, Sendable {
    case save(PhoneState)
    case loadAccount(Gen)
    case joinSession(invite: String?)
    case restate(Gen, RestateRequest)
    case reading(Gen, ReadingRequest)
    case lightLamp(Gen, LampRequest, local: UUID)
    case enqueue(OutboxItem.Body)             // tend, close, profile, event
    case consent(Gen, ConsentRequest)
    case startTimer(Gen, TimerID, Duration)   // already scaled where the web scales it
    case cancelTimer(TimerID)
    case buy(ProductID)
    case erase
}
public enum TimerID: Hashable, Sendable { case listeningMinimum, restateBudget, readingDeadline, nightTurn }

public enum FlowReducer {
    public static func reduce(_ s: inout FlowState, _ e: FlowEvent, _ env: FlowEnv) -> [FlowEffect]
}
public struct FlowEnv: Sendable {
    public var now: Date, zone: TimeZone
    public var pace: Pace                     // only for waits the reducer starts (the Listening minimum)
    public var features: Features             // compile-time switches (req D7)
    public var help: HelpKey
    public var noticeVersion: String          // W.AI_NOTICE.version, bundled
    public var policy: SessionPolicy          // .invite today; .open after server change S2
    public var isRelease: Bool
}
```

Family types are declared in the spine as shells and filled in by their streams in their own files: `OpeningStep`/`OpeningEvent` and the same pair for each family, `KeepingStep` and `PurchaseUpdate`.

The spine also fixes each family's entry points, so that one stream can hand over to another without touching its files: `OpeningFlow.enter`, `AskingFlow.enterDoors`, `HelpFlow.enter(_:from:_:)`, `SkyFlow.enter`, `LampFlow.enter`, `PurchaseFlow.gate`, `NightRouter.entry(lamp:chart:now:zone:)`.

### 3.3 Steps by family

| Family: view and model | `Step` cases | Web screens | New screen |
| :--- | :--- | :--- | :--- |
| shell: `StageView` | `.launching`, `.failure` | SHELL, ERR (front §4) | each |
| opening: `OpeningScreen`, `OpeningModel` | `.gate`, `.arrival(Arrival)`, `.breath`, `.take`, `.warm(lines)`, `.birth(BirthRange)`, `.underAge` | GATE, ARRIVAL, BREATH, TAKE, WARM, BIRTH; `underAge` is native (req 2.4) | each step |
| guardian: `GuardianScreen`, `GuardianModel` | `.wipe(GuardianKey)`, `.eyes`, `.name(lines)`, `.seal` | INVITE-WIPE, -EYES, -NAME, -SEAL | one for all four |
| asking: `AskingScreen`, `AskingModel` | `.doors(Doors)`, `.shadows(Door)`, `.notice(Notice)`, `.tell(Tell)`, `.listening(attempt)`, `.probe(ProbeQuestion)`, `.isThis(line)`, `.yourWay`, `.sealed(GuardianKey)`, `.plan(PlanRows)`, `.theirs`, `.declined(DeclineKind)` | DOORS, SHADOWS, NOTICE, TELL, LISTEN, PROBE, IS-THIS, YOUR-WAY, SEALED, PLAN, THEIRS, DECLINED | each step |
| help: `HelpScreen`, `HelpModel` | `.crisis(HelpKey)` | HELP | each |
| purchase: `PurchaseScreen`, `PurchaseModel` | `.paywall(Paywall)`, `.needsServer`, `.shop`, `.sanctuary` | PAYWALL, SHOP, SANCTUARY; `needsServer` is native (D5b) | each |
| sky: `SkyScreen`, `SkyModel` | `.herStar(SkyIntro)`, `.turn(RingSetup)`, `.lot(LotShown)`, `.waiting` | TURN (back 1.2) | one for all four |
| reading: `ReadingScreen`, `ReadingModel` | `.page(ComposedReading)` | READING (back 1.5) | each |
| clearing: `ClearingScreen`, `ClearingModel` | `.act(Remedy, k: Double, line: String)`, `.after(lines)`, `.again(Remedy, intro: String)` | clearing, clearAgain (back 2) | `act` + `after`: one; `again`: new |
| mark: `MarkScreen`, `MarkModel` | `.give(Mark, lampLit: Bool)` | giveMark (back 3.5) | each |
| lamp: `LampScreen`, `LampModel` | `.first(lines)`, `.resting(Resting)`, `.room(Room)`, `.vow(Vow)` | firstLamp, RESTING, the night room, returnVow (back 4) | one per night; a new room after the help page |
| overlays: `OverlayHost` | `Overlay.keeping(KeepingStep)`, `Overlay.markAgain(Mark)` | KEEP (keeping.js), showMark (back 3.6) | not a screen |

- **The night room** is one `Room {night, lit, phase}`. Its phases are `.opener`, `.ask(NightQuestion)`, `.reply(lines, againNext)`, `.gift`, `.act(lines)`, `.tend`, `.after(lines)`, `.seventh(past: Bool)` and `.answered(lines)`. Through all of them the model keeps the lamp, the slot and the space below it, as the web's `lampRoom` does.
- **`KeepingStep`** is one of `.main`, `.notice`, `.help`, `.eraseConfirm`, `.erasing`, `.erased`, `.eraseFailed` and `.accountCode` (D28).
- **Steps carry resolved lines.** Reducers compose them from `W` and the rules, e.g. `NightScript.reply(cls:answer:tonight:act:)` and `ReadingComposer.compose(...)`. Transcripts, snapshots and the copy lint therefore all see exactly what will be shown.

### 3.4 The reducer

```swift
public static func reduce(_ s: inout FlowState, _ e: FlowEvent, _ env: FlowEnv) -> [FlowEffect] {
    switch e {
    case .person(let id, let outcome):
        guard id == s.stepID else { return [] }            // a late answer from a step that has gone
        return dispatch(&s, outcome, env)                  // to OpeningFlow.reduce ... LampFlow.reduce
    case .restated(let g, let r):
        guard g == s.generation else { return [] }         // its screen is gone (erase, re-route)
        return AskingFlow.restated(&s, r, env)
    // ... every result event: the generation guard first, then the family that owns it
    }
}
```

`Gen` drops results that belong to an earlier decision. `StepID` drops outcomes from screens that are already gone. `GenerationTests` cover both.

**Joins.** When a step waits for her and for something else, `FlowState.joins` records both halves, and the step moves on only when both have settled. Two cases come from the web.

The Listening minimum (front S17), in `AskingFlow` (stream E):

```swift
case (.tell, .told(let text)):
    if Safety.flagsCrisis(text) { return HelpFlow.enter(&s, from: .phone, env) }      // + event crisis {where: phone}
    if let kind = Bounds.declineOf(text) { return AskingFlow.decline(&s, kind, local: true, env) }
    s.matter!.text = text                                     // memory only (4.5)
    s.go(.asking(.listening(attempt: s.matter!.attempt + 1)))
    s.joins = Joins(restate: .waiting, minimum: .waiting)
    var fx: [FlowEffect] = [.startTimer(s.generation, .listeningMinimum, env.pace.scaled(1800)),
                            .startTimer(s.generation, .restateBudget, .seconds(20))]      // never scaled
    if s.aiAllowed(env) { fx.append(.restate(s.generation, s.matter!.restateRequest(today: env.civilNight))) }
    else { s.joins.restate = .fallback }                      // RESTATE_FALLBACK[block], source local
    return fx
// .restated, .timer(.listeningMinimum) and .timer(.restateBudget) (the written line, source template) each fill
// one half; whichever completes the join calls advanceFromListening: crisis -> help, decline -> declined,
// probe -> .probe, otherwise -> .isThis(line).
```

The reading's race (back 1.1), in `SkyFlow` (stream F):
- The request is sent on entering `.sky(.herStar)`, if AI is allowed.
- When she taps the lot:
  - if the answer is already in, the reading is composed at once;
  - otherwise the step becomes `.sky(.waiting)` with `.startTimer(.readingDeadline, .seconds(16))`.
- The answer or the deadline settles the join:
  - the model or template answer is used if it arrived;
  - otherwise the phone's own reading (`blockFor` + `chooseRemedy`, source `offline` or `local`);
  - crisis → help; decline → declined;
  - 402 (stale wallet) → `.purchase(.paywall)` with the matter kept, and after a purchase back to `.sky(.herStar)`.

Network budgets (the reading's 16 s, the restatement's 20 s) never scale with `Pace`. This fixes front 5.1 #1. The waits the web scales are scaled.

### 3.5 Beats: the web's sequential scripts in SwiftUI

| `web/js/ui.js` | Swift |
| :--- | :--- |
| `await screen()` | the reducer moves to a step with a new `ScreenID`; `ScreenHost` fades out .55 s × `pace.fades`, swaps, then fades in. Not a cross-fade (look 4.2) |
| `say(el, text, {stagger}).done` | `try await beats.say(text, in: slot, style:, stagger:)`. Sentences are split with front 1.4's regex. It resolves at 60 + (k − 1)·stagger + 800 ms, scaled |
| `wait(ms)`, `vanish(el, ms)` | `try await beats.wait(ms)` (ms × `pace.waits`); `try await beats.vanish(slot, ms:)` |
| `hint(...)`, `holdHint(...)` | part of the prompt: `TapPrompt(text:hintAfter:)`, `HoldSpec(hint:hintAfter:)` |
| `tap(el, {text, delay})` | `try await beats.tap(prompt)`: armed after 350 ms of real time; the hint shows after `delay` (scaled) |
| `choose([[el, v], …])` | `try await beats.choose([Choice])` returns a `Choice.ID`; the buttons are disabled after use |
| `hold(el, {ms, accumulate, onProgress})` | `try await beats.hold(spec) { p in … }`. Without `accumulate`, release resets to 0. DEBUG fast completes on press |
| `flare`, `dissolveToPoint`, `embers`, `scattered` | `beats.flare`, `beats.dissolve`, `beats.embers`, `beats.scatter`, drawn by `FXEngine` |
| `api.x(...)` or `local.set(...)` inside a script | never in a model. The model returns an outcome; the reducer edits `state.phone` and emits effects |

```swift
@MainActor
public protocol Beats: AnyObject {
    var pace: Pace { get }
    func untilActive() async throws                          // suspends while the app is in the background
    func wait(_ ms: Int) async throws
    func say(_ text: String, in slot: VoiceSlot, style: VoiceStyle, stagger: Int) async throws
    func vanish(_ slot: VoiceSlot, ms: Int) async throws
    func reveal(_ id: RevealID, in set: RevealSet) async throws          // `.fade` blocks, 1.1 s
    func tap(_ prompt: TapPrompt) async throws
    func choose(_ choices: [Choice]) async throws -> Choice.ID
    func hold(_ spec: HoldSpec, progress: @escaping @MainActor (Double) -> Void) async throws
    func type(_ field: FieldSpec) async throws -> String?               // nil: "Not tonight" and the like
    func date(_ spec: DateSpec) async throws -> CivilDate?              // nil: "I don't"
    func breathe(_ spec: BreathSpec) async throws -> Int                // milliseconds held
    func wipe(_ spec: HazeSpec) async throws                            // returns at 55 % cleared
    func openEyes(_ spec: EyesSpec) async throws
    func turnRing(_ spec: RingSpec) async throws -> Double              // release speed, degrees per ms
    func swipeUp(_ spec: SwipeSpec) async throws
    func trace(_ spec: TraceSpec) async throws
    func flare(at: FXAnchor, _ f: Flare)
    func dissolve(_ lines: [String], from: FXAnchor, to: FXAnchor, _ d: Dissolve) async throws
    func embers(along: FXAnchor, at fraction: Double, count: Int)
    func scatter(around: FXAnchor, count: Int) -> ScatterHandle
    func haptic(_ kind: HapticKind)
    func announce(_ text: String)                                       // VoiceOver
}

@MainActor
public protocol FamilyModel: AnyObject, Observable {
    associatedtype S: Sendable
    associatedtype O: Sendable
    func perform(_ step: S, beats: any Beats) async throws -> O         // the step's choreography
    func settle(_ step: S)                                              // its end state, without running it
}
```

There are two implementations of `Beats`:
- **`LiveBeats`** (stream D) drives `PromptState` and `VoiceSlot`. Views render them and resolve them through gestures, using checked continuations that are resumed exactly once and throw `CancellationError` on cancel.
- **`InstantBeats`** (stream B, StillburnWalkKit) takes no time. It answers through a `Person` (7.3) and records every line, prompt, effect and haptic in a `Transcript`.

So the same `perform` code runs on screen, in the walker and in the snapshot catalogue.

An example: the web's `giveToLamp` (back 4.6 step 7; look 4.3), as a phase of the lamp model.

```swift
case .gift:
    guard let words = try await beats.type(.gift(limit: 90)) else { return .gave(.none) }   // "Not tonight"
    if Safety.flagsCrisis(words) { return .gave(.crisis) }            // the words are dropped right here
    try await beats.vanish(slot, ms: 400)
    try await beats.wait(400)
    try await beats.dissolve(Wrap.lines(words, width: 24), from: .slot, to: .orb,
                             .init(color: .giftWarm, ms: 1900, apart: 220))
    beats.flare(at: .orb, .init(color: .giftWarm, radius: 44))
    try await beats.say(W.GIFT.given, in: slot, style: .small, stagger: 1100)
    try await beats.wait(1000)
    return .gave(.given)                                              // no words in the outcome
```

The gift's crisis check runs inside the model, where the words are, and the reducer gets only the verdict. This is deliberate: the night's gift never enters `FlowState`, an event or an effect, so the invariant in 7.4 is mechanical.

Her told words are different (TELL, YOUR-WAY). They go into the restatement and the reading request (with consent), so they reach the reducer, and the reducer runs those safety checks.

### 3.6 Who owns state

| State | Owner | Lifetime | Written to disk |
| :--- | :--- | :--- | :--- |
| step, step ID, screen ID, generation, joins | `FlowStore.state` (`@MainActor @Observable`, `@State` in `StillburnRoot`) | the process | no |
| `PhoneState` (warm, chart, invited, lamp, past) | `FlowStore.state.phone`, written only through `.save` | across launches | `phone.v1.json` |
| her told words, probe answer, rejected lines, matter id, plan, source | `FlowState.matter` (`MatterDraft`) | TELL until the first lamp, or the end of the matter | never |
| the composed reading before the lamp | `FlowState.reading` | until `firstLamp` copies it into `phone.lamp.reading` | then inside the lamp |
| account (`MeResponse`: wallet, consent, AI, lamps, `appAccountToken`) | `FlowState.account` | refreshed at launch, on `.active`, after purchases | never |
| text being typed, revealed sentences, prompts, hold progress, ring angle, haze strokes | the family model | one screen | never |
| the night's gift | a local constant in `LampModel.perform` | until it dissolves | never; never in an event |
| particles; element frames for FX | `FXEngine`, `FXAnchors` (`@State` in `StageView`) | while drawn; per layout | never |
| session token | `TokenStore` | until erase or rejection | `session.v1` |
| queued tends, closes, profile, events | `OutboxRunner` (actor) | until sent or dropped | `outbox.v1.json` |
| StoreKit listener, unfinished transactions | `PurchaseCoordinator` (owned by `FlowRuntime`) | the app's lifetime | StoreKit's own |
| pace (Reduce Motion, fast), scene phase, `runToken` | `FlowStore` | live | never |
| time-travel offset | `TimeTravel` (DEBUG only) | the process | never |

```swift
@MainActor @Observable
public final class FlowStore {
    public private(set) var state: FlowState
    public private(set) var runToken = 0                 // bumps on background and on return: beats restart
    public private(set) var pace: Pace
    public init(runtime: FlowRuntime)
    public func start() async                            // load phone, launched, account, outbox, purchases, 04:00 timer
    public func send(_ event: FlowEvent)                 // reduce synchronously, then run the effects
    public func phaseChanged(_ p: AppPhase)
    public func paceChanged(reduceMotion: Bool)
}
public struct FlowRuntime: Sendable {
    public var now: any Now, api: any StillburnAPI, tokens: any TokenStore, phone: any PhoneStore
    public var outbox: OutboxRunner, timers: any Timers, store: (any LampStore)?
    public var helpKey: @Sendable () async -> HelpKey
    public var base: FlowEnvBase                         // features, policy, release flag, notice version
    public static func live(config: AppConfig) -> FlowRuntime
}
```

### 3.7 The stage

```swift
public struct StageView: View {
    @Environment(FlowStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fx = FXEngine()
    @State private var anchors = FXAnchors()
    public var body: some View {
        ZStack {
            Ground(); Dust()                                         // no hit testing; ignore the safe area
            ScreenHost(step: store.state.step, stepID: store.state.stepID, screen: store.state.screen)
            FXLayer(engine: fx); Grain()
            if let o = store.state.overlay { OverlayHost(overlay: o) }   // opaque, as the web's sheet (look 1.7)
            if phase != .active { PrivacyCover() }                   // the app-switcher picture shows no words
        }
        .coordinateSpace(.named("stage"))
        .environment(fx).environment(anchors)
        .onChange(of: phase) { store.phaseChanged(AppPhase(phase)) }
        .onChange(of: reduceMotion, initial: true) { store.paceChanged(reduceMotion: reduceMotion) }
    }
}
```

`ScreenHost` keeps a `displayed` pair of `(Step, ScreenID)`.
- **The `ScreenID` changes:** it animates opacity to 0 over .55 s × `pace.fades`, swaps the displayed pair, then animates back to 1.
- **Only the step changes:** the step passes straight to the family view, which keeps its model.

There is no `NavigationStack`: the web never pushes and has no back gesture. Every family screen follows this pattern:

```swift
struct LampScreen: View {
    let step: LampStep; let stepID: StepID
    @Environment(FlowStore.self) private var store
    @Environment(FXEngine.self) private var fx
    @Environment(FXAnchors.self) private var anchors
    @State private var model = LampModel()
    var body: some View {
        LampRoomView(model: model)
            .task(id: RunKey(stepID, store.runToken)) {
                let beats = LiveBeats(prompt: model.prompt, fx: fx, anchors: anchors, store: store)
                do {
                    try await beats.untilActive()
                    model.reset(for: step)                          // a replay starts clean
                    let out = try await model.perform(step, beats: beats)
                    store.send(.person(stepID, .lamp(out)))
                } catch {}                                          // cancelled: the next run starts from the top
            }
    }
}
```

The corner word "Privacy & help" sends `.person(stepID, .openKeeping)`. It shows on every screen after the first run (E12).

### 3.8 Resume: launch, a later night, a kill

`Boot.decide(phone:session:policy:now:zone:) -> Step` mirrors `boot()` (front S1–S4), plus the native rules.
- It never waits for the network: the lamp comes from the phone's state.
- The account reconciles when it arrives (5.4).

| Situation | Lands on | Why |
| :--- | :--- | :--- |
| first launch, invitation builds, no token | `.opening(.gate)` | front S2; `SessionPolicy.invite` |
| first launch, open sessions (after S2) | `.opening(.arrival)`; the session joins in the background | req D2 |
| killed before `warm` was saved, or after it but before `chart` | `.opening(.arrival)` | as the web; `warm` is rewritten |
| `chart` saved, `invited` not | `.guardian(.wipe)` | front S10 |
| killed between the doors and the mark, before the first lamp | `.asking(.doors)` | the matter is gone; no server lamp was lit (back 7.3 #16) |
| lamp saved, same civil night | `.lamp(.resting)` | `NightRouter` → `.rest` |
| lamp saved, a later night | `NightRouter.entry`: room, seventh-past, vow, or let go then doors | back 4.6 |
| killed in a night before the tend | that night replays from the opener | back 7.3 #3 |
| killed after the tend | `.lamp(.resting)` | |
| killed during the vow, before archiving / after archiving | the vow replays / `.asking(.doors)` with no shop | back 7.3 #16 |
| back from the app switcher, same night | the same step; its beats replay from the top | `runToken` (3.10) |
| back from the background, or 04:00 passes, on an idle step | `Boot.decide` again; it moves only if the result's screen differs | the web's `resting()` never resolves (front 5.2 #8) |
| a night step before the tend, and the civil night has changed | re-routed through `NightRouter` | the opener speaks of the new night |

- **Idle steps** are `.lamp(.resting)`, `.purchase(.sanctuary)`, `.purchase(.shop)`, `.asking(.doors)` and `.failure`.
- **The asking flow is never interrupted by 04:00.** `sealed` is taken when PLAN begins, and the server accepts a lamp within ±2 days.

### 3.9 Clocks, and DEBUG time travel

```swift
public protocol Now: Sendable { func date() -> Date; var zone: TimeZone { get } }
public extension Now {
    func civilNight() -> CivilDate { Civil.night(of: date(), in: zone, turnHour: 4) }
    func nextTurn() -> Date { Civil.nextTurn(after: date(), in: zone) }
}
public struct SystemNow: Now { … }                 // Date(), TimeZone.current: read only here and in the runtime
public struct Pace: Sendable, Equatable {
    public var waits: Double, fades: Double, holdsOnPress: Bool
    public static let normal  = Pace(waits: 1,    fades: 1,    holdsOnPress: false)
    public static let reduced = Pace(waits: 0.5,  fades: 0.5,  holdsOnPress: false)  // look 4.4, fades halved too
    public static let fast    = Pace(waits: 0.12, fades: 0.12, holdsOnPress: true)   // DEBUG only
    public func scaled(_ ms: Int) -> Duration
}
public protocol Timers: Sendable {
    func start(_ id: TimerID, gen: Gen, after: Duration, fire: @escaping @Sendable () -> Void)
    func cancel(_ id: TimerID)
}
```

- **Who reads which clock.** `Now` is read only by the day logic and the arrival line. Beats sleep on `ContinuousClock` (`TestClock` in unit tests). Timers run on `ContinuousClock` live and on the `VirtualScheduler` in walks. HTTP, StoreKit and the session never see `Now` (contract 3.3).
- **The 04:00 turn.** A `.nightTurn` timer is set to `now.nextTurn()`; it sends `.nightTurned` and re-arms.
- **DEBUG time travel.** `Debug/TimeTravel.swift` and `TimeTravelPanel.swift` are compiled only in DEBUG; `ShiftedNow` adds `TimeTravel.offset`.
  - It opens on a three-finger double tap, or with `-SBTimeTravel YES`, and shows the offset, the civil night and the lamp's state.
  - Its buttons: "Next evening" (21:00 of the next civil night), "+1 hour", "03:59", "Fast" (`Pace.fast`), "Free lamp" (`giftLamp()` on a dev server with the preview switch), and "Reset", offered only when no lamp burns. While a lamp burns it moves forward only. Each move sends `.nightTurned`.
- **Against the real server** (contract 3.3): light the lamp at offset 0; step +1 day per night (the server accepts any forward day up to 14 days after sealing); close at night 7 or later; use a fresh DB per run. Server change S13 would allow lighting at an offset.
- **Release.** `test.sh` builds `-c release` and fails if the symbol `TimeTravel` is present (guideline 2.5.19, req E8). Release has no fast pace and no panel.

### 3.10 Background, foreground and cancellation

- **`.inactive` or `.background`.** `PrivacyCover` covers the stage. `phaseChanged` bumps `runToken`, so SwiftUI cancels the running `.task`: every `say`, `wait`, `hold` and `choose` throws `CancellationError`, holds drop their progress, and `FXEngine.clear()` removes the particles. The new task waits in `beats.untilActive()`, so no beat runs in the background. `OutboxRunner.flush()` runs inside a short `beginBackgroundTask`, in an iOS-only file.
- **Store-owned work continues.** Network effects belong to the store and are not cancelled: a result for the current generation joins as usual, and one for an earlier generation is dropped. Timers keep their `ContinuousClock` deadlines, so after a suspension longer than 16 s the reading's deadline fires on return and the phone's reading is shown, as on the web.
- **`.active` again.** Re-route first if the step is idle, or a night step before the tend (3.8). Otherwise the waiting task runs `model.reset(for:)` and replays the step from its top. Text being typed stays in the model, in memory, because the model outlives the task; it is lost if the app is killed.

---

## 4. Phone storage

### 4.1 `PhoneState`, the Swift `localStorage['stillburn.v1']`

```swift
public struct PhoneState: Codable, Equatable, Sendable {
    public var v: Int = 1
    public var warm: Warm?                   // {bucket, ms, object, first, switched}
    public var chart: Chart?                 // {birth "YYYY-MM-DD", natal, guardian}: the birth date lives only here
    public var invited: Bool?
    public var lamp: KeptLamp?
    public var past: [PastLamp]?             // [{day, outcome}]: only to know whether a lamp is her first
}
public struct KeptLamp: Codable, Equatable, Sendable {
    public var id: String?                   // server id; nil until /api/lamp answers (or never)
    public var local: UUID                   // native: ties queued tends and closes to this lamp
    public var night: Int                    // the tend count (back 4.1)
    public var lastDay: String               // dayKey
    public var lastAt: Int64                 // epoch ms
    public var vow: Vow?                     // "yes" | "no"
    public var reading: LampReading          // back 4.2, field for field; no `text`
}
```

The JSON keys are the web's own:
- A web localStorage export decodes as a `PhoneState`; `PhoneStateCodingTests` checks this with back 4.2's sample.
- Unknown keys are ignored.
- Files are written with `.sortedKeys`.

### 4.2 Files

All the app's files live in `Application Support/Stillburn/`. The folder and every file are marked `isExcludedFromBackup`. Writes are atomic, with `.completeFileProtection` on iOS, and `PhoneWriter`, an actor, serialises them.

| File | Holds | Written | Erased by |
| :--- | :--- | :--- | :--- |
| `phone.v1.json` | `PhoneState` | after every reducer change to `phone` (`.save`) | Erase |
| `outbox.v1.json` | `[OutboxItem]` | on enqueue and on each flush result | Erase |
| `session.v1` | the token (D3a) | on join; replaced on rejoin | Erase; a rejected token |
| `phone.v1.unreadable.json` | one copy of a file that failed to decode | once | Erase; the next quarantine |
| `tmp/Stillburn-mark-<uuid>.png` | the mark while the share sheet is open | on share | when the sheet closes, and at launch (`TempFiles.sweep()`) |

Never used: UserDefaults, `@AppStorage` or `@SceneStorage`; the Keychain, unless D3 chooses (b); the URL cache or cookie storage; logging of any value she typed (E3, E4).

### 4.3 Versioning

- **Missing file:** `PhoneStore.load()` returns an empty `PhoneState`.
- **No `v`:** the file is read as version 1.
- **Migrations:** `PhoneMigrations.run(_:from:)` holds one step per version, each with a test.
- **A newer `v`:** the file is kept, and the app runs from memory without overwriting it. A downgraded build cannot destroy a newer lamp.
- **Undecodable:** the file is moved to `phone.v1.unreadable.json` (one slot), and the app starts fresh.

### 4.4 The outbox (offline nights work: req 3 Offline, back 7.5 #3)

```swift
public struct OutboxItem: Codable, Equatable, Sendable, Identifiable {
    public enum Body: Codable, Equatable, Sendable {
        case profile(ProfileRequest)
        case lightLamp(LampRequest, local: UUID)
        case tend(local: UUID, day: String)
        case close(local: UUID, outcome: CloseOutcome, day: String)
        case event(EventRequest)
    }
    public var id: UUID; public var body: Body
    public var created: Int64; public var attempts: Int; public var notBefore: Int64; public var expires: Int64?
}
```

`OutboxRunner` (an actor) flushes in FIFO order: at launch, on `.active`, on `.reachable` and after each enqueue.
- **Session first.** Each flush starts with `SessionBootstrap.ensure()`; with no session, nothing is sent.
- **Lamp dependency.** A `tend` or `close` whose lamp has no server id waits behind that lamp's `lightLamp`. With no `lightLamp` pending, the item is dropped (back 7.3 #8).
- **`lightLamp`** expires 2 days after its sealed day. 201 fills `lamp.id`; 402 drops it; 409 `lit` tries the recovery of 5.4, then drops it, and the lamp stays on the phone only.
- **Tend answers** come back as `.outbox(.tended(local:night:done:))`. The reducer sets `lamp.night` to the server's number while the lamp is still on the phone (back 7.3 #9). `done` moves to the seventh question.
- **Close 409 `not yet`** is dropped; the phone has closed the lamp already.
- **Retries.** Transport errors, 429, 503 and 5xx back off `min(600 s, 2^attempts s)`. 401 rejoins once, then retries. Any other 4xx drops the item and keeps a reason code, never the body.
- **Events** are capped at 200; the oldest events go first, never tends or closes. They expire after 30 days.

### 4.5 What never leaves the phone, and what is never stored

| Data | Stored on the phone | Sent to the server |
| :--- | :--- | :--- |
| birth date | `chart.birth` only | never; only `mansion` and `guardian` (`/api/profile`) |
| her year's animal | never computed as a name (`Rules.yearIndex` is a number) | never |
| her told words, probe answer, rejected lines | never (memory, until the first lamp) | only with AI consent, in `/api/restate` and `/api/reading`; the server keeps none |
| the confirmed matter line | inside `lamp.reading.line`, until archived | in `/api/reading` (`line`), with consent |
| the night's gift | never | never |
| their birthday (between) | never; only the result's lines stay in the reading | never |
| the reading | inside the lamp, until archived | never; the server stores the lamp's fields: door, shadow, block, remedy, lot, grade, loosen night, matter id |
| the mark picture | a temp file while sharing | never |
| purchases | StoreKit's own records | the signed transaction, to `/api/iap/verify` |
| events | the outbox | only whitelisted names and props (contract 5) |

Checked mechanically at the effect boundary (7.4): `GiftNeverLeaves`, `BirthDateNeverLeaves` and `WordsOnlyWithConsent`.

### 4.6 Erase everything

`KeepingFlow` shows it as a second screen, with "Keep it" as the prominent button (req 2.2).
1. `.erase` calls `deleteAccount()`. A 429 or busy answer is retried at 2, 4 and 8 s. A 401 counts as already erased.
2. Only after the server succeeds: `PhoneStore.erase()`, `TokenStore.clear()` and `OutboxRunner.clear()`; the temp files; `URLCache` and cookies (neither is used).
3. The generation then bumps, and the step becomes `.opening(.gate)` in invitation builds, or `.opening(.arrival)` otherwise.

If the server fails, nothing is erased, and the sheet shows the web's "could not be erased just now" line. Unfinished StoreKit transactions survive an erase and meet 403 `account` later (5.6).

---

## 5. Server and store

### 5.1 The API client

`StillburnAPI` is the contract's API table (contract 6.2) as a protocol in Platform. The wire types live in Core, so the reducer can build requests.

```swift
public protocol StillburnAPI: Sendable {
    func health() async throws -> HealthResponse
    func join(invite: String?, proposedToken: String?) async throws -> SessionJoin   // token from Set-Cookie, or S3
    func me() async throws -> MeResponse
    func answerNotice(_ r: ConsentRequest) async throws -> ConsentResponse
    func setProfile(_ r: ProfileRequest) async throws
    func restate(_ r: RestateRequest) async throws -> RestateResult
    func reading(_ r: ReadingRequest) async throws -> ReadingResult
    func lightLamp(_ r: LampRequest) async throws -> LampLitResponse
    func tend(_ r: TendRequest) async throws -> TendResult
    func close(_ r: CloseRequest) async throws -> CloseResponse
    func verifyPurchase(_ r: VerifyRequest) async throws -> VerifyResponse
    func record(_ e: EventRequest) async throws
    func deleteAccount() async throws
    #if DEBUG
    func giftLamp() async throws -> GiftResponse
    #endif
}   // every error thrown is an APIFailure: .server(ServerError) | .transport(URLError) | .decoding(String)
```

`HTTPStillburnAPI(base:tokens:)`:
- **Session:** ephemeral, with `httpCookieStorage = nil`, `httpShouldSetCookies = false` and `urlCache = nil` (E2). No restatement or reading lands in Caches.
- **Headers:** `Content-Type: application/json` on every POST with a body (the server answers 415 otherwise); `Authorization: Bearer` when a token is stored; never `Origin`; `X-Stillburn-Client: ios/<build>` once S14 exists.
- **Timeouts:** 15 s, or 30 s for `restate` and `reading`.
- **Errors:** `ServerError(status:body:)` maps every status and code, as in the prototype.
- **Offline:** `NetFailure.offline` means `.notConnectedToInternet`, `.networkConnectionLost`, `.cannotFindHost`, `.cannotConnectToHost`, `.dataNotAllowed` or `.internationalRoamingOff`. `.timedOut` maps to `.timeout`.

`MockStillburnAPI` is an actor with the server's rules in memory:
- the wallet ledger and one lit lamp;
- the day windows: restate ±1 day, lamp ±2 days, tend forward up to 14 days, close at night 7 or later;
- scripted restatement and reading shapes: model lines, probes, crisis, decline;
- latency per route: `.instant`, `.after(ms)`, `.never`, `.offline`.

One conformance suite runs against both the mock and the live server (7.2), so the mock cannot drift from the server.

### 5.2 Errors, offline and retries

| Call | Flow budget | Offline, 5xx or 429 | Other answers |
| :--- | :--- | :--- | :--- |
| `me()` at launch, on `.active`, after a purchase | none | two retries (1 s, 3 s), then `session = .offline`; again on `.reachable` | 401: clear the token, rejoin (policy permitting) |
| `join` | none | GATE shows the line; retried on her tap | 403 `invite`: GATE's "doesn't open it" line |
| `setProfile` | none | outbox | 400: drop |
| `answerNotice` | none | AI stays off this time | 409 stale notice: AI off (S1) |
| `restate` | 20 s, never scaled | the written line, `source: template` | `.limit`, `.input`, `.busy`: the written line |
| `reading` | 16 s after the lot tap | the phone's reading, `source: offline` | 402: paywall, matter kept (3.4); others: the phone's reading |
| `lightLamp` | none | outbox, expiring 2 days after sealing | 409 `lit`: recover (5.4); 402: 5.6 |
| `tend`, `close` | none | outbox | 4.4 |
| `record` | none | outbox, capped | dropped |
| `verifyPurchase` | none | kept unfinished; retried at launch and on `.active` | the table in 5.6 |
| `deleteAccount` | none | three tries, then the "could not be erased" line | 401: already gone, so success |

Every call has a written fallback, except two that block a step: GATE (invitation builds) and the second lamp while offline (D5b), which shows `.purchase(.needsServer)`.

### 5.3 Invitation and session on iOS

```swift
public enum SessionPolicy: Sendable { case invite, open }  // compile-time SB_SESSION_POLICY; .open needs server S2
public actor SessionBootstrap {
    public init(api: any StillburnAPI, tokens: any TokenStore, policy: SessionPolicy)
    public func ensure() async throws -> SessionState      // .ready, or .needsInvite, .offline
    public func join(invite: String) async throws          // GATE, the DEBUG env SB_INVITE, StillburnDesk
    public func reset() async                              // after a 401 on me()
}
```

- **Today (TestFlight and development).**
  - With no token, `Boot.decide` shows `.opening(.gate)` with `W.GATE`. There is no `?i=` link on iOS in 1.0: no universal links, so S11 is not needed.
  - `join` posts `{invite}` and takes the token from `Set-Cookie: sb_session=` through `SessionToken.from(_:)`. The prototype verified this.
  - DEBUG reads `SB_INVITE`, and `serve-local` prints an invitation with many seats.
- **After S2 and S3** (needed before App Review; req 2.2, D2).
  - `SessionPolicy.open`: no gate; the opening runs offline.
  - `ensure()` joins in the background the first time anything needs the server.
  - With S3 the app proposes its own token (32 random bytes, base64url, sent as Bearer), so a lost 201 retries safely.
- **The token store.** `FileTokenStore` keeps the token in `session.v1` (D3a). `KeychainTokenStore` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) is ready for D3(b). `MemoryTokenStore` is for tests. The token is never logged.
- **A stored token while offline at launch** leads straight to her lamp from the phone's state (back 7.5 #2), never to "no session".

### 5.4 Launch reconciliation (contract A.3)

`Reconcile.plan(phone:account:) -> [ReconcileAction]` is pure (stream B). It runs on every `.accountLoaded`:

| Phone and server | Action |
| :--- | :--- |
| `user.mansion == nil`, and the phone has a chart | `.enqueue(.profile)`; fixes front 5.2 #4 |
| the phone's lamp is `lapsed`, `tied` or `returned` on the server | close it on the phone; archive it with the server's outcome |
| a `lightLamp` resend got 409 `lit` | adopt the `lit` lamp whose `sealedDay`, `door`, `shadow` and `lot` match |
| the server has a `lit` lamp the phone does not know (a reinstall) | default: adopt it without words, with no matter note on the rest screen (Q10) |
| `ai.on` and consent not current | the notice comes before the next TELL (5.5) |

### 5.5 The AI notice and consent

`FlowState.aiAllowed(env)` requires all of:
- `ai.on`;
- `consent.granted` and `consent.current`;
- `ai.version == env.noticeVersion`, the bundled `W.AI_NOTICE.version`;
- in Release, a non-empty `ai.provider`. Without one, the notice would show the placeholder `[PROVIDER]`.

Otherwise AI is off: no restatement or reading request is sent, and the phone's lines are used.

`noticeDue` means `ai.on`, the versions match, and consent is not current. When it holds, the notice comes before TELL (front S15), with two ticks; "Keep my words here" declines. The disclosure "An AI model reads this, not a person." stays visible above the keyboard on TELL and YOUR-WAY.

A version mismatch (S1) shows no notice and keeps AI off. That is safe, and the lead reports it.

### 5.6 StoreKit 2: one lamp, three lamps

```swift
public protocol LampStore: Sendable {
    func canMakePayments() -> Bool
    func products() async throws -> [LampProduct]           // id, displayName, description, displayPrice
    func buy(_ id: ProductID, accountToken: UUID) async -> PurchaseOutcome
        // .signed(jws: String, transactionID: UInt64) | .pending | .cancelled | .failed(StoreFailure)
    func unfinished() async -> [SignedTransaction]
    func updates() -> AsyncStream<SignedTransaction>
    func finish(_ transactionID: UInt64) async
}
public actor PurchaseCoordinator {
    public init(store: any LampStore, api: any StillburnAPI, sink: @escaping @Sendable (PurchaseUpdate) -> Void)
    public func start() async          // listens to Transaction.updates for the app's life; resends unfinished
    public func resendUnfinished() async                    // at launch and on .active
    public func buy(_ id: ProductID, token: UUID) async
}
```

- **Products.** `stillburn.lamp.one` and `stillburn.lamp.three`, with copy from `W.VOW.packs`. A price appears only as `Product.displayPrice` in `PurchaseScreen`, on two screens: the paywall (after "This is it" and before the lot, when the balance is below 1) and the shop (right after a returned vow). The checker enforces this (7.6).
- **Buying.** The buttons stay disabled until `appAccountToken` exists and `wallet.purchases` is true. Then `purchase(options: [.appAccountToken(token)])`. Every signed outcome, `.unverified` included, goes to `POST /api/iap/verify {signedTransaction}`.
- **Other outcomes.** `.pending` shows a waiting line; `.cancelled` returns silently. When payments are not allowed: one line and "Not now". When products fail to load: "Try again", and "Not now", which leads to the sanctuary. There is no Restore button.

When to call `finish()`. This merges contract 4.5 with req E6; the conflict is Q11.

| Server's answer | `finish()` | Then |
| :--- | :--- | :--- |
| 200 (`added` true or false) | yes | `.purchase(.credited(wallet))`; the flow reloads `/api/me` |
| 409 `owned` | yes | counted on another account already |
| 400 `purchase`, reason `bundle`, `environment`, `product`, `quantity` or `format` | yes | can never count here; the reason code is recorded |
| 400 `purchase`, reason `root`, `chain`, `intermediate`, `leaf`, `expired`, `key`, `signature` or `der` | no | a trust problem on the server; retried later |
| 403 `account` | **no** (E6) | bought before an Erase; kept until server change #6 credits it; retries back off to one a day |
| 401 | no | rejoin, then retry |
| 503, 429, 5xx, offline | no | retried later |

- **402 is never offline.** A 402 from `/api/reading` or `/api/lamp` means "no lamp".
- **The offline gate.** `PurchaseFlow.gate(account:phone:) -> .pass | .paywall | .needsServer` is pure, per D5(b):
  - account known: a balance of at least 1 passes; otherwise the paywall;
  - account unknown and this phone has never had a lamp: pass (the lamp registers through the outbox);
  - otherwise: `.needsServer`.
- **The shop** sells only after a returned vow. D4(b) adds a Lamps page that sells nothing, plus a free set-down (server change S9).

### 5.7 Notifications, haptics, links, sharing

- **Notifications:** none (D23). `UserNotifications` is not linked.
- **Haptics** (D26, light) are presentation, not effects.
  - `beats.haptic(.soft)` bumps the model's `hapticTick`, and the view applies `.sensoryFeedback(.impact(weight: .light), trigger:)`.
  - They play on hold completions (seal, tend, vow, clearing), stamps and lighting. Never on taps (Q12).
- **Links** open Safari (E11):
  - `<PUBLIC_SITE_URL>/privacy.html`, `/health-data.html` and `/terms.html`, from `AppConfig`;
  - `tel:` and `sms:` exactly as in copy.js;
  - Apple's refund page.
- **Sharing the mark.** `MarkImage.render(_:)` makes a 1080×1620 image through `ImageRenderer`, writes it to a protected temp file, and shares it with `ShareLink`. The file is deleted when the sheet closes.

---

## 6. Visual layer

### 6.1 Layers (look 1.7)

`StageView`'s `ZStack`, from the bottom:
1. `Ground`: the radial gradient.
2. `Dust`: 46 motes, a `TimelineView(.animation)` with a `Canvas`; not drawn under Reduce Motion.
3. `ScreenHost`.
4. `FXLayer`: one `Canvas` with `.blendMode(.plusLighter)`, the frame time capped at 48 ms, paused when empty.
5. `Grain`: the `Art/grain-tile` at .06.
6. `OverlayHost`: opaque.
7. `PrivacyCover`.

All layers except 3 and 6 are `.allowsHitTesting(false)` and ignore the safe area. The content column is at most 460 pt wide and centred, takes its T and B insets from the safe area, is "compact" at heights ≤ 700, and is portrait only (look 1.6).

### 6.2 Tokens and type

`Theme` (from the old `Theme.swift`, renamed per 1.4):
- **Colours:** night `#0B0C0E`; pearl `#EAE6DD` (dim .66, faint .40, hair .16); mint `#C9E7E2`; paper `#F3EFE6`; cinnabar `#C8372D`; ember `#D96B27`; and the light colours of look 1.1.
- **Fonts.** `Typography.register()` registers the fonts from `Bundle.module` with `CTFontManagerRegisterFontsForURL(.process)`. Each role is `Font.custom(name, fixedSize:)`, using the names look 1.2 verified on this Mac: `CormorantGaramond-Italic` for the voice, `Inter-Regular_Light` and the other Inter names, `JetBrainsMono-Regular`, `NotoSerifDevanagari-Regular`.
- **Line height.** CSS `line-height: L` becomes `.lineSpacing((L - natural) * size)`. Natural heights: Cormorant 1.211, Inter 1.210, Mono 1.320, Devanagari 1.555.
- **Sizes.** `Metrics.fluid(min:vw:max:width:)` reproduces the `clamp()` table.
- **`BalancedText`** is a `Layout` that finds the narrowest width keeping the line count, in place of `text-wrap: balance`.

### 6.3 Components (stream D; look 3)

- **`Voice`** renders a `VoiceSlot`. Each sentence fades in over 1.2 s (opacity 0 → 1, blur 7 → 0) and dims over .6 s. It is hidden from VoiceOver until revealed. The slot is bottom-aligned, at least 6.6 em tall.
- **Controls:** `SBButton` (`.pill`, `.quiet`), `Hint` (fades in over 1 s, then breathes every 3.4 s), `Meta`, `CornerWord`, `TickRow`, `PackRow`, `HelpCard`, `PaperCard`.
- **The orb:** `Orb` (pulse 3.2 s, flicker 2.6 s, scale set from outside) and `NightDots` (seven dots, .8 s fill).
- **`Seal`** uses the pre-rendered rings and disc (`Art/seal-rings`, `seal-disc`, from this folder's `ref/assets`) under the bija in Devanagari. It has a progress ring, and stamps with `.timingCurve(0.3, 1.6, 0.5, 1, duration: 0.55)`.
- **Drawn elements:** `ObjectGlyph`, `Door`, `ShadowCard`, `LotLines`, `SkyRing`, `KnotCanvas`, `MarkCanvas`, `Plate`, `Haze`, `Eyes`.
- **Fields:** `TellBox` (a `TextEditor` holding the starter, `.privacySensitive()`, with the disclosure line inset above the keyboard); `GiftField`; `DateWheels` (a wheel `Picker` on iOS, a drawn replica on macOS).
- **Gestures:** `HoldGesture` (`DragGesture(minimumDistance: 0)` with progress from `ContinuousClock`, accumulating or resetting); `PressTimer` (the breath's milliseconds); `WipeGesture`, `RingDrag`, `TraceGesture` and `SwipeUp`.

### 6.4 Per family

| Family | Drawn with | Gestures and numbers | Source |
| :--- | :--- | :--- | :--- |
| opening | `Orb` growing while held, 1 + 3.4(1 − e^(−t/3.4)), then easing to 1.5 over 1.6 s; four `ObjectGlyph`s bobbing on a 6 s loop with offsets 0, −1.7, −3.4 and −5.1 s; `DateWheels`; the date dissolving into light | `PressTimer` → `W.BREATH` buckets; object taps; wheels from (current year − 18) down to 1930; an 18+ check precise to the day → `.underAge` | front S5–S9; look 2.1, 3.7, 3.10 |
| guardian | `Plate`, zooming ×2.8 to the eyes over 1.5 s; `Haze`, a `Canvas` with `.destinationOut` strokes; `Eyes` (pulse 1.9 s, glint 1.6 s); `Seal` | `WipeGesture`: coverage counted on the model's 24×32 grid, done at .55, brush max(26, 10 % of width). Eye taps open the nearest unopened eye within 64 pt. The seal is held 900 ms | front S10; look 3.17, 3.9 |
| asking | four `Door`s (light breathing every 3.6 s); `ShadowCard`; `NoticeView` (scrolls, Dynamic Type); `TellBox`; plan rows, one every 1.56 s; the small seal stamp (flare r 40, cinnabar) | taps; text with word-count gates (the starter + 2 words; your way: at least 4 words, at most 240); their date wheels (current year down to 1920) | front S13–S24; look 2.2, 2.10, 2.11 |
| help, keeping | left-aligned text pages with Dynamic Type; `HelpCard` with `Link`s | taps; ticks; the two-step erase | front S19; back 5; look 2.8, 2.9 |
| sky | `SkyRing` `Canvas`: 27 marks with uppercase labels, her star and tonight's. `SpinPlan` runs in a `TimelineView`: angle = a0 + Δ·(1 − (1 − k)^4). `LotLines`: six lines, 420 ms apart | `RingDrag`: the ring follows the finger's angle about the centre. Release speed is taken over the last 120 ms; below .05 deg/ms it counts as .6. Turns = 1 + min(3, 1.2 v). Duration = min(5600, 2600 + 1.6 × degrees) ms, or 600 ms under Reduce Motion | back 1.2; look 3.14, 4.3 |
| reading | a `ScrollView` column. Each part comes in over 1 s, rising 6 pt: 250 ms before each meta, 650 ms before anything else. The bija line | auto-scroll keeps the newest part in view (Q14); the remedy button comes last | back 1.5; look 2.5 |
| clearing | burn: the card clipped from the bottom, embers every 45 ms. Seal: progress ring, a .5 s move, the stamp, flare r 70. Untie: `KnotCanvas` morph. Lamp: the orb goes from out to lit. Send-off: the card follows the finger, then flies off over 2.4 s. Call back: core 0.6 + 2.2·home/70, with 70 scattered lights | holds: burn 2800, seal 900, untie 2400, call back 4200 ms; all accumulate except the seal. "Once more" uses k = .5. The lamp is a touch. `SwipeUp` needs 70 pt | back 2.2; look 3.15 |
| mark | `MarkCanvas`, W300×H470: the lot lines, the label, the stamp | `TraceGesture`; `ShareLink` | back 3; look 3.18 |
| lamp | `Orb`: tend 1.7 + p over 1.4 s; vow 1.7 + .8p over 2.4 s; away over 1.6 s. `NightDots`. The slot, and the space below it (min 176 pt). The gift: `Wrap(24)` lines dissolve 1.9 s each, 220 ms apart, flare r 44 `#F6C9A8`. The vow: gold flare r 70 `#F4CF7E`; `Wrap(26)` lines dissolve in `#F6D79A` over 2 s, 200 ms apart; seal flare r 60 | tend hold 1400; vow hold 2400; three answers; gift text, at most 90 | back 4; look 2.3, 2.4, 3.19 |
| purchase | two `PackRow`s (`displayPrice` only here); the sanctuary's small seal | buy; "Not now"; "Bring something" | back 4.10; front S20; req 1.3 |

### 6.5 FX

`FXEngine` (`@Observable`, `@MainActor`) keeps particles in stage coordinates.
- `flare`, `dissolve`, `embers` and `scatter` follow look 4.5 exactly.
- `TextToPoints` turns text into dots: it renders a `Text` with `ImageRenderer` and samples every 3 px where alpha > 120. The points are computed before the animation starts.
- Anchors (`.orb`, `.slot`, `.seal`, `.star(i)`, `.dateField`) resolve through `FXAnchors`, which collects anchor preferences in the "stage" space. Models never handle coordinates.
- Particle effects stay unchanged under Reduce Motion, as on the web (look 4.4).

### 6.6 Accessibility, Dynamic Type, Reduce Motion

- **Every gesture has an action** (front 5.4):
  - tap-to-continue: the hint is a button, and the screen has a default action;
  - holds: an action named by the hint completes them (`HoldSpec.accessibilityComplete`);
  - the breath: an action counts as an even breath of 4,000 ms (Q13);
  - the haze: "Clear the haze";
  - each eye: its own element with an open action;
  - the ring: adjustable by one mansion, plus "Turn", which spins it at .6;
  - the trace and the send-off: actions that complete them.
- **Announcements.** `beats.announce` posts `AccessibilityNotification.Announcement` as each line appears. Lines are hidden from VoiceOver until they are revealed.
- **Labels** come from `NativeWords`: "The lamp", "The light", "Tell it", "Haze", "Eye", "The knot", "Call it back", "Seal", "Lot {n}".
- **Dynamic Type.** The ritual screens keep fixed sizes, because the sizes are part of the art (look 7.2). The notice, Privacy & help, About, the legal pages and the help page scale up to `.accessibility3`, and scroll.
- **Reduce Motion** is read live and feeds `paceChanged`. It stops the web's loops (look 4.4), halves waits and fades, and spins the ring in 600 ms. Going further than the web is Q13.
- **Increase Contrast** draws faint (.40) as dim (.66). The base contrast is Q9.
- **Targets** are at least 44×44 pt.

### 6.7 Built to be rendered without a device

- **No `Date()` in views.** `TimelineView` content reads its date through `\.sbClock`, which snapshots freeze.
- **`settle(_:)`.** Every model can set the end state of `perform` without running it: all lines revealed, prompts shown, progress at rest. The snapshot catalogue uses it.
- **Stand-ins for platform views.** `ImageRenderer` draws only views SwiftUI renders itself, so `TextEditor`, `TextField` and the wheel `Picker` have drawn stand-ins, used when `\.sbSnapshot == true`.
- **Assets** come only from `Bundle.module`.
- **No layout jump.** No first frame depends on a `GeometryReader` pass.

---

## 7. Testing on this Mac

### 7.1 Toolchain and scripts

```sh
#!/bin/sh
# ios/test.sh: build and test with the Command Line Tools.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
CLT=/Library/Developer/CommandLineTools
export DEVELOPER_DIR="$CLT"        # xcode-select points at Xcode.app, whose licence is not accepted (2026-12-10)
export SDKROOT="$CLT/SDKs/MacOSX26.5.sdk"        # the 27.x SDK breaks the @State macro with this compiler
F="$CLT/Library/Developer/Frameworks"
TESTFLAGS="-Xswiftc -F -Xswiftc $F -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing \
  -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib"
python3 "$here/check-screens.py"
node "$here/tools/make-words.mjs" --check
node "$here/tools/make-fixtures.mjs" --check
cd "$here/StillburnKit"
swift build
swift build -c release --product StillburnDesk
if nm .build/release/StillburnDesk | grep -q TimeTravel; then  # not `! nm ...`: set -e ignores a negated pipeline
  echo "test.sh: DEBUG-only TimeTravel code is in the Release build" >&2; exit 1
fi
swift test $TESTFLAGS "$@"                                     # live suites skip unless SB_LIVE=1
```

Verified today, with Xcode installed but its licence unaccepted: with these settings `swift` (6.4.2), `git` and `python3` run, and a copy of this folder's `proto-script/swift` builds (SwiftUI target included) and passes its 6 swift-testing tests. Without `DEVELOPER_DIR` all three tools stop at the licence prompt. Keep `#!/bin/sh`: zsh does not word-split `$TESTFLAGS`.

- **`SB_LIVE=1 ios/test.sh`.** `LocalServer` (StillburnTestSupport) starts `node ios/tools/serve-local.mjs --info <tmp>` once per test process, waits for its info file, and stops it at exit. Suites marked `.enabled(if: Live.isOn)` then run.
- **`ios/walk.sh`** runs `swift run StillburnWalk --server mock|live --scenario all --out ios/.walks/<stamp>`.
- **`ios/snap.sh`** runs `swift run -c release StillburnSnapshots --out ios/.snapshots/<stamp> --sizes 402x874@3,375x667@2 --sheets --vs-web ios/.ref --ocr`.

`serve-local.mjs` imports the server's own modules and changes none: `createApp`, `openStore`, `configFrom`, `createIap` and `loadRoots` from `server/src`; `testStore` from `server/test/helpers/apple.js`; `fakeLlm` from `server/test/helpers/server.js`. What it sets up:
- **Address and data.** It listens on 127.0.0.1 only, with a temporary DB file deleted at exit. It raises `LIMIT_SESSIONS`, `LIMIT_RESTATE` and `LIMIT_READING`, and makes one invitation with 10,000 seats.
- **The model.** `--model fake` uses the test helper's fixed lines (`source: model`); `--model off` uses the prewritten lines (`source: template`). The provider name is the literal `[PROVIDER]`.
- **Purchases.** They are on for the test bundle id `app.test.stillburn`, with the root from `testStore()`. `--free-lamps` sets `PREVIEW_FREE_LAMPS`.
- **The mint port.** A second local port answers `POST /mint {token, productId}` with a JWS signed by the same chain, and `POST /notify` with refund notifications. `FakeLampStore` uses it.

None of this is in `server/src`, and none of it can reach production.

`StillburnDesk` (optional, lead) shows the app in a 402×874 macOS window via `swift run StillburnDesk`, with the DEBUG panel, against the mock or serve-local. It lets sub-sessions click through a native build before the simulator works. It is an aid, never evidence: macOS gestures and safe areas differ from iOS.

### 7.2 Unit, parity and reducer suites

- **Parity and golden (A):** the suites in 2.3.
- **Reducer (B, E, F)**, one named test per row:
  - `FrontTransitionTests`: front §4. For example `doors_hit_toShadows`, `isThis_notQuite_firstModelMiss_toListening`, `yourWay_localDecline_toDeclined`, `sealed_balanceZero_toPaywall`.
  - `LampTransitionTests`: back 7.2 #1–35, e.g. `t24_hold1400_tends`, `t28_notYet_closesTied`.
  - `LampEdgeCaseTests`: back 7.3 #1–19.
  - Also `NightRouterTests` (back 7.1 states × entries), `BootDecisionTests`, `ResumeTests` (3.8), `JoinTests` (answer first, deadline first, 402), `PaywallGateTests` (D5b), `ReconcileTests` (5.4), `GenerationTests` and `ConsentGateTests`.
- **Phone (B):**
  - `PhoneStateCodingTests`: the web sample; unknown keys; `v` missing or higher.
  - `FilePhoneStoreTests`: atomic writes, the backup flag, quarantine, erase.
  - `OutboxTests`: FIFO, the lamp dependency, expiry, backoff, the drop rules, the server's night winning.
- **Platform (C):**
  - `ContractDecodeTests` (54 fixtures) and `ErrorMappingTests`.
  - `HTTPRequestTests` through a `URLProtocol` stub: Content-Type, Bearer, no Cookie, no Origin, timeouts.
  - `SessionTokenTests`, `PurchaseFinishTableTests` (every row of 5.6) and `HelpKeyTests`.
  - `APIConformance`, parameterised over `[.mock, .live]`: session → me → profile → consent → restate → reading → lamp → tend ×6 → close → delete → me 401.
- **Kit (D, E, F):**
  - `LiveBeatsTimingTests` on `TestClock`: `say` resolves at 60 + (k − 1)·stagger + 800; `tap` arms at 350 ms and shows its hint at 2400 ms; holds reset or accumulate, and fast completes on press; pace .5 halves both waits and fades.
  - Model tests: breath buckets; haze coverage at .55; the nearest eye within 64 pt; ring speed, the .05 floor, turns, duration and easing; clearing hold lengths for k = 1 and .5; the mark PNG is 1080×1620; the gift outcome has no words.
  - `SnapshotSmokeTests`: every family renders a non-empty image at both sizes.

### 7.3 Headless walks of every branch and all seven nights

**`WalkRunner`** builds a real `FlowStore` with `FlowRuntime.walk(...)`: `ManualNow`, a `MemoryPhoneStore`, the `OutboxRunner`, the `VirtualScheduler`, the mock or the live API, and `FakeLampStore`. It then loops:
1. Read `state.step`.
2. `ModelHost` gives the family model the app uses, with no view.
3. `perform(step, beats: InstantBeats(person))`.
4. `send(.person(stepID, outcome))`.
5. Settle the effects.
6. Check the invariants (7.4).

- **The `VirtualScheduler`** advances virtual time only when no request is in flight, then fires the earliest timer. Runs are deterministic on the mock, and correct live, because the walker waits for real answers. Route latency `.never` exercises the 16 s and 20 s budgets.
- **Nights.** At an idle night step, `ManualNow.nextEvening()` moves to 21:00 of the next civil night, and the runner sends `.nightTurned`.
- **Kills.** `relaunch()` discards the store and the models and keeps the phone file and the outbox, which simulates a kill.
- **The person.** `ScriptedPerson` answers every prompt from a `Scenario`. A missing answer fails, naming the step and the prompt.
- **The transcript.** For each step, `Transcript` records the lines, prompts, FX, haptics, effects and `PhoneState` diffs. It goes to `ios/.walks/<stamp>/<scenario>.txt` and stays available to the assertions.

```swift
let goldenLoveLeft = Scenario("8.1: love/left, when-speak, seven nights, returned, shop later") {
    $0.server = .mock(model: true)                // or .live(model: .fake), .live(model: .off), .offline
    $0.start = .at("2026-12-10T21:05", zone: "America/New_York")
    $0.birth = "1994-03-02"; $0.breath = 4200; $0.take = .lamp
    $0.door = .love; $0.shadow = .left; $0.tell = "<scripted words>"; $0.notice = .agree
    $0.confirm = [.thisIsIt]; $0.plan = .when(.speak); $0.ring = .flick(1.2)
    $0.nights = .each { $0.answer = .worse; $0.gift = .words("<scripted gift>") }
    $0.seventh = .itHas; $0.shop = .later
}
```

Scenarios live in `Scenarios/Front*.swift` (E), `Back*.swift` (F) and `Golden.swift` (lead). Every scenario runs on the mock; those marked L also run against serve-local.

| Group | Scenarios |
| :--- | :--- |
| first run | golden 8.1 (L); the five chart examples (front D.3); every breath bucket; take with a switch; under 18 |
| doors and shadows | all 16 pairs through to the reading; guessed door hit and miss |
| notice | agree (L); keep here; save fails; version mismatch (AI off) |
| crisis and decline | local crisis at TELL, YOUR-WAY and the gift; server crisis at restate and reading (L, fake model); each of the 6 decline kinds, locally and from the server |
| confirm loop | probe with an option and with "None of these"; "Not quite" once with a model line → Listening; twice → your way; template line → your way at once (L, model off) |
| paywall and purchase | balance 0 → buy one (L, minted JWS) → plan; buy three; later → sanctuary → doors; pending; cancelled; payments off; products fail; each finish-table row (L) |
| plan routes | knot; when × 5 acts; occasion 0–9 days ahead; between given; between "I don't" → knot |
| sky and reading | answer first; deadline first (latency `.never`); offline reading; 402 at reading |
| clearing | all 6 remedies at k = 1; "once more" at k = .5 for each except the lamp; a still night forcing the lamp |
| mark | due and not due; saved and not; seen again from rest |
| seven nights | golden walk (L); "It has" → vow → shop, bring and later; "Not yet" → tied → let go → doors; act on night 7; missed nights (gaps 2 and 3); same night twice; clock set back; 01:00 then 21:00; 03:50 then 04:10; both DST days in New York; past calendar night 7 |
| offline | launch offline with a lamp → night → tend queued → online → flushed in order, the server's nights winning; first lamp offline (D5b) then registered; second lamp offline → needs server |
| resume | `ResumeSweep`: kill at every step of the golden walk, relaunch, and assert the landing step of 3.8 |
| background | background at each beat of three steps: the step replays from its top, typed text is kept, nothing runs while backgrounded |
| account | reinstall with a server lamp (adopt); phone lamp lapsed on the server; 409 `lit` recovery; profile resend |
| erase | success (L); server down → nothing erased; 429 then success |

### 7.4 Invariants checked after every event of every walk

- **`WordsOnlyWithConsent`:** a `.restate` or `.reading` effect implies `aiAllowed` at that moment.
- **`GiftNeverLeaves`:** the scripted gift string appears in no event, effect, outbox item, saved file or transcript line, except as the person's own input.
- **`BirthDateNeverLeaves`:** no effect or outbox payload contains the birth date in any form: `YYYY-MM-DD`, `M/D/YYYY`, or its components together in one object.
- **`TextDroppedAfterFirstLamp`:** `state.matter` is nil once `phone.lamp` exists, and the told words are in no saved file.
- **`PriceOnlyInShop`:** outside the paywall and the shop, no line matches a currency pattern or `[PRICE_`.
- **`NoHanAnywhere`:** no Han, CJK-symbol or fullwidth scalar (the ranges of 7.6) in any line, label, prompt or saved file.
- **`NoZodiac`:** no animal name on the arrival, opening, birth or guardian steps; never "zodiac" or "year of the".
- **`OneLitLampOnServer`** (live): never two `lit` lamps for one account.
- **`StepAlwaysAnswerable`:** every step reached has a model that produces an outcome, so no walk can hang.

### 7.5 PNG snapshots and contact sheets

`StillburnSnapshots` has these modes:
- **`--catalog walks`.** Runs every scenario on the mock with `InstantBeats`. At each step it calls `model.settle(step)` and renders the family view with `ImageRenderer`:
  - at 402×874 (T 62, B 34) @3x, and at 375×667 (T 20, B 0) @2x;
  - with `\.sbSnapshot = true` and a frozen `\.sbClock`;
  - de-duplicated by family, step case and variant.
- **`--catalog frames`.** Mid-motion frames each family declares in `static var frames`: a hold at 50 %, the haze half wiped, the ring mid-spin, the lot at 3 of 6 lines, gift words halfway to the lamp, the vow in gold.
- **`--catalog gallery`** (stream D): every component in every state.
- **`--sheets`.** One contact sheet per family and size, with captioned thumbnails, plus `index.png`.
- **`--vs-web ios/.ref`.** `RefMap.swift` pairs states with the 68 web renders and writes side-by-side images with a coarse mean difference per region. That number points review; it is never pass/fail, because fonts and renderers differ.
- **`--ocr`.** Runs Vision's `VNRecognizeTextRequest`, with languages `zh-Hans`, `zh-Hant` and `en-US`, over every snapshot, the eight plates and the icon.
  - Any Han scalar fails a UI snapshot.
  - For plates and the icon it writes a review list instead, because ornament can trigger false matches.
- **`--icon`.** Renders the icon view at 1024 for `make-icon.sh`.

### 7.6 Mechanical checks (`ios/check-screens.py`, run first by `test.sh`)

1. **Han.** No scalar in U+2E80–2FDF, U+3000–303F, U+3400–4DBF, U+4E00–9FFF, U+F900–FAFF, U+FE30–FE4F, U+FF00–FFEF or U+20000–3FFFF, in any file under `ios/`, any asset file name, or the generated words. This covers copy, accessibility labels and plist strings; images are covered by OCR (7.5).
2. **The zodiac.** No identifier or string in hand-written Swift mentions `zodiac`, `signsLabel`, `natalBranch`, `Branch.` or the twelve animals. Generated words are exempt. Core has no animal-named enum.
3. **Prices.** `displayPrice`, `Product.` and `PackRow(` appear only in `Screens/Purchase/` and `Platform/Store/`. No currency literals anywhere.
4. **Copy lint** for `NativeWords.swift` and literals in `Screens/`:
   - ASCII apostrophes;
   - no pinyin tripwire words: `qian`, `zhen`, `kan`, `gen`, `kun`, `xun`, `dui`, `gua`, `xiu`;
   - no banned props: censer, incense, shrine, joss, talisman, lot tube, brush, yellow paper;
   - no "fortune", "horoscope" or "daily reading";
   - no `Text("…")` with letters in `Screens/`: every string comes from `W` or `NativeWords`.
5. **Purity.** No SwiftUI, StoreKit, URLSession, `Date()`, `.current` or `UserDefaults` in Core. No `@AppStorage` or `@SceneStorage` anywhere. No `print` or `os_log` of her matter, text, gift or birth date.
6. **Placement.** iOS-only API appears only in `*+iOS.swift` files, which are listed. Every file in `Debug/` is wrapped in `#if DEBUG`.
7. **The public repo.** The only URLs allowed are the `<API_BASE_URL>` and `<PUBLIC_SITE_URL>` placeholders, `127.0.0.1` and `localhost` in tests and tools, Apple's documented URLs, and copy.js's `tel:` and `sms:` links. No string may look like a key or token.
8. **Generated files** are untouched: each header hash matches its body.
9. **Faint text** (pearl .40) appears only in `Meta` and hint roles.

### 7.7 What waits for the Xcode licence, a simulator runtime, or a device

**The steps to unlock.** `/Applications/Xcode.app` (27.2, with the iOS 27.2 SDK; the bundle is dated 10:50 today) is installed, and `xcode-select` points at it. Two steps unlock it, both the user's:
1. Accept the licence, which needs sudo: `sudo xcodebuild -license accept`.
2. Install an iOS simulator runtime (a large download).

After that the project builds with Xcode's own toolchain (the moment to recheck R3), and the simulator becomes usable, including through the iOS Simulator tool these sessions have.

**Until then, these wait:**
- **Compiling the iOS-only files** (`*+iOS.swift`): wheels, phone haptics, keyboard handling, `beginBackgroundTask`, file protection, `ShareLink` to Photos.
- **The app target:** `Stillburn.xcodeproj`, the merged `Info.plist`, the privacy manifest, entitlements, the asset catalog, the icon, the launch screen.
- **StoreKit for real:** the purchase sheet, the `.storekit` configuration in Xcode, Sandbox, Ask to Buy, refunds, `Transaction.updates` across launches, the real `Storefront.countryCode`.
- **On a device or simulator:** the keyboard over the gift row (look 7.4); VoiceOver navigation and announcements; Dynamic Type; Reduce Motion and Increase Contrast toggled live; the app-switcher cover; the hand-off of `tel:`, `sms:` and Safari links; backgrounding while locked.
- **`lunarTableMatchesFoundation` on iOS's own ICU**, through `xcodebuild test`.
- **Performance in Instruments:** particles at 120 Hz, `dissolve` sampling, plate memory.
- **Shipping:** App Store screenshots, TestFlight, App Review.

---

## 8. Work split

### 8.1 Step 0: the spine (lead, first, about one session)

The lead commits these files:
- **Package:** `Package.swift` with every target and empty test targets; `ios/test.sh`; the `.gitignore` lines.
- **Core:**
  - `Flow/Step`, `FlowEvent`, `FlowEffect`, `FlowState`, `FlowEnv`. Family enums are shells with one placeholder case; the family entry points are stubs (3.2).
  - `Phone/PhoneState`, `PhoneStore` (with `MemoryPhoneStore`), `Model/Chart`, `Model/Lamp`.
  - `Time/Now`, `Pace`, `Timers`.
  - `Wire/NetFailure`, and the prototype's `Wire.swift` with its enums still inline. Stream A moves the enums out on day 1.
- **Platform:** the protocols `StillburnAPI`, `TokenStore` and `LampStore`.
- **Kit:** `Beats/Beats.swift`, which holds `Beats`, `FamilyModel`, `VoiceSlot`, `PromptState`, every spec type, `FXAnchor`, `Flare`, `Dissolve`, `HapticKind` and `Person`.
- **Test support:** `FixtureJSON`, `TestClock`, `ManualNow`.

The gate: `swift build` and an empty `swift test` pass with the setup of 7.1.

```swift
@MainActor public protocol Person: AnyObject {                  // answers InstantBeats in walks
    func tap(_ step: Step, _ prompt: TapPrompt) async
    func choose(_ step: Step, _ choices: [Choice]) async -> Choice.ID
    func hold(_ step: Step, _ spec: HoldSpec) async
    func type(_ step: Step, _ field: FieldSpec) async -> String?
    func date(_ step: Step, _ spec: DateSpec) async -> CivilDate?
    func breathe(_ step: Step) async -> Int
    func turnRing(_ step: Step, _ spec: RingSpec) async -> Double
    func gesture(_ step: Step, _ kind: GestureKind) async        // wipe, eyes, swipe, trace
}
```

### 8.2 The six streams

Each stream owns the files marked with its letter in 1.2 and no others. A change anywhere else goes through the lead.

| Stream | Owns | Delivers, in order | Accepted when |
| :--- | :--- | :--- | :--- |
| **A. Rules and words** | Core `Model/Keys.generated`, `CivilDate`, `Rules/*`, `Words/*`, `Safety/*`; `ios/tools/{make-fixtures, engine, make-words, words-schema, jsregex}.mjs`; `Tests/StillburnCoreTests/{Fixtures, Parity, Golden}` | 1. generators + generated keys, words, tables (day 1: unblocks E and F); 2. civil, lunar, chart; 3. kinds, lots, nights, tonight, moon, holidays, `guessDoor`; 4. copy functions, composed words; 5. safety, bounds, help lines | every parity suite has 0 differing rows; golden vectors pass; both `--check`s are clean; `generatedIsFresh` passes; the full calendar walk takes < 3 s in debug; no `.current` or `Date()` in Core |
| **B. Flow engine and phone** | Core `Flow/{FlowReducer, Boot}`, `Phone/Outbox`, live `Timers`; Platform `Phone/*`, `Runtime/*`; `VirtualScheduler`; `StillburnWalkKit` except scenarios; `StillburnWalk`; engine, phone and walk-harness tests | 1. store and effect runner with a toy family; 2. phone files and outbox; 3. resume, background, 04:00; 4. walker, invariants, `ResumeSweep` | stale generations and steps are dropped; every row of 3.8 and the behaviour of 3.10 hold with a toy family; the outbox rules of 4.4 hold; protection and backup flags are read back in a test; the walker runs on mock and live; violations report the step and the event |
| **C. Network, session, store** | Core `Wire/Wire`; Platform `Net/*`, `Session/*`, `Store/*`, `Device/*`; `serve-local.mjs`; `LocalServer`, `Live`; `Tests/StillburnPlatformTests/*` | 1. wire types, fixtures, error mapping; 2. HTTP client, mock, conformance; 3. serve-local with mint port; 4. session bootstrap, StoreKit store, coordinator | the 54 fixtures decode; `APIConformance` passes on mock and live; every row of 5.6 passes live with minted JWS; invitation bootstrap, Set-Cookie parsing and 401 rejoin work; the token never appears in captured logs |
| **D. Look kit** | Kit `Design/*`, `Components/*`, `Effects/*`, `Gestures/*`, `Beats/LiveBeats`; `Resources/Art/*`; `StillburnSnapshots`; Kit tests `Beats`, `Components`, `Snapshots` | 1. `Voice`, `SBButton`, `Hint`, `Meta`, `Orb`, `LiveBeats`, `ScreenHost` fade (day 2: E and F need them); 2. the rest of the components; 3. FX; 4. snapshot tool, sheets, vs-web, OCR | the gallery renders every component state at both sizes, paired with `ref/` and reviewed; fonts resolve to look 1.2's names; `LiveBeatsTimingTests` pass; Reduce Motion switches hold; the FX frame cap holds; no colour literal outside `Theme` |
| **E. Front screens** | Core `Flow/Front/*`, `Model/Plan`; Kit `Screens/{Opening, Guardian, Asking, Help, Keeping}`; `Scenarios/Front*`; front reducer and model tests | 1. reducers and models with tests (from day 1); 2. views on D's components; 3. scenarios and snapshots | every row of front §4 is a passing test; the front scenarios of 7.3 pass on mock, and the L ones on live; model tests pass; every front state has settled snapshots at both sizes; transcripts pass the invariants and the copy lint |
| **F. Back screens** | Core `Flow/Back/*` (with `NightRouter`), `Model/Reading`; Kit `Screens/{Sky, Reading, Clearing, Mark, Lamp, Purchase}`; `Scenarios/Back*`; back reducer and model tests | as E | back 7.2 #1–35 and 7.3 #1–19 pass; 8.1's composed reading equals its `readings.json` row, and 8.2 and 8.3 hold through the reducer; every seven-night scenario passes on mock, and the golden walk on live; the purchase scenarios pass live; the mark PNG is 1080×1620; every back state has snapshots |
| **Lead** | the spine; `Stage/*`, `Debug/*`, `StillburnDesk`, `Scenarios/Golden`; `ios/Stillburn*`, `ios/Config/*`, `check-screens.py`, `README.md` | wiring `StageView` to `FlowStore`; the snapshot catalogue; full live runs; the Release check | gates G0–G5 below |

### 8.3 Integration order and gates

1. **G0: the spine compiles,** and `test.sh` passes with empty suites. Commits need `DEVELOPER_DIR` set (R4).
2. **Parallel start.** A, B, C and D start together. E and F start their reducers and models on day 1, against the spine's types and A's generated words, and move to views once D's first components land.
3. **G1:** A's parity suites, C's contract and conformance suites (mock), and B's engine suites are green.
4. **G2:** E's and F's reducer tables are green, and every scenario passes on the mock with all invariants.
5. **G3:** a snapshot sweep of every state at both sizes; the sheets reviewed against `ref/` by the lead; OCR clean.
6. **G4:** the L scenarios pass against serve-local, with the model both `fake` and `off`.
7. **G5: hand-off to Xcode work.** The 7.7 list, with the iOS-only files named, and the open questions of section 9 answered or defaulted.

### 8.4 Brief for every sub-session

Each stream's prompt carries these rules:
- **Files.** Work only in the files your stream owns (8.2). Ask the lead for anything else.
- **The public repo.** Placeholders only: `<API_BASE_URL>`, `<PUBLIC_SITE_URL>`, `<BUNDLE_ID>`, `<TEAM_ID>`, `[PROVIDER]`, `[PRICE_1]`, `[PRICE_3]`. No host, address, key, account or vendor name in code, comments, fixtures or commits.
- **The hard rules:** no Chinese characters anywhere, accessibility labels and images included; never show her zodiac animal; the app never calls a model; 18+ only; consent before her words are sent; the gift never leaves the phone; the birth date stays on the phone.
- **Product rules and copy.** The decided product rules (req) hold. Copy that does not exist is never invented: add a `NativeWords` entry marked `// COPY-PENDING`. Release builds fail while any remain.
- **Do not edit** `web/` or `server/`. Regeneration goes through the lead.
- **Toolchain.** Run `ios/test.sh`; `SB_LIVE=1` adds the live suites. Set `DEVELOPER_DIR=/Library/Developer/CommandLineTools` for any `git`, `swift` or `python3` call while Xcode's licence is pending.
- **Hand-back.** List the tests added and passing, the snapshots made, and the questions raised.

---

## 9. Risks and open questions

| # | Risk | Default or mitigation | Decides |
| :--- | :--- | :--- | :--- |
| R1 | The lunar calendar differs between Apple's ICU and Chrome/Node on 447 days (2.5) | the app reads a bundled table equal to Apple's ICU; fixtures come from JavaScriptCore | the user, for the web (Q1) |
| R2 | iOS-only code cannot be compiled or run yet. Xcode 27.2 is installed, but its licence is not accepted and there is no simulator runtime | keep iOS-only code thin, in `*+iOS.swift` files with macOS stand-ins; the user accepts the licence (sudo) and installs a runtime; then work through 7.7 | the user |
| R3 | The 27.x SDK breaks the `@State` macro with the Command Line Tools' 6.4.2 compiler | pin `SDKROOT` to 26.5; recheck with Xcode's own toolchain once its licence is accepted | lead |
| R4 | With `xcode-select` on the unlicensed Xcode, `/usr/bin` git, python3 and swift all stop at the licence prompt. Today's `ios/test.sh` picks its flags from `xcode-select -p`, so it now runs plain `swift test` and stops too | set `DEVELOPER_DIR=/Library/Developer/CommandLineTools` in scripts and in every sub-session (verified for all three); accepting the licence removes the need | lead; the user |
| R5 | `ImageRenderer` skips platform-backed views, and renders a `TimelineView` once | stand-ins under `\.sbSnapshot`, a frozen `\.sbClock`, `settle(_:)` (6.7) | D |
| R6 | SwiftUI has no negative line spacing, so wrapped titles are 2–8 pt taller | accept it (look 1.2) | lead |
| R7 | The seal's rough edge cannot be drawn exactly | use the pre-rendered rings and disc from `ref/assets` | D |
| R8 | The keyboard may cover the gift row and "Give it to me" | `.safeAreaInset` and scrolling; check on a device | F, then Xcode |
| R9 | Faint text (.40) fails contrast guidance | Increase Contrast draws it as dim; the base is Q9 | the user |
| R10 | Notice version lag: a new notice makes installed builds' consent stale (S1) | AI off on a mismatch; server change S1 before the App Store | the user, lead |
| R11 | Sessions need an invitation today; App Review expects none (D2, S2) | GATE in invitation builds; `SessionPolicy.open` after S2 | the user (D2) |
| R12 | A reinstall makes a new account and a new free lamp (D3) | file token by default; Keychain ready | the user (D3) |
| R13 | `finish()` policy: E6 against contract 4.5 for 403, and the split of the 400 reasons | 403 kept unfinished with server change #6; 400 split by reason (5.6) | lead (Q11) |
| R14 | Carrier NAT against the limit of 20 new sessions per IP per hour | watch it; raise it for app sessions at launch | the user (operations) |
| R15 | A server lamp the phone does not know, after a reinstall | adopt it without words (5.4) | the user (Q10) |
| R16 | A first lamp lit offline may never reach the server (2-day window) | outbox until expiry, then phone-only; the second lamp needs the server | the user (D5) |
| R17 | Plate licence and resolution: 896 px wide, soft at the ×2.8 zoom | keep them; ask for 1792×2400 masters | the user (Q15) |
| R18 | Copy that does not exist yet: About, Report, the under-age stop, needs-server, the adopted lamp, the Photos string, doc 14's changes (D6, D8) | `// COPY-PENDING` entries; Release fails while any remain | the user (D6, D8) |
| R19 | Review-build switches (D7): constellation names, the nights, between | compile-time `Features` constants; nothing toggled remotely | the user (D7) |
| R20 | Complete file protection blocks reading files in the background | no background work exists; revisit if any is added | lead |
| R21 | The user tests the web in Chrome, which differs inside the calendar windows; 2027-02-06..03-07 is 58 days away | say so at hand-off; Q1 | lead |
| R22 | The server serves the fonts and plates from `ios/StillburnKit/Sources/StillburnKit/Resources` | never rename that target or move `Resources` | everyone |
| R23 | Swift 6 strict concurrency friction with SwiftUI and StoreKit on the 26.5 SDK | per-target fallback to `.v5`, recorded here | lead |
| R24 | Time travel against a real server leaves the account "in the future" | a fresh DB per run; S13 later | B, C |
| R25 | OCR false positives on the plates | a review list, not a failure, for plates and the icon | lead |
| R26 | `StillburnDesk` behaves unlike iOS | an aid, never evidence | lead |
| R27 | The JavaScriptCore helper path is a private detail of macOS | the generators fail clearly if it moves; the committed fixtures keep the tests running | A |

| # | Open question | Default until answered |
| :--- | :--- | :--- |
| Q1 | Should `rules.js` read the bundled lunar table too (words 4.4, B)? | no web change; only the app reads the table |
| Q2 | Accounts without an invitation, and App Attest (D2) | `.invite` now, `.open` after S2 |
| Q3 | Where the session key lives (D3) | a file (a) |
| Q4 | A Lamps page and "Set this lamp down" (D4) | (b): a page that sells nothing, and a set-down after S9 |
| Q5 | The paid gate while offline (D5) | (b): the first lamp may start offline |
| Q6 | The timing sentence (D6) | as it is, until doc 14's copy lands |
| Q7 | What the review build leaves out (D7) | build everything behind compile-time switches |
| Q8 | The copy to write (D8), including the Photos string and the under-age stop | `COPY-PENDING` |
| Q9 | The contrast of faint text | as the web, plus Increase Contrast |
| Q10 | Adopting a server lamp after a reinstall (contract A.3) | adopt it without words |
| Q11 | Finishing a transaction answered 403 `account` | keep it unfinished, pending the server change |
| Q12 | Where haptics play (D26) | hold completions, stamps, lighting; never taps |
| Q13 | Reduce Motion beyond the web (the glint, the paper's flight, the zoom); the breath under VoiceOver | as the web; VoiceOver's breath counts as even |
| Q14 | The 16 s reading wait shows nothing, and small screens must scroll for the remedy (back 7.5 #4, #5) | nothing shown; auto-scroll |
| Q15 | Plate masters and their licence record | keep the 896 px plates |
| Q16 | `AGENTS.md` describes the old product: which document does a Swift engineer follow? | the maps and this document; `AGENTS.md`'s language and material rules still hold |
| Q17 | "Not now" at the paywall drops the matter (D22) | drop it, as the web does |
| Q18 | The 18+ gate for a 29 February birthday, and whether the stop screen persists | 1 March; not persisted, so nothing about a minor is kept |
