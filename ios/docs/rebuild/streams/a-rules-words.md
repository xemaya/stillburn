# Stream A: Rules & Words

You are stream A of the native Swift rebuild of Stillburn. Your worktree is cut from `ios-rebuild` at the S0 skeleton.
Read [README.md](README.md) in this folder first: it holds the rules every stream shares.

## Read first

- `ios/docs/rebuild/architecture.md`: the header, §1, §3.1–3.5, §4.1–4.3, §8, §9.2, §9.8 and §9.9.
- `ios/docs/rebuild/s0-report.md`: "What each stream must know → A" and "Review fixes → Stream A lens".
- `ios/README.md`, `ios/StillburnKit/README.md` and `ios/tools/README.md`.

For the declarations of §3, the S0 code is authoritative.

## Your files

- `ios/StillburnKit/Sources/StillburnRules/**`, except `Keys/Keys.swift`;
- `Sources/StillburnParity/**`;
- `Tests/StillburnRulesTests/**` (S0's `KeysTests.swift` may stay or be folded in);
- `ios/tools/make-words.mjs`, `ios/tools/fixtures/**`, `ios/tools/parity/**` and `ios/tools/lint/rules-words.mjs`.

## Inputs

- `web/js/{rules,copy,safety,bounds,where,glyphs}.js`, `asking.js` markFor, `reading.js` compose, `mark.js` markOf,
  and the bija and IAST of the guardians data;
- the server's test corpora: `server/test/*.test.js` and `server/eval/cases/*.jsonl`;
- in `ios/docs/rebuild/`: `map-logic-words.md`, `tools-proposal/`, `fixtures-preview/` and `jsc-probe/`.

## Build

- **The generators.**
  - `make-words.mjs` writes `Words.generated.swift`, `InlineWords.generated.swift`, `Tables.generated.swift` (the 14
    rules.js tables, REMEDY_KEYS included), the Safety and Bounds pattern files, `Glyphs.generated.swift` (replacing
    S0's placeholder) and `LunarTable.generated.swift` (2,489 rows, 1900–2100).
  - The fixture generator writes the 14 fixture files of §4.2.
- **The facades of §3.2–3.5:** JS semantics, `Civil`, `Lunar.of`, the 49 rules.js exports, `Compose`, Words with the
  copy functions, Safety, Bounds and Where.
- **`NativeWords.swift`,** every entry COPY-PENDING.
- **`StillburnParity`,** fuzzing against JavaScriptCore.

## Acceptance (§9.2 and §9.9)

- **Fixtures.** Every §4.2 fixture test is green with 0 misses: calendar 73,414 days; safety 2,461; bounds 1,028;
  civil 5,767 over 11 zones; copy 1,007 + 3,817. `tableMatchesFoundation` is green.
- **Generators.** `make-words --check` and `make-fixtures --check` are stable: two runs give the same hashes. Then
  `node ios/tools/sync.mjs --check` runs your checks and the `exports` check (all 49 exports), clean.
- **Parity.** `StillburnParity --cases 100000` finds 0 differences.
- **Code.** There is no `Any` in generated code, `rules-words.mjs` is green, and `ios/test.sh` is green.
- **JS semantics.** `JSTests` cover the whitespace set, Final_Sigma, UTF-16 lengths, toFixed, round and mod.
- **Age.** `isAdult` cases cover the day before, on and after the 18th birthday, and 29 February.
- **The mark.** `Compose.markFor`, `markOf`, `markOfLamp` and `actNight` have the R3 signatures. They are checked
  against `readings.json` and new `marks.json` vectors:
  - every occasionInDays from 0 to 7, and 30;
  - route `when` with and without a night;
  - a plain knot gives nil;
  - a lamp missing its mark or lot gives nil.
- **No country.** `Where` handles no country, with the default for Q45 in `ios/docs/rebuild/open-questions.md`.

## S0 facts you build on

- Every Rules function except Keys traps with `fatalError("stream A")`.
- `Words.generated.swift` is a placeholder. Keep the shapes B's scripts already use: `ASK.bring`, `.hit`, `.miss`,
  `.shadow`, and `AI_NOTICE.version` "ai-2026-12-09".
- `HelpLine` is `{what, service, href}`, in copy.js's triple order. `Where.emergency(for:)` returns CRISIS.emergency's
  list, empty for `other`.
- `DayKey` already parses the way rules.js's parseDayKey does.
- Node's ICU and Apple's disagree on 447 lunar days, for example 2027-02-06 to 03-07. So the app ships its own table:
  `Lunar.of` is the only door to the Chinese calendar, and `FoundationLunar` is a cross-check only.
- Fixtures may contain no ideographs. The ideographic space and the CJK and fullwidth punctuation are written as
  `\uXXXX` (see `ios/tools/README.md`). Where a server corpus case holds Han, leave it out and record how many.

## Order

B and E are waiting on you: B for full-text walks and the real tables, E for `Rules.mansionName` and `Compose.markOf`.
Land in this order, and report each step:

1. the generated Words, Tables and Glyphs, plus the Rules facade;
2. Compose and the mark;
3. the full fixture suite;
4. Parity.
