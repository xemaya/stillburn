# Stream C, part 2: the back scripts (moved from B, 2026-12-10)

You are stream C. Your first gate is done. This brief adds the back half of B's work to yours; your own second gate
(`c-platform-server.md`) stays, and most of it needs exactly these scripts.

**Why.** B passed its day 1–2 gate (F02 across the network in the oracle), and its gate note estimates B alone at
about 10 days against the 6–8 planned. B proposed splitting off the back scripts at the file boundary of §9. They meet
C's work everywhere: the lamp, tends and closes, the packs, the keeping sheet and erase. So they move to C instead of
to a new stream.

## What moves from B to C

- **Scripts:** `Sources/StillburnFlow/Scripts/{Reading,Clearing,Mark,Lamp,Keeping}.swift`, the line-by-line ports of
  reading.js, clearing.js, mark.js, lamp.js and keeping.js, with `// js:` markers. `Keeping.swift` is S0's stub.
- **The oracle's back policies:** a new `ios/tools/walk/policy/back.mjs`, for trace, untie, burn, keep, gather, the
  sheet and theirStar. B makes `policy/index.mjs` load it.
- **Walks:** F10–F13, F17, F18, N01–N17 and N-golden: their walk files, goldens and tapes. Goldens and tapes are made
  by `run.mjs` only, never edited.
- **Tests:** `LampWordsTests` (the opener of map-flow-back 8.3, and the wrap of 8.5 at 24 and 26).

## What B keeps

- the oracle core: `walk/run.mjs`, the shim, the tape format and `TapeAPI`;
- Boot, Opening, Asking, Consent and Help, with their policies in `policy/index.mjs`;
- walks F01–F09, F14–F16 and F19–F24;
- the harness: the Swift gestures, `Invariants`, `StringChecks`, `script-map` and `ScriptMapTests`, the CLI,
  `KillTests`, `PrivacyTests` and `WalkTests`.

A change you need in one of B's files goes to B through the lead: write it under "LEAD REQUESTS" in your report.

## Read first

- `architecture.md` §5 (the oracle, walks, goldens and tapes) and §9.3.
- `map-flow-back.md` in full: the acts, the mark, the lamp, the nights table of §8.2 and the lamp words of §8.3–8.5.
- B's gate note `b-gate-f02.md` (the tape placeholders, matching and order rules) and E's note
  `E-native-scenes-fx.md`, section "给 B": what each act needs from the flow, with the web's timings. Both are in the
  session notes folder the streams share.
- The web modules in `web/js/` (reading, clearing, mark, lamp, keeping) and B's front scripts as they land, for the
  port's style.

## Order of work

1. **Now.** Port the five scripts against S0's Stage and the web. Test them with the Stage harness (`Harness.swift`,
   as `StageTests` does) where no walk exists yet. `Compose.reading` and the mark come from A's branch: A lands
   first (§9.7 step 3), and the lead tells you when.
2. **When B's oracle is on `ios-rebuild`.** The lead tells you when; rebase then. Write `policy/back.mjs`, generate
   your walks with `run.mjs`, and make them pass through `WalkRunner` on `TapeAPI`.
3. **Your second gate,** as the walks it needs exist: P01–P07 and R01–R06 with their `.ios.txt` goldens, the
   FlowHost behind F24b, N12b and N17, `FakeServer` against every tape, and the live walks.

## Acceptance (these walks, as §9.3 had them for B)

- Every back walk and N-golden passes in full text once A has landed, and N-golden's nights table equals
  map-flow-back §8.2.
- Every invariant holds, and zero model calls happen without consent.
- Every `oracle-gap` is listed in your report with its reason; the lead adds them to `DEVIATIONS.json`.
- `LampWordsTests` pass, `ios/test.sh --walks --ios-build` is green, and the README rules hold.
