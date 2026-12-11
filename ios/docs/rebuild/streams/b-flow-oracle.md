# Stream B: Flow & web oracle

You are stream B of the native Swift rebuild of Stillburn, and the critical path. Your worktree is cut from
`ios-rebuild` at the S0 skeleton. Read [README.md](README.md) in this folder first: it holds the rules every stream
shares.

## Scope change, 2026-12-10

The back scripts move to C ([c-back-scripts.md](c-back-scripts.md)): Reading, Clearing, Mark, Lamp and Keeping,
`policy/back.mjs`, walks F10–F13, F17, F18, N01–N17 and N-golden, and `LampWordsTests`. B keeps the oracle core, the
front scripts, their walks and the harness. Everything below that names the back half now belongs to C.

## Read first

- `ios/docs/rebuild/architecture.md`: the header, §1, §3.7–3.10, §3.13, §4.4, all of §5, §7, §8, §9.3, §9.8 and §9.9.
- `ios/docs/rebuild/s0-report.md`: "Departures", "What each stream must know → B", and "Review fixes → Stream B lens"
  and "Stage-fidelity lens".
- `ios/README.md`, `ios/StillburnKit/README.md` and `ios/tools/README.md`.
- The maps `map-flow-front.md` and `map-flow-back.md`.

For the declarations of §3, the S0 code is authoritative.

## Your files

- `ios/StillburnKit/Sources/StillburnFlow/Scripts/**`;
- `Sources/StillburnTestSupport/{WalkPolicy+Gestures,TapeAPI,Tape,StringChecks,Invariants}.swift`;
- `Sources/StillburnWalk/main.swift`;
- `Tests/StillburnFlowTests/**` (`Harness.swift` is yours now), except C's `PlatformWalkTests.swift`,
  `PhoneStateDecodeTests.swift`, `HostTests.swift`, `Walks/walks/{P,R}*.json` and `Walks/ios/{P,R}*`;
- `ios/tools/walk/**` and `ios/tools/script-map.mjs`.

## Build

- **The web oracle,** `ios/tools/walk/run.mjs` (§5.3):
  - a virtual clock;
  - the real server's `createApp`, in-process on 127.0.0.1: an in-memory store, `fakeLlm()` or no model, the stand-in
    App Store, and one 10,000-seat invite. Never a real host;
  - the DOM shim grown from `proto-script/js`, and the fx stub;
  - the lunar shim (R14) and reload (R6).

  It writes `golden/<id>.txt` and `tapes/<id>.json`, and `--check` is stable over two runs.
- **The scripts.** Every script in `Scripts/` is a line-by-line port of the web's async scripts, with `// js:` markers.
  The hash definition is in s0-report, "What each stream must know → B".
  - main.js goes in `Scripts/Boot.swift`, never `Main.swift`.
  - Deviations go in `Scripts/Native.swift`, marked `// native: <id>`.
- **The walks of §5.7:** F*, N* and N-golden, plus F07b, F19b, F24, F24b, N12b, N15, N16, N17 and the F14/N07 splits.
  - Goldens and tapes come from run.mjs only, never hand-edited.
  - `.ios.txt` goldens for deviation walks go to the lead for review.
- **The rest:**
  - `TapeAPI` and `StringChecks`;
  - `Invariants`: WordsOnlyWithConsent, GiftNeverLeaves, BirthDateNeverLeaves, TextNeverStored, PriceOnlyInShop,
    NoHanAnywhere, NoZodiac, OneLitLampOnServer and StepAlwaysAnswerable;
  - `WalkPolicy+Gestures`, which returns timed `WalkStep`s: events, then one reply;
  - `script-map.mjs` and the `StillburnWalk` CLI.

## Order (§9.3)

1. **The day 1–2 gate:** F02 runs across the network in the oracle (restate, reading, lamp), and its tape replays in
   Swift. Report when it passes.
2. The front scripts.
3. The back scripts.
4. The deviation functions with their `.ios` goldens.

Compare in `--structure` mode until A lands the real words, then in full text.

## Acceptance

- **Walks.**
  - Every F and N walk and N-golden passes in full text once A has landed.
  - N-golden's nights table equals map-flow-back §8.2.
  - `ios/test.sh --walks` is green.
- **Behaviour.**
  - Every invariant holds.
  - Zero model calls happen without consent.
  - Every `oracle-gap` is listed in your report with its reason. The lead adds them to `DEVIATIONS.json`.
- **Tests.**
  - `WalkTests`, parameterised over every walk.
  - `KillTests`, green over all walks.
  - `PrivacyTests`, and `ScriptMapTests` with `script-map --check` clean.
  - `LampWordsTests`: the opener of map-flow-back 8.3, and the wrap of 8.5 at 24 and 26.
- **Data.** Walk seeds of `PhoneState` are web-shaped JSON.

## S0 facts you build on

- `doors` and `shadows` are already ported, in walk S01.
  - Swap S0's private `S0Words` and `S0Keeping` for A's tables when A lands.
  - Delete S01 and its `.ios` golden when F01a-p exist.
- Gestures follow ui.js:
  - the hint goes at the press;
  - a new hint goes up 1400 ms after an early release;
  - the hold's reply comes at its completion frame.
- A walk's `buy` and `approve` are answered by the runner through the purchases service, not by your gestures.
- Until C lands `FakeServer`, ios-oracle walks run on `TapeAPI` replays.

## Port the web as it is

Port the web exactly as it is at `10ea427`, including known oddities, for example the next-lamp screen showing twice.
The lead regenerates goldens if the web changes.

## If B runs long

If B looks like overrunning 6–8 days, say so in your report. After your oracle gate, the lead can split off B-back
(Reading, Clearing, Mark, Lamp, Keeping, plus `policy/back.mjs`) at the file boundary (§9).
