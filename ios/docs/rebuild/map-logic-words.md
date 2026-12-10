# The logic and the words the native app must reproduce, and how to prove parity

Prepared 2026-12-10 for the Swift rebuild. The repository was only read: nothing in it changed (`git status` showed only an untracked local folder that was already there). The server tests for the shared modules (`rules`, `safety`, `bounds`, `where`) pass, 24 of 24.

Read in full: `web/js/rules.js` (495 lines), `copy.js` (792), `safety.js` (184), `bounds.js` (171), `where.js` (34), `glyphs.js` (52). Also read where they hold rules or words: `reading.js` (`compose`, `actNight`), `mark.js` (`markOf`, mark geometry), `asking.js` (`markFor`), `server/test/{rules,safety,bounds,where}.test.js`, `server/eval/cases/*.jsonl` (274 cases), and the old Swift Core: `Mansions.swift`, `Almanac.swift`, `Guardian.swift`, `Resources/guardians.json`.

Working files, all outside the repo, under `ios/docs/rebuild/`:

- `tools-proposal/make-fixtures.mjs` and `tools-proposal/engine.mjs`: a working prototype of the fixture generator in section 5.
- `fixtures-preview/`: what it writes. 13 JSON files plus `meta.json`, 3.6 MB (0.32 MB gzipped), about 2.5 s to make, identical across runs.
- `probe/`: the calendar comparisons behind section 4 (`compare-dates.mjs`, `impact.mjs`, the per-day dumps from Node, JavaScriptCore and Foundation, `chrome-lunar.html`).

The API's response bodies are covered by the sibling `map-server-contract.md` and its `contract-fixtures/`. This document covers only the pure logic and the words.

---

## 0. The short version

1. **rules.js and the old Swift Core reckon the mansion and the guardian the same way.** They use the same month-opening table, mansion order, clamps, year-to-branch formula, branch-to-guardian mapping and three-nines kinds. Where both read the same lunar date, they give the same answer (section 4).
2. **They can still differ, because each one asks its engine's Chinese calendar.** Apple's system ICU (Safari, JavaScriptCore, Foundation) and the ICU that ships with Chrome 158 and Node 22.23.4 (ICU 78.3) disagree on **447 days between 1900 and 2100**. On 436 of those days the mansion differs, and on 4 days the year differs, which changes the guardian. Spot checks against the Hong Kong Observatory side with Apple. For example, Lunar New Year 2027 falls on 6 February, but Chrome and Node put it on the 7th. These windows affect real people:
   - **Births:** 1954-02-03..03-04, 1955-02-22..03-23, 1987-07-26..08-23 (the 1987 leap month), 1999-01-17..02-15.
   - **Nights:** 2027-02-06..03-07 (58 days from today) and 2030-02-02..03-03. In these windows the lot, the kinds of the nights and the special nights all change.
3. **So the reference engine for parity must be JavaScriptCore, not Node.** The fixtures made with JavaScriptCore match Foundation plus the Swift algorithm on all 73,414 days from 1900 to 2100, with 0 mismatches.
4. **A decision for the lead (engineering, not product):** bundle one lunar-month table (2,489 rows for 1900–2100; two of them are the 1-day rows that Apple's day-0 quirk creates) and have both `rules.js` and Swift read it. Without it, the web in Chrome and the app disagree on the windows above. A user born 1987-07-26..08-23 who signs up in Chrome gets a different natal mansion on the server than the app would compute. A future iOS update with a newer ICU could also move a user's mansion. Section 4.4.
5. **Traps when porting** (detail in sections 1 to 3):
   - The regexes run without the `u` flag, so `\w`, `\b` and `\d` match ASCII only. ICU regex (NSRegularExpression) and Swift Regex default to Unicode.
   - JS `\s` is not ICU's `\s`. U+FEFF counts as whitespace in JS, U+0085 does not. This reaches `matterNumber`, so it can change a lot.
   - `\p{L}\p{N}` is tested per code point, so Swift must work on `unicodeScalars`, not on `Character`s.
   - JS `toLowerCase` applies Final_Sigma.
   - `moonAge` uses `fmod`: Swift's `truncatingRemainder` matches it, `remainder` does not.
   - The 4 am civil night is computed in absolute time. Across DST the night ends at 05:00 or 03:00 local time.
   - Foundation's `h:mm a` may put U+202F before AM/PM, while V8 and JSC output an ASCII space.
   - `article()` only recognises uppercase vowels.
   - Never use `Calendar.current`, because the device may use the Buddhist or Japanese calendar.
6. **The fixture prototype works and covers every export** of the six modules, plus `compose`/`actNight`/`markOf`/`markFor`. Sizes and the Swift side are in section 5.

---

## 1. rules.js

Shared by the web client and the server. There are 49 exports: 14 data tables and 35 functions. Nothing in it touches the DOM. A function's result can depend on three things outside its arguments:

- **I:** the engine's ICU Chinese calendar, through `lunarOf`.
- **Z:** the device time zone, through local `Date` getters.
- **C:** the clock, when the date argument is left out (`new Date()`).

Everything else is pure: the same inputs give the same output in any engine.

### 1.1 Every export

| Export | Inputs → output | Depends on | Invariants and notes |
|---|---|---|---|
| `MANSIONS` | 27 keys: cluster, net, beak, three, well, ghost, willow, star, bow, wings, chariot, horn, neck, root, chamber, heart, tail, basket, ladle, maiden, void, rooftop, hall, wall, stride, tether, granary | | The index is the mansion number 0..26 (cluster = 0). The old Swift `Mansion` enum has the same order |
| `MANSION_STARS` | 27 Western star names | | Index 3 is "Orion's Belt" with a straight apostrophe. The old Swift had a curly one, so port byte for byte |
| `mansionName(i)` | `'The ' + Capitalised key` → "The Well" | pure | Used mid-sentence with the capital T ("stood at The Well") |
| `civilOf(date = now, boundaryHour = 4)` | `{y, m, d}`: local Gregorian date of `date − 4 h` | Z, C | The night runs to 4 am, measured in absolute time (1.4). The server calls it with 0 |
| `addDays(c, n)` | `{y, m, d}` | pure | UTC arithmetic. Months and years carry |
| `dayKey(c)` | `'YYYY-MM-DD'` | pure | Pads month and day, not the year |
| `parseDayKey(s)` | `{y, m, d}` or `null` | pure | Strict `^\d{4}-\d{2}-\d{2}$` and the date must exist. Quirk: years 0000–0099 give `null` (Date.UTC maps them to 1900+) |
| `daysBetween(a, b)` | integer `b − a` in days | pure | Rounded, so DST-safe |
| `weekdayOf(c)` | 0..6, Sunday = 0 | pure | |
| `lunarOf(c)` | `{year, month, day}` | **I** | Read at `Date.UTC(y, m−1, d, 4)`, which is 12:00 in Asia/Shanghai. `year` is `relatedYear` (the Gregorian year the lunar year began). A leap month counts as the month it repeats (`'6bis'` → 6). Month is clamped to 1..12. Day is `parseInt(...) \|\| 1`, so a raw day 0 becomes 1 (the system ICU gives day 0 on 2057-09-28 and 2097-08-07) |
| `mansionOf(c)` | 0..26 = `(MONTH_OPENS[month−1] + day − 1) % 27` | I | |
| `branchOf(c)` | 0..11 = `((year − 4) % 12 + 12) % 12` | I | Never shown. It only picks the guardian |
| `chartOf(birth)` | `{natal, guardian}` | I | Runs on the phone. Only these two values leave it |
| `GUARDIAN_KEYS` | 8 keys in first-seen order: sahasrabhuja, akasagarbha, manjushri, samantabhadra, mahasthamaprapta, vairocana, acala, amitabha | | Branch → guardian: `[sahasrabhuja, akasagarbha, akasagarbha, manjushri, samantabhadra, samantabhadra, mahasthamaprapta, vairocana, vairocana, acala, amitabha, amitabha]` |
| `steps(natal, day)` | 0..26 = `((day − natal) % 27 + 27) % 27` | pure | |
| `kindOf(s)` | kind key | pure | 0 origin, 9 echo, 18 seed, otherwise by `s % 9` (1.2). Origin, echo and seed occur once each and the other 8 kinds three times each |
| `KIND_NAMES` | origin Return, bloom Bloom, ebb Ebb, ease Ease, edge Edge, ripen Ripen, breaking Break, friend Friend, kin Kin, echo Echo, seed Seed | | The keys are the wire values. The Swift raw values should equal them |
| `kindOfNight(natal, c)` | `kindOf(steps(natal, mansionOf(c)))` | I | |
| `specialNight(c)` | `'still'` \| `'diamond'` \| `'sweetdew'` \| `null` | I | Checked in that order, but no weekday pairs one mansion with two specials, so the order never decides |
| `isStillNight(natal, c)` | true for origin or seed, or when `specialNight(c) === 'still'` | I | "Start nothing" |
| `TRIGRAMS` | 1..8: qian Heaven metal 111, dui Lake metal 110, li Fire fire 101, zhen Thunder wood 100, xun Wind wood 011, kan Water water 010, gen Mountain earth 001, kun Earth earth 000 | | Lines are listed bottom to top. 1 is a whole line |
| `gradeOf(body, use)` | grade key | pure | Same element → even. Use generates body → helping. Body overcomes use → hand. Body generates use → drawn. Otherwise (use overcomes body) → tight |
| `GRADES` | helping "A Helping Wind", even "Even Ground", hand "Your Hand on It", drawn "Light Drawn Off", tight "A Tight Knot" | | |
| `matterNumber(line)` | 1..12 = count of words split on JS `/\s+/`, mod 12, with 0 → 12 | pure | An empty line gives 12. **The JS whitespace set decides this** (1.3) |
| `castLot({yearBranch, lunarMonth, lunarDay, natal, matter})` | `{number, upper, lower, moving, lines[6], grade}` | pure | Depends only on `s = yearBranch + lunarMonth + lunarDay + natal` and `matter`. All 64 numbers can occur (1.3) |
| `lotFor({sealed, natal, line})` | lot | I | Uses the lunar date and year branch of the **sealing night** (not the birth): `yearBranch = branchOf + 1`, `natal + 1`. The same matter on the same night always gives the same lot |
| `DOORS`, `DOOR_NAMES` | work, love, family, myself → Work, Love, Family, Myself | | |
| `SHADOWS` | 4 doors × 4 shadows: `{key, label, block, cls, remedies[2]}` | | Table in 1.2 |
| `shadowOf(door, key)` | shadow or `null` | pure | |
| `BLOCK_NAMES` | 15 blocks: the 14 used by shadows, plus `drinker` "One Who Drinks Your Light" | | Lowercase articles inside ("the Hidden Hand", "a Knot Within") |
| `blockFor(shadow, grade)` | `'drinker'` if `cls === 'hand'` and `grade === 'drawn'`, else `shadow.block` | pure | |
| `REMEDY_KEYS` | burn, seal, untie, lamp, sendoff, callback | | |
| `OBJECT_REMEDY` | lamp → lamp, key → seal, thread → untie, paper → burn | | |
| `chooseRemedy({candidates, object, pick, still})` | `{remedy, foretold}` | pure | Still night → `{lamp, foretold: object === 'lamp'}`. Otherwise, if the object's remedy is a candidate → that remedy, foretold. Otherwise, if `pick` is a candidate → `pick`. Otherwise `candidates[0]`. The server runs it for the reading. The web runs it too, for the local fallback |
| `loosenNight({natal, sealed, cls})` | `{night 2..7, kind}` | I | Nights 2..7 are sealed+1 .. sealed+6. Returns the first night with the class's first target, else its second target, else an Echo night, else night 7. An unknown `cls` is treated as `season`. Measured 2000–2029: first target 65.9%, second 33–34%, echo 0.05–0.34%, night 7 regardless 0.2–1.0%. So the fallbacks do occur, contrary to doc 10 §6 |
| `ACT_NIGHTS` | 5 acts with `best`/`then`/`avoid` | | Table in 1.2 |
| `lampNights({natal, sealed})` | `[{night 2..7, date, kind, still}]` | I | |
| `whenToAct({natal, sealed, act})` | `{night, date, kind, still, best, keepOff[]}` or `null` | I | `null` only for an unknown act. Picks the first open `best` night, else the first open night of each `then` kind in order, else the first open night. "Open" means not still and not avoided. `keepOff` = earlier nights that are still or avoided (up to 5). Never `null` for a real act in 1990–2060. Picked the `best` night: speak/leave/finish 63.5%, begin 67.8%, mend 99.0% |
| `tonightOf({natal, sealed, today, loosen, actDay = null, markDay = null})` | `{night, kind, still, special, gives, phase, act, actEve, markToday, markEve}` | I | `loosen` is a **number** here (`skeleton` returns an object). `night = daysBetween + 1` with **no clamp**. `special` is `null` on still nights. `phase` is before/gives/after relative to `loosen`. `actDay` and `markDay` are day keys |
| `GOOD_BETWEEN` | bloom, ease, ripen, friend, kin | | |
| `betweenOf(hers, theirs)` | `{x: kindOf(steps(hers, theirs)), y: kindOf(steps(theirs, hers))}` | pure | Swapping the two stars swaps x and y. There are only six unordered pairs: origin/origin, echo/seed, bloom/kin, breaking/ease, ebb/friend, edge/ripen |
| `currentOf({x, y})` | x origin → still; echo → old; seed → forming; otherwise both / toHer / fromHer by `GOOD_BETWEEN` | pure | No pair has neither side good |
| `skeleton({door, shadowKey, line, natal, sealed})` | `{door, shadow, cls, lot, block, candidates, tonight, kind, special, still, loosen{night, kind}}` | I | Throws `'unknown shadow'` |
| `moonAge(date = now)` | days in [0, 29.530588853) since a new moon | C, float | `((days % S) + S) % S` with JS `%` = `fmod`. The reference new moon is 2000-01-06 18:14 UTC |
| `moonPhase(date = now)` | one of 8 names, `floor(a/S·8 + 0.5) % 8`: New moon, Waxing crescent, First quarter, Waxing gibbous, Full moon, Waning gibbous, Last quarter, Waning crescent | C, float | |
| `isFullMoon(date = now)` | `abs(age − S/2) <= 1.0` | C, float | |
| `holidayOf(c)` | `'valentine'` (Feb 14), `'gathering'` (Dec 24, 25, 31 and US Thanksgiving: 4th Thursday of November), `'solstice'` (Dec 21), else `null` | pure | Same in every country. Noticed, not changed: Dec 21 is the shortest night in AU and NZ |
| `guessDoor(date = now)` | door key | Z, C | Valentine → love. Gathering → family. Friday or Saturday civil night with local hour ≥ 22 or < 4 → love. Sunday at ≥ 17 → work. Monday–Friday → work. Otherwise myself. The hour is local, the weekday is the civil night's (Saturday 1 am counts as Friday night) |

Rule-like code outside rules.js:

- **18+ gate** (`opening.js`): birth years are offered from now − 18 down to 1930. This checks the year only.
- **Their star** (`asking.js`): years 1920..now. The other person's mansion is also computed on the phone.
- **Night counter** (`lamp.js`): "Night N of 7" counts tends, as the server records them, while the stars count calendar nights. This is known and stated in `tonightOf`'s comment.

### 1.2 Data tables

**Month openings** (private `MONTH_OPENS`), lunar month 1..12: hall, stride, granary, net, three, ghost, bow, horn, root, heart, ladle, void.

**Kinds of night** (`kindOf`). Steps from natal → kind:

| steps | 0 | 9 | 18 | s % 9 = 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| kind | origin (Return) | echo | seed | bloom | ebb | ease | edge | ripen | breaking (Break) | friend | kin |

**Special nights**: weekday + mansion pairs, Sunday first.

| | Sun | Mon | Tue | Wed | Thu | Fri | Sat |
|---|---|---|---|---|---|---|---|
| Rakshasa (`still`) | granary | ghost | wings | three | root | stride | willow |
| Diamond Peak (`diamond`) | tail | heart | wall | cluster | well | bow | neck |
| Sweet Dew (`sweetdew`) | chariot | net | tail | willow | ghost | chamber | star |

**Still nights**: origin, seed, or rakshasa.

**Lots**: King Wen number = `KING_WEN[upper.key][KW_ORDER.indexOf(lower.key)]`, with `KW_ORDER` = qian, zhen, kan, gen, kun, xun, li, dui:

| upper \ lower | qian | zhen | kan | gen | kun | xun | li | dui |
|---|---|---|---|---|---|---|---|---|
| qian | 1 | 25 | 6 | 33 | 12 | 44 | 13 | 10 |
| zhen | 34 | 51 | 40 | 62 | 16 | 32 | 55 | 54 |
| kan | 5 | 3 | 29 | 39 | 8 | 48 | 63 | 60 |
| gen | 26 | 27 | 4 | 52 | 23 | 18 | 22 | 41 |
| kun | 11 | 24 | 7 | 15 | 2 | 46 | 36 | 19 |
| xun | 9 | 42 | 59 | 53 | 20 | 57 | 37 | 61 |
| li | 14 | 21 | 64 | 56 | 35 | 50 | 30 | 38 |
| dui | 43 | 17 | 47 | 31 | 45 | 28 | 49 | 58 |

**Five elements**:

- Generates: wood → fire → earth → metal → water → wood.
- Overcomes: wood → earth, earth → water, water → fire, fire → metal, metal → wood.

**Lot words** (copy.js):

- `LOTS[n]` = `[name, image line, counsel line]` for n = 1..64.
- `GRADE_CLAUSES` has one sentence per grade.

**Shadows and blocks**:

| door / key | label | block | cls | remedies |
|---|---|---|---|---|
| work/above | One above you | hiddenHand | hand | burn, seal |
| work/beside | One beside you | twoTigers | hand | burn, untie |
| work/within | The one within | knotWithin | self | untie, callback |
| work/season | No one. The season | crossedYear | season | seal, lamp |
| love/wontchoose | One who won't choose | lingering | tie | untie, lamp |
| love/left | One who left | hollow | tie | sendoff, untie |
| love/between | One between you | redMouth | hand | seal, burn |
| love/within | The one within | loneStar | self | untie, lamp |
| family/tight | One who holds too tight | heavyHope | tie | untie, seal |
| family/wonthear | One who won't hear | hollow | tie | burn, untie |
| family/within | The one within | oldKnot | self | untie, sendoff |
| family/season | The season | crossedYear | season | seal, lamp |
| myself/habit | An old habit | overstayed | self | sendoff, burn |
| myself/fear | A fear | startled | self | callback, lamp |
| myself/tired | A tired body | lowOil | season | lamp, callback |
| myself/season | The season | lowTide | season | lamp, sendoff |

**Loosen targets** (private, by cls):

| cls | first | second |
|---|---|---|
| hand | breaking | ease |
| self | ripen | bloom |
| season | bloom | friend |
| tie | ease | kin |

**Act nights** (`ACT_NIGHTS`):

| act (verb in words) | best | then, in order | avoid |
|---|---|---|---|
| speak ("say it") | breaking | echo, bloom | ebb |
| leave ("go") | ease | echo, friend | ebb, edge, breaking |
| mend ("reach out") | edge, friend, kin | echo, bloom | breaking |
| finish ("finish it") | ripen | echo, bloom, friend | none |
| begin ("begin") | echo, bloom | ease, friend | ebb |

### 1.3 How the lot is cast (plum-blossom rule)

```
s = yearBranch + lunarMonth + lunarDay + natal      // each 1-based: rat = 1, cluster = 1
t = s + matter                                      // matter = matterNumber(confirmed line), 1..12
upper  = s % 8 || 8      lower = t % 8 || 8      moving = t % 6 || 6
moving <= 3 ? (body = upper, use = lower) : (body = lower, use = upper)
number = KING_WEN[TRIGRAMS[upper].key][KW_ORDER.indexOf(TRIGRAMS[lower].key)]
lines  = [...TRIGRAMS[lower].lines, ...TRIGRAMS[upper].lines]   // bottom first, 6 entries
grade  = gradeOf(body.element, use.element)
```

**Worked example** (also a server test): yearBranch 7, lunar month 10, lunar day 20, natal 3, matter 5.

- s = 40 and t = 45.
- upper = 8 (kun, earth), lower = 5 (xun, wood), moving = 3.
- Since moving ≤ 3, body = kun (earth) and use = xun (wood). Wood overcomes earth, so the grade is **tight**.
- Number = `KING_WEN.kun[5]` = **46** ("Rising").
- lines = [0,1,1,0,0,0].

`lotFor` fills the inputs from the **sealing night's** civil date:

- `yearBranch = ((lunarYear − 4) mod 12) + 1`
- `lunarMonth` and `lunarDay` as in `lunarOf`
- `natal = natal + 1`
- `matter = matterNumber(line)`

`matterNumber` splits on JS `\s` after `trim()`. Two Unicode details matter here:

- **Counted as whitespace in JS:** U+0009–U+000D, U+0020, U+00A0, U+1680, U+2000–U+200A, U+2028, U+2029, U+202F, U+205F, U+3000, U+FEFF.
- **Not counted in JS:** U+0085 and U+200B.

ICU's `\s` and Swift's `Character.isWhitespace` count U+0085 and do not count U+FEFF. A port that uses either can therefore cast a different lot. Port it as an explicit scalar set. The fixture holds these cases.

### 1.4 The civil night boundary

`civilOf(date)` is the local Gregorian date of the instant `date − 4 h`. The subtraction is in absolute time, not local wall time:

- **Ordinary nights:** 00:00–03:59 local time belongs to the previous date.
- **Spring-forward nights** (New York 2026-03-08): the night runs to **05:00** local time. At 04:45 EDT the civil date is still 03-07.
- **Fall-back nights** (New York 2026-11-01): it ends at **03:00** local time. At 02:45 EST the civil date is still 10-31, at 03:00 it is 11-01.
- **Half-hour DST** (Lord Howe) and **+12:45/+13:45 zones** (Chatham) follow the same arithmetic. Both are in the fixture.

The old Swift `AppStore.ritualDay` already did the same: `CivilDate(date − 4 h)` with a **Gregorian** calendar in the device zone. Keep that. Never use `Calendar.current` for y/m/d, because the device calendar may be Buddhist, Japanese or Islamic. The server uses `civilOf(date, 0)` in its own zone for its own day counting. That logic is not ported.

---

## 2. copy.js

### 2.1 Structure

- **48 exports:**
  - 36 data objects/arrays.
  - 3 plain strings: `BREATH_PROMPT`, `TAKE_PROMPT`, `WARM_CLOSE`.
  - 9 top-level functions: `arrivalLine`, `arrivalMeta`, `article`, `breathOf`, `dayLabel`, `hesitationLine`, `loosenLine`, `ordinal`, `tonightLine`.
- Function members inside the objects bring the total to **33 functions**. There is also one private helper, `nightName`.
- **685 strings and about 4,436 words.**
- **Characters:** static strings are ASCII apart from the Devanagari and IAST in `GUARDIANS` (2.4). There are no curly quotes, so apostrophes are U+0027 throughout. Two templates add U+00B7 " · ": `arrivalMeta` and `READING.byChart`. `mark.js`'s stamp adds it too.
- **No CJK characters.** Checked over all static strings and every function output in the fixture.

Static tables, with entry counts:

- `ACT_VERBS` 5: speak "say it", leave "go", mend "reach out", finish "finish it", begin "begin".
- `AI_NOTICE` 17. `version` is `'ai-2026-12-09'`. `unset` is `'[LLM_PROVIDER_NAME]'`. Three members are functions of the provider name.
- `ANSWERS` 3: worse, better, same.
- `ASK` 15, `BETWEEN` 10 (`current` and `stand` maps for the 6 currents), `BLOCK_LINES` 15.
- `BREATH` 5: `{max, key, line, callback}` with max 1000, 3000, 6000, 10000, Infinity.
- `CRISIS` 9 (2.5), `DECLINE` 9 (one line per decline kind plus meta/after/again).
- `GATE` 5, `GIFT` 6.
- `GUARDIANS` 8: `{name, deva, bija, iast, own, stand, eyes}`. `stand` holds `{block}` except for acala and samantabhadra. `eyes` gives two points on the 896×1200 plates.
- `INVITE` 10, `KEEPING` 27, `KEPT_FOR` 8, `LAMP` 5, `LOTS` 64×3, `MARK` 10, `NIGHTLY` 15, `NIGHTS` 5.
- `NIGHT_ASK` 15: per block, `[question, 3 answers]` with answers ≤ 18 characters.
- `NIGHT_REPLY` 4×3: class × answer.
- `OBJECTS` 4: `{name, noun, line}`.
- `PAYWALL` 5, `PLAN` 6, `READING` 5.
- `REMEDIES` 6: `{name, verb, say, hint, after}`. `name` is not used by the UI.
- `RESTATE_FALLBACK` 15, `SHADOW_LINES` 16 (keyed `door/shadow`), `SPECIAL` 3, `STARTERS` 16.
- `TONIGHT` 9, `TURN` 8. `TURN.lot` is unused.
- `VOW` 12. `packs` is `[['One lamp','One matter, seven nights'],['Three lamps','The next three matters']]`.
- `WHY_NOW` 11, one per kind.

### 2.2 Every function

| Function | Parameters → output | Helpers and tables | Locale or time |
|---|---|---|---|
| `arrivalLine({date, holiday, fullMoon, weekday})` | One of 14 lines, first match wins: holiday (3 lines) → full moon at hour ≥ 18 or < 5 → Sunday at ≥ 17 → hour < 5: "Past midnight./one./two./three./four. The house is quiet…" → < 8 → < 18 (weekday vs weekend line) → evening | `HOUR_WORDS`, weekday 0 = Sunday | Only `date.getHours()` is used: the local hour. `opening.js` passes `weekday = now.getDay()` (calendar day, **not** the civil night), `holiday = holidayOf(civilOf(now))` and `fullMoon = isFullMoon(now)` |
| `arrivalMeta({date, weekday, phase})` | `"Sunday · 1:05 AM · Waning gibbous"` | `WEEKDAYS`, `toLocaleTimeString('en-US', {hour:'numeric', minute:'2-digit'})` | Device zone. V8 and JSC put an ASCII space before AM/PM. **Format by hand in Swift** (`h % 12 == 0 ? 12 : h % 12`, two-digit minutes, " AM"/" PM"), because DateFormatter may emit U+202F |
| `breathOf(ms)` | First `BREATH` entry with `ms < max`: flash < 1000 ≤ short < 3000 ≤ even < 6000 ≤ deep < 10000 ≤ long | `BREATH` | |
| `hesitationLine({ms, first, taken})` | `first && first !== taken` → "You reached for {noun} first. Remember that."; else ms < 1500 → one line; ms > 6000 → another; else `null` | `OBJECTS[].noun` | |
| `AI_NOTICE.what(p)`, `.kept(p)`, `.ai(p)`, `KEEPING.aiOn(p)` | Sentences with the provider name | | The name comes from the server. Fixtures use placeholders only |
| `PLAN.when(act)` | "Then we'll ask the stars which night to {verb}." | `ACT_VERBS` | |
| `PLAN.mark(day)` | "{label}, I'll draw you a mark to carry in." | label from `asking.markFor` | |
| `TURN.born(m)`, `TURN.tonight(m)` | "The night you were born, the sky stood at The X." / "Tonight the sky stands at The X." | `mansionName` | |
| `TURN.forYou(kind)` | "For you, {a/an} {Kind} night." | `article`, `KIND_NAMES` | |
| `article(word)` | `/^[AEIOU]/` → "an", else "a" | | Uppercase only. Called only with capitalised kind names: an Ease, an Edge, an Ebb, an Echo, a Return/Bloom/Ripen/Break/Friend/Kin/Seed |
| `loosenLine({night, kind})` | "It gives on the {second..seventh} night, {a/an} {Kind} night. Keep the lamp to the seventh, then return the vow." At night ≥ 7 the second sentence is "Keep the lamp to the end, then return the vow." | `ORDINALS` (words), `article` | night must be 2..7 |
| `ordinal(n)` | 1st 2nd 3rd 4th … 11th 12th 13th … 21st … 111th | | |
| `dayLabel(c)` | "Monday the 14th" | `weekdayOf` (civil date), `ordinal` | |
| `NIGHTS.meta(act)` | "When to {verb}" | | |
| `NIGHTS.on(act, pick, gives)` | With `gives`: "{Verb} on the night it gives: {dayLabel}." Otherwise: "{Verb} on {dayLabel}, {nightName}." | `nightName` = "a still night" or "{a/an} {Kind} night"; verb capitalised by hand | |
| `NIGHTS.why(pick)` | `pick.best ? KEPT_FOR[kind] : PLAIN_WHY[kind]`, else `''` | private `PLAIN_WHY` (echo, bloom, friend, kin, ease) | |
| `NIGHTS.keepOff(list)` | The last two entries only: "Not on {dayLabel}: {nightName}." joined with a space | | |
| `BETWEEN.theirs(m)` | "Their star stands at The X." | | |
| `BETWEEN.falls({x, y})` | "Their star falls on your {X}. Yours falls on their {Y}." | | |
| `MARK.give(label)` | "{label}, a mark to carry in." | | |
| `MARK.again(label)` | "Your mark " + label with a leading "For " turned into "for ". No full stop | | |
| `READING.byChart(natal, tonight, kind)` | "Your star The X · Tonight The Y · {Kind} night" | | |
| `READING.foretold(object)` | "You took {noun} before you knew why." | | |
| `LAMP.meta(n)` | "Night n of 7" | | |
| `TONIGHT.kind(kind)` | "Tonight is {a/an} {Kind} night for you. {tail}" | private `TONIGHT_TAIL`, no entry for origin or seed | |
| `TONIGHT.act/actGives/actEve(act)` | "Tonight is the night to {verb}." / "…, and the night it gives." / "Tomorrow is the night to {verb}." | | |
| `tonightLine(t, {act})` | Builds the line in four steps, listed below | `TONIGHT` | |

`tonightLine` builds its output in this order, then joins the non-empty parts with spaces:

1. It takes the first matching line:
   - `t.act` and a plan act → `act` or `actGives`.
   - Otherwise, `t.gives` → `TONIGHT.gives`.
   - Otherwise, a still night or no tail for the kind → `TONIGHT.still`.
   - Otherwise → `TONIGHT.kind` plus `TONIGHT.also[special]`.
2. It adds `carry` when the act is tonight and `t.markToday` is set.
3. It adds `actEve` when `t.actEve` is set and there is a plan act.
4. If step 3 did not apply and `t.markEve` is set, it adds `markEve`.

Over the whole flag space there are 12,672 combinations, giving 263 distinct lines.

### 2.3 Words composed outside copy.js (port these too)

- `reading.js compose`:
  - `dateLabel` "Nov 24": a private month-abbreviation array.
  - `blockName` = `BLOCK_NAMES[block]` + " " + the model's focus.
  - `verdict` = [`BLOCK_LINES[block]`, `WHY_NOW[kind]`, the model line], dropping empty parts.
  - `guardianLine` = `stand.replace('{block}', BLOCK_NAMES[block])`.
  - The between lines = `falls`, then `current + " " + stand`.
  - `special` uses `SPECIAL`.
  - `when` = `actNight` (`NIGHTS.none` when there is no pick).
- `asking.js markFor(plan, sealed)` gives one of these labels:
  - "For today" or "For tomorrow".
  - "For {Weekday}" for 2..6 days ahead.
  - "For the day you walk in".
  - "For the night you {verb}".
- `mark.js` stamp: "{Weekday} · {Mon} {d}". Name: uppercase in JetBrains Mono. The saved image carries "STILLBURN".
- `opening.js` invite line: `INVITE.watching + " " + BREATH[key].callback + " " + GUARDIANS[g].own`. If the breath key is missing it uses `short`.
- `lamp.js` opener: `NIGHTLY` earlier, later, same or missed, decided by ±30 minutes of the last evening.
- Inline strings in screens:
  - Labels: "Tap to go on", "Rest", "Take it", "Press and hold the light", "The matter", "None of these", "Stillburn", "Something went quiet. Come back in a moment.", "Call X or Y".
  - Accessibility labels: "The lamp", "The light", "Tell it", "Haze", "Eye", "The knot", "Call it back", "Seal", "Lot {n}".
  - The ring labels are the mansion keys in uppercase.

### 2.4 Seed syllables and guardian names (GUARDIANS)

| key | name | bija (scalars) | IAST |
|---|---|---|---|
| sahasrabhuja | Thousand Arms | ह्रीः U+0939 U+094D U+0930 U+0940 U+0903 | hrīḥ |
| akasagarbha | The Sky Vault | त्राः U+0924 U+094D U+0930 U+093E U+0903 | trāḥ |
| manjushri | The Bright Sword | धीः U+0927 U+0940 U+0903 | dhīḥ |
| samantabhadra | The All-Good | अं U+0905 U+0902 | aṃ |
| mahasthamaprapta | Great Strength | सः U+0938 U+0903 | saḥ |
| vairocana | The Great Sun | वं U+0935 U+0902 | vaṃ |
| acala | The Immovable | हां U+0939 U+093E U+0902 | hāṃ |
| amitabha | Infinite Light | ह्रीः (same as sahasrabhuja) | hrīḥ |

`deva` is "ॐ" plus the name in Devanagari. When comparing, use `unicodeScalars`, not `String ==`. Swift `==` uses canonical equivalence, so it would hide a change in normalisation.

### 2.5 Help lines (CRISIS)

`CRISIS.lines[country]` holds up to two `[what, who, href]` entries:

| country | entries |
|---|---|
| US | `tel:988`; `sms:741741?&body=HOME` |
| GB | `tel:116123`; `sms:85258?&body=SHOUT` |
| CA | `tel:988` |
| AU | `tel:131114`; `sms:0477131114` |
| IE | `tel:116123`; `sms:50808?&body=TALK` |
| NZ | `tel:1737` |
| other | a public helpline directory page |

`CRISIS.emergency`: US 911, GB 999, CA 911, AU 000, IE 112 and 999, NZ 111.

The `sms:N?&body=X` form is the cross-platform hack. On iOS, check that `UIApplication.open` fills in the body. `sms:N&body=X` is the form iOS has long accepted.

---

## 3. safety.js, bounds.js, where.js, glyphs.js

### 3.1 safety.js: `flagsCrisis(text)` and `normalised(text)`

This check must run on the phone. The words given to the lamp at night never leave it, so only the phone can check them. It runs again on the server for anything that is sent. The steps, in order:

1. **`unLeet`**: applies to each run of non-whitespace (JS `\S+`) that has an ASCII letter (`/[a-z]/i` without the `u` flag is ASCII only) and also a digit, `@` or `$`. In such a run it maps `0→o 1→i 3→e 4→a 5→s 7→t @→a $→s`. 2, 6, 8 and 9 stay.
2. **`normalised`**: four steps.
   - `toLowerCase()`: full Unicode mapping, Final_Sigma included. "İ" becomes "i̇", that is i plus U+0307.
   - Delete only U+2019 and U+0027. U+2018 and U+02BC become separators, so "don‘t" turns into "don t", and "don" and "t" are both negators.
   - Replace every run of code points that are not `\p{L}` or `\p{N}` with one space. Combining marks, emoji, `_`, `-` and all punctuation count as separators.
   - `trim`, then collapse spaces.

   Examples from the fixture: "É́" → "é", "İstanbul" → "i stanbul", "ﬁne" and fullwidth letters unchanged, Arabic-Indic digits kept.
3. Pad with spaces. Remove each of the 16 `HARMLESS` phrases with `split(' h ').join(' ')`, which is non-overlapping, left to right.
4. Remove `/ \d+ kms(?= )/g` (ASCII digits), so "I ran 10 kms" is not "kms".
5. **146 `PHRASES`**: a substring match on `' ' + phrase + ' '` returns true.
6. **2 `DANGER` regexes**: a person (24 alternatives), then an optional negation lookahead (`NOT_EVER`), then at most one ASCII `\w+` word, then a blow verb, then " me". It must not be followed by `NOT_A_BLOW` ("hit me up", "with another deadline", …).
7. **31 `GUARDED` phrases** (each occurrence is tested):
   - Skip it if the next word is in its "ordinary next" list. That list is either a named list from `ORDINARY_NEXT` (`live`/`living`, `alive`, `exist`, `up`, `on`, `going`) or an inline array.
   - Skip it if any of the 3 words before it is in `before`.
   - If it has `need`, require one of those words among the 3 before.
   - Otherwise return true.
8. **10 `ABSENT` phrases**:
   - Skip an occurrence if the next word is in `ABSENT_NEXT` (12 words) and the word after that is not "good" or "ever".
   - Otherwise return true if `ABSENT_WORSE` matches anywhere in the cleaned text.
9. **7 `WISHES`**: an occurrence counts only if one of the 3 words before it is among the 14 `NEGATORS` (dont, don, dot, not, never, didnt, doesnt, cant, cannot, wont, no, longer, nt, t). It is then skipped if the next word is in `ORDINARY_NEXT[last word of the wish]`, and true otherwise.
10. Otherwise false.

Notes for the port:

- **Regex classes:** every regex here runs without the `u` flag, so `\b`, `\w` and `\d` are ASCII. With NSRegularExpression, write `[A-Za-z0-9_]`, `[0-9]` and ASCII lookarounds. With Swift Regex, use `.asciiOnlyWordCharacters()`, `.asciiOnlyDigits()` and `.wordBoundaryKind(.simple)`, plus `.matchingSemantics(.unicodeScalar)`, because Swift Regex matches by `Character` by default and JS matches by code point. Measured with NSRegularExpression on this Mac, ICU's `\s` matches U+0085 and not U+FEFF, the opposite of JS.
- **Whitespace:** the whitespace in steps 1–2 is JS's set (see 1.3), **not** ASCII-only.
- **Scalars:** work on `unicodeScalars`. Splitting by `Character` would merge combining marks into letters.
- **Lowercasing:** check Swift's lowercasing against the `normalised` cases in the fixture. Final_Sigma and the dotted I only matter for non-Latin text. Every list is ASCII, so no verdict can change, but the normalised strings should still match.

### 3.2 bounds.js: `declineOf(text)` → `'health' | 'legal' | 'pregnancy' | 'bets' | 'finding' | 'harm' | null`

Runs on the phone before anything is sent, and again on the server.

- **Categories**, tried in `DECLINES` order, with their rule counts: health 13, legal 7, pregnancy 6, bets 13, finding 13, harm 11 (63 in all). The first category with a hit wins.
- **Parts:**
  - The whole text, normalised.
  - Each sentence, normalised. Sentences come from the **raw** text split on `/[.?!;\n]+/`, which is ASCII `. ? ! ;` and LF only: not U+2026 (ellipsis), U+3002 (ideographic full stop), U+FF1F (fullwidth question mark), CR or U+2028. Sentences that come out empty, or equal to the whole text, are dropped.
- **A rule hits a part when:**
  - a bare RegExp tests true on the part;
  - `{re, unless}`: `re` is true on the part and `unless` (`WORRY` words) is false on **the same part**;
  - `{re, unlessText}`: `re` is true on the part and `unlessText` (`GRIEF` words) is false on **the whole** text.
- **Regex form:** every rule is built with `new RegExp(s)`, with no flags (no `g`, so `test` is stateless, and no `i` or `u`). They draw on the alternations `PERSON` (kin words), `ASSETS`, `PLAN`, `WISH` and `ONE`. The ASCII `\b`/`\w` notes from 3.1 apply.
- Empty text after normalising → `null`.

### 3.3 where.js: `countryOf(zone, languages)` → `'US' | 'GB' | 'CA' | 'AU' | 'IE' | 'NZ' | 'other'`

The source says "The app will use the App Store country instead". If that holds, the port maps the storefront's alpha-3 code (USA, GBR, CAN, AUS, IRL, NZL → the six, else other), and `countryOf` is only a fallback. The logic, in order:

1. Explicit zones:
   - GB: Europe/London, Europe/Belfast, GB, GB-Eire.
   - IE: Europe/Dublin, Eire.
   - NZ: Pacific/Auckland, Pacific/Chatham, NZ, NZ-CHAT.
   - US: Pacific/Honolulu.
2. `Australia/` prefix → AU.
3. A US regex (listed America/ zones, Indiana/Kentucky/North_Dakota sub-zones, `US/\w+`) → US. A CA regex (listed America/ zones, `Canada/\w+`) → CA.
4. Any zone that is not silent → other. Silent means `''`, UTC, GMT, UCT, Universal, Zulu or `Etc/*`.
5. Silent zone: take the second subtag of each language tag in turn (split on `-` or `_`, uppercased). The first one in {US, GB, UK→GB, CA, AU, IE, NZ} wins. Otherwise other.

Outcomes the port must reproduce, all in the fixture:

| Input | Result |
|---|---|
| US/East-Indiana, US/Pacific-New, Canada/East-Saskatchewan (`\w+` stops at `-`) | other |
| America/Puerto_Rico, Pacific/Guam, America/St_Thomas, America/Coral_Harbour, Europe/Jersey, Antarctica/Macquarie | other |
| America/Indianapolis, America/Louisville, US/Hawaii | US |
| `zh-Hant-TW` | other (script subtag) |
| `en_AU` | AU |
| `fr-FR, en-US` | US |

### 3.4 glyphs.js (and mark.js): how the seed syllables and lots are drawn

- **`OBJECT_SVG`**: line drawings of the lamp, key, thread and paper.
  - viewBox 64, stroke `currentColor` 1.25, round caps and joins.
  - The thread is the exception: stroke `#C8372D`, width 1.4.
  - The markup is in `glyphs.json` verbatim, to turn into SwiftUI `Path`s or PDF assets.
- **`seal(bija)`**:
  - Elements, in a 120 viewBox:
    - a disc r54 in cinnabar, opacity 0 that rises to .94 when stamped;
    - a ring r54, stroke 4.5 `#C8372D`;
    - an inner ring r47, width 1, opacity .7;
    - a progress ring r63 drawn with dasharray `2π·63·p`, rotated −90°.
  - The disc and both rings go through a rough-edge filter: `feTurbulence fractalNoise baseFrequency 1.1, numOctaves 2, seed 7` and then `feDisplacementMap scale 2.6`.
  - The bija sits on top in Noto Serif Devanagari, weight 600, 46 px (22 px small). It is cinnabar, and turns paper-coloured when stamped.
  - CSS sizes: seal 134 px, small 64 px, plan row 42 px with a 15 px bija.
  - The rough edge has no SwiftUI equivalent. Pre-render the rings as assets, or use an iOS 17 `distortionEffect` shader. Prove the result with snapshot tests, not fixtures.
  - The conjuncts (ह्रीः, त्राः) need CoreText shaping with the bundled VF font.
- **`hexagram(lot)`**:
  - Six rows, bottom first (CSS `column-reverse`).
  - A whole line is one bar. A broken line is two 41% segments.
  - The moving line (`i + 1 === lot.moving`) is cinnabar.
  - CSS sizes: 86 px wide, 7 px bars, 9 px gaps. Small: 46/4/5. Plan row: 34/3/4.
- **Mark** (`mark.js`, private constants):
  - Card: W 300 × H 470.
  - Spine: x 150 from 26 to 448.
  - Seal: centre (150, 74), r 38, a 3 px ring and a 1 px r32 ring, bija 600 at 30 px.
  - Lot: top 172, gap 24, width 124, bar thickness 7, broken segments 0.41.
  - Star: (150, 382), r 11, 8 points, inner radius 0.28. The name sits 34 below it in uppercase JetBrains Mono 10 px, letter spacing 3 px.
  - Saved image: 1080×1620 at scale 2.7. Stamp 30 px, letter spacing 9, at y 108. "STILLBURN" 22 px at y 1560.
- **Colours** (`app.css`):
  - night `#0B0C0E`, pearl `#EAE6DD` (dim .66, faint .40, hair .16), glow `rgba(242,226,196,.45)`.
  - mint `#C9E7E2`, paper `#F3EFE6`, cinnabar `#C8372D`, cinnabar-deep `#B32821`, ember `#D96B27`.
- **Fonts:** Cormorant Garamond VF and its italic, Inter VF, JetBrains Mono VF, Noto Serif Devanagari VF.

---

## 4. Mansion and guardian reckoning: rules.js against the old Swift Core

### 4.1 Side by side

| Step | rules.js | old Swift (`Sukuyo.mansion`, `Almanac.natalBranch`, `GuardianLibrary`) |
|---|---|---|
| Instant for a civil date | `Date.UTC(y, m−1, d, 4)` = 12:00 Asia/Shanghai | `CivilDate.date(in: Asia/Shanghai)` = 12:00 local |
| Lunar date | `Intl.DateTimeFormat('en-u-ca-chinese', {timeZone: 'Asia/Shanghai'})` | `Calendar(identifier: .chinese)`, timeZone Asia/Shanghai |
| Leap month | `'6bis'` → `parseInt` → 6 | `.month` = 6 (`isLeapMonth` not read) |
| Clamps | month `min(12, max(1, m \|\| 1))`, day `parseInt \|\| 1` | month `min(12, max(1, m ?? 1))`, day `max(1, d ?? 1)` |
| Mansion | `(MONTH_OPENS[m−1] + d − 1) % 27` | `monthOpens[m−1].advanced(by: d−1)` |
| Tables | month openings and mansion order as in 1.2 | identical |
| Year → branch | `(relatedYear − 4) mod 12` | `(cyclicYear − 1) mod 12`: the same branch |
| Branch → guardian | `GUARDIAN_BY_BRANCH` array | `guardians.json` `zodiac_branch_mapping`, keyed by animal name: the same 12 values |
| Steps, kind | `((d − n) % 27 + 27) % 27`; 0/9/18 then by `s % 9` | identical |

`guardians.json` (identical to `data/guardians.json`) names the animals: the mapping keys, plus `zodiac_signs` and `meta_header` in each guardian. None of this reaches the UI. **Recommendation:** in the new app, index guardians by branch number, as `rules.js` does, and do not ship the animal fields at all. The rule "never show the zodiac animal" is then safe by construction.

### 4.2 Dates checked

The first block holds the dates from the old Swift tests and `rules.test.js`. Then come leap months, a spread of ordinary dates, every divergence window, and the two dates where the system gives day 0.

"Node" means `rules.js` under Node 22.23.4. "Swift" means the old Swift algorithm applied to Foundation's answers (NSCalendar queried on this Mac through JXA). It was reasoned through, not built.

| date | Node lunar | Node mansion | Node guardian | Foundation lunar | Swift mansion | Swift guardian | |
|---|---|---|---|---|---|---|---|
| 1998-01-27 | 12/29 1997 | rooftop | akasagarbha | 12/29 | rooftop | akasagarbha | same |
| 1998-01-28 | 1/1 1998 | hall | akasagarbha | 1/1 | hall | akasagarbha | same |
| 2000-02-04 | 12/29 1999 | rooftop | manjushri | 12/29 | rooftop | manjushri | same |
| 2000-02-05 | 1/1 2000 | hall | samantabhadra | 1/1 | hall | samantabhadra | same |
| 1996-06-01 | 4/16 1996 | tail | sahasrabhuja | 4/16 | tail | sahasrabhuja | same |
| 2007-12-31 | 11/22 2007 | neck | amitabha | 11/22 | neck | amitabha | same |
| 2024-02-10 | 1/1 2024 | hall | samantabhadra | 1/1 | hall | samantabhadra | same |
| 2024-02-11 | 1/2 2024 | wall | samantabhadra | 1/2 | wall | samantabhadra | same |
| 2026-02-17 | 1/1 2026 | hall | mahasthamaprapta | 1/1 | hall | mahasthamaprapta | same |
| 2024-09-17 | 8/15 2024 | tether | samantabhadra | 8/15 | tether | samantabhadra | same |
| 2026-09-25 | 8/15 2026 | tether | mahasthamaprapta | 8/15 | tether | mahasthamaprapta | same |
| 2026-12-08 | 10/30 2026 | basket | mahasthamaprapta | 10/30 | basket | mahasthamaprapta | same |
| 2026-12-09 | 11/1 2026 | ladle | mahasthamaprapta | 11/1 | ladle | mahasthamaprapta | same |
| 1984-06-01 | 5/2 1984 | well | sahasrabhuja | 5/2 | well | sahasrabhuja | same |
| 2000-01-15 | 12/9 1999 | net | manjushri | 12/9 | net | manjushri | same |
| 2000-02-10 | 1/6 2000 | cluster | samantabhadra | 1/6 | cluster | samantabhadra | same |
| 2020-05-23 | 4/1 2020 | net | sahasrabhuja | 4/1 | net | sahasrabhuja | same |
| 2023-03-22 | 2/1 2023 | stride | manjushri | 2/1 | stride | manjushri | same |
| 2025-07-25 | 6/1 2025 | ghost | samantabhadra | 6/1 | ghost | samantabhadra | same |
| 2025-08-22 | 6/29 2025 | willow | samantabhadra | 6/29 | willow | samantabhadra | same |
| 2033-12-22 | 11/1 2033 | ladle | akasagarbha | 11/1 | ladle | akasagarbha | same |
| 1930-01-01 | 12/2 1929 | rooftop | samantabhadra | 12/2 | rooftop | samantabhadra | same |
| 1949-10-01 | 8/10 1949 | void | akasagarbha | 8/10 | void | akasagarbha | same |
| 1969-07-20 | 6/7 1969 | horn | acala | 6/7 | horn | acala | same |
| 1979-03-15 | 2/17 1979 | root | vairocana | 2/17 | root | vairocana | same |
| 1991-12-26 | 11/21 1991 | horn | vairocana | 11/21 | horn | vairocana | same |
| 2008-12-10 | 11/13 2008 | three | sahasrabhuja | 11/13 | three | sahasrabhuja | same |
| 2026-12-10 | 11/2 2026 | maiden | mahasthamaprapta | 11/2 | maiden | mahasthamaprapta | same |
| 2026-12-31 | 11/23 2026 | root | mahasthamaprapta | 11/23 | root | mahasthamaprapta | same |
| 2027-01-15 | 12/8 2026 | cluster | mahasthamaprapta | 12/8 | cluster | mahasthamaprapta | same |
| 2028-06-30 | 5/8 2028 | chariot | vairocana | 5/8 | chariot | vairocana | same |
| 2029-11-11 | 10/6 2029 | void | acala | 10/6 | void | acala | same |
| 1954-02-03 | 12/30 1953 | hall | samantabhadra | 1/1 | hall | mahasthamaprapta | DIFFERS |
| 1955-03-01 | 2/7 1955 | three | vairocana | 2/8 | well | vairocana | DIFFERS |
| 1987-07-26 | 7/1 1987 | bow | manjushri | 6 (leap)/1 | ghost | manjushri | DIFFERS |
| 1987-08-15 | 7/21 1987 | net | manjushri | 6 (leap)/21 | tether | manjushri | DIFFERS |
| 1999-02-01 | 12/15 1998 | star | akasagarbha | 12/16 | bow | akasagarbha | DIFFERS |
| 2012-08-17 | 6/30 2012 | star | samantabhadra | 7/1 | bow | samantabhadra | DIFFERS |
| 2018-11-07 | 10/1 2018 | heart | amitabha | 9/30 | heart | amitabha | same (lunar differs, mansion happens to agree) |
| 2027-02-06 | 12/30 2026 | hall | mahasthamaprapta | 1/1 | hall | vairocana | DIFFERS |
| 2027-02-20 | 1/14 2027 | bow | vairocana | 1/15 | wings | vairocana | DIFFERS |
| 2027-03-07 | 1/29 2027 | wall | vairocana | 1/30 | stride | vairocana | DIFFERS |
| 2030-02-02 | 1/1 2030 | hall | amitabha | 12/30 | hall | acala | DIFFERS |
| 2030-02-15 | 1/14 2030 | bow | amitabha | 1/13 | star | amitabha | DIFFERS |
| 2057-09-28 | 8/30 2057 | root | akasagarbha | 9/0 → 9/1 | root | akasagarbha | same (raw day 0) |
| 2097-08-07 | 7/1 2097 | bow | samantabhadra | 7/0 → 7/1 | bow | samantabhadra | same (raw day 0) |

That is 35 of 46 the same. **Every difference comes from the lunar date, never from the algorithm.** Applying `rules.js` to Foundation's lunar dates gives Swift's answer on every row.

Headless Chrome 158 was run on the 14 divergent dates and on 2026-12-10, and gave Node's lunar date on all 15. So the web prototype in Chrome follows Node.

### 4.3 Over the whole range, 1900-01-01 to 2100-12-31 (73,414 days)

- JavaScriptCore (Apple's engine with the system ICU) and Foundation give **the same lunar date on every day**. The JSC-made `calendar.json` matches Foundation plus the Swift algorithm, day 0 clamp included, on 73,414 of 73,414 days.
- Node 22.23.4 (ICU 78.3) and Chrome 158 against Apple: 447 days differ in month or day. 436 of them give a different mansion, and 4 give a different year, which changes the guardian: 1916-02-03, 1954-02-03, 2027-02-06 and 2030-02-02. The differences come in these spans:

| span | days | Node / Chrome | Apple |
|---|---|---|---|
| 1914-11-17..12-16 | 30 | 10/1 | 9/30 |
| 1916-02-03..03-03 | 30 | 1/1 (new year) | 12/30 |
| 1917-03-23..05-20 | 59 | 3/1 | leap 2/1 |
| 1920-11-10..12-09 | 30 | 10/1 | 9/30 |
| 1922-06-25..08-22 | 59 | 6/1 | leap 5/1 |
| **1954-02-03..03-04** | 30 | 12/30 | 1/1 (new year) |
| **1955-02-22..03-23** | 30 | 1/30 | 2/1 |
| **1987-07-26..09-22** | 59 (29 with a different mansion) | 7/1, leap 7 | leap 6/1 |
| **1999-01-17..02-15** | 30 | 11/30 | 12/1 |
| 2012-08-17..09-15 | 30 | 6/30 | 7/1 |
| 2018-11-07..12-06 | 30 | 10/1 | 9/30 |
| **2027-02-06..03-07** | 30 | 12/30 | 1/1 (new year) |
| **2030-02-02..03-03** | 30 | 1/1 (new year) | 12/30 |
| 2057-09-28 | 1 | 8/30 | 9/0 (clamped, same mansion) |
| 2070-03-12..04-10 | 30 | 1/30 | 2/1 |
| 2097-08-07..09-05 | 30 | 7/1 | 7/0..29 |

Where they disagree, Apple matches the Hong Kong Observatory tables that were checked: 1987 has a leap sixth month, Lunar New Year 2027 is 6 February, and Lunar New Year 2030 is 3 February. Apple's day-0 months in 2057 and 2097 look like an ICU quirk, but they fall outside any user's range.

### 4.4 What this means, and the options

- **The iOS app as written today (Foundation)** agrees with Safari, the Hong Kong Observatory and the JSC fixtures. **The web prototype in Chrome does not**, for births and nights in the spans above. That matters now in three ways:
  1. The user is testing the web. If that is in Chrome, nights sealed 2027-02-06..03-07 will show different lots, kinds of nights and specials from the app.
  2. Users born in the windows get a different natal mansion depending on the browser. The server stores whatever mansion the client sends.
  3. A future iOS release with a newer ICU could change the app's own answers for these days.
- **Option A (status quo):** treat Apple's ICU as the truth. Make fixtures with JSC (as the prototype does), and accept that the web differs in Chrome.
- **Option B (recommended; for the lead to decide):**
  - Bundle one table of lunar months for 1900–2100 (2,489 rows of first day, year, month and leap; about 30 KB as JSON, a few KB packed).
  - Have `lunarOf` in `rules.js` and its Swift twin both read it.
  - Check the table against the Hong Kong Observatory tables. Apple's ICU already gives it: `calendar.json`'s `months` array is exactly that table.
  - This removes the dependence on any engine or OS version, and the calendar fixture becomes the table itself.
  - It changes the shared `rules.js`, so it needs a decision, a server test, and a note for the user who is testing the web.

---

## 5. The parity-fixture plan

### 5.1 The generator

- **Where it lives:** `ios/tools/make-fixtures.mjs` (orchestrator, run with Node) and `ios/tools/engine.mjs` (worker), side by side as in the prototypes in `tools-proposal/`. Run it as `node ios/tools/make-fixtures.mjs`, or with `--check`. By default it finds the repo two folders up. Their output goes to `ios/StillburnKit/Tests/StillburnKitTests/Fixtures/` and is committed to the repo.
- **Why two engines:**
  - The worker runs under **JavaScriptCore** (`/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc -m engine.mjs -- <repo> <part> <out> [extra]`). It imports the real web modules, so the lunar calendar, `toLocaleTimeString` and `Intl` are Apple's.
  - Node handles the rest: it starts one jsc process per part and one per time zone (`TZ=<zone>`, which jsc honours), merges the civil rows, and lists Apple's own zone names through JXA (`NSTimeZone.knownTimeZoneNames`, 443 names, 18 of them in neither Intl list).
  - It writes `meta.json`: the engine, the OS version, the sha256 of every source file and every fixture.
- **Determinism:**
  - No clock is read: every date is fixed.
  - Randomness comes from a seeded `mulberry32` (seed 20261210).
  - Rows are in a stable order, one row per line, so a git diff shows which rows changed.
  - Two runs gave identical hashes.
- **`--check`:** regenerates into a temporary folder and fails if any data file differs from the committed one. Run it in the macOS CI job (it needs jsc), and locally after any change to `web/js/*.js` or the corpora.
- **Imports:** the screen modules (`reading.js`, `mark.js`, `asking.js`) touch the DOM when imported, so the worker stubs `window`, `matchMedia`, `location` and `URLSearchParams`. The test corpora are read from `server/test/*.test.js` by extracting the array literals (`CAUGHT`, `EVERYDAY`, `ASKED`, `READ`) and from `server/eval/cases/*.jsonl`.
- **Optional small web changes** that would make this sturdier (none is needed for it to work):
  - Move `compose`, `actNight`, `markFor` and `markOf` into a DOM-free module.
  - Export the mark geometry as one object.
  - Keep the safety and bounds test corpora as JSON next to the tests.

### 5.2 The files (sizes measured from the prototype)

| File | Covers | Rows | Size (gzip) |
|---|---|---|---|
| `calendar.json` | `lunarOf` as the month table, `mansionOf`, `branchOf`/`chartOf` (`guardianByBranch`), `weekdayOf`, `specialNight`, `holidayOf`, for every day 1900–2100. Also cases for `parseDayKey`, `addDays` and `daysBetween`, and the two raw-day-0 dates. Columnar: one letter per day for the mansion and one code per day for special, holiday and weekday | 73,414 days, 2,489 months | 340 KB (19 KB) |
| `kinds.json` | `steps`, `kindOf`, `betweenOf`, `currentOf` for all 27×27 pairs | 729 | 20 KB (1 KB) |
| `lots.json` | `castLot` exhaustive: every reachable sum 4..81 × matter 1..12, which is the function's whole effective domain. The worked example. `matterNumber` on whitespace edge cases and the eval lines. `lotFor` on 2,000 random nights 1930–2100 | 936 + 36 + 2,000 | 109 KB (22 KB) |
| `nights.json` | For each night: the kinds of nights 1..7, the still nights, the specials, `loosenNight` for each class, and `whenToAct` for each act (night, whether it was `best`, keepOff). Every natal × every sealing day 2026-12-01..2027-03-31 (covers the 2027 divergence window), plus 2,000 random 1930–2100 | 5,267 | 579 KB (44 KB) |
| `tonight.json` | `tonightOf` plus `tonightLine` on 60 lamps × nights 1..9 × 3 plans (none, act, occasion). `tonightLine` over its whole flag space, as indexes into a pool of distinct lines | 1,620 + 12,672 → 263 lines | 526 KB (18 KB) |
| `readings.json` | `skeleton`, `compose` (the whole reading page: lot words, block name and focus, verdict, loosen text, `when`, between, foretold, guardian line, byChart), `markOf` and `markFor`, for 240 scenarios over every door/shadow, object, plan route and occasion distance, with model and local `r`. Also `shadowOf`, and `blockFor` and `chooseRemedy` exhaustive | 240 + 65 + 80 + 1,120 | 618 KB (70 KB) |
| `copy.json` | Every static string by key path (`GUARDIANS.acala.stand`, `rules.SHADOWS.work[0].label`, …): 722 copy.js entries (685 strings plus numbers such as `BREATH` limits and eye points) and 285 entries from the word tables in `rules.js`. Every function over its inputs: `arrivalLine` (24 h × 7 days × 4 holidays × 2 moons), `dayLabel` (every day 2026–2027), `ordinal` 0..131, `READING.byChart` 27×27, `NIGHTS.on` (acts × gives × still × kinds), `loosenLine`, `BETWEEN.falls`, `MARK.*`, `PLAN.*`, `TURN.*`, `TONIGHT.*`, `AI_NOTICE.*` with placeholder provider names only, … | 1,007 + 3,817 | 434 KB (39 KB) |
| `civil.json` | Per zone: `civilOf`, local hour/minute/weekday, `guessDoor`, the arrival line as `opening.js` composes it, and `arrivalMeta`. Covers a week hourly, the holidays, and 15-minute steps across both DST changes. Zones: New_York, Los_Angeles, St_Johns, London, Dublin, Sydney, Lord_Howe, Auckland, Chatham, Kolkata, UTC | 5,767 | 543 KB (49 KB) |
| `moon.json` | `moonAge`, `moonPhase`, `isFullMoon` every 12 h, 2026–2028. The closest any row comes to a phase edge is 1.6e-4 eighths, and to the full-moon edge 3.0e-3 days | 2,192 | 150 KB (12 KB) |
| `safety.json` | `flagsCrisis` over the server test lists, all 274 eval texts, and variants built from safety.js's own lists: every phrase in context, upper-cased, inside a longer word; every guarded phrase with each "ordinary next" word, each `before` word and each `need` word; absent and wish cases with every negator; 700 person × blow × tail combinations for DANGER; leet, apostrophe, whitespace, Unicode and "kms" torture cases. Plus `normalised` cases | 2,461 (1,048 flagged) | 102 KB (19 KB) |
| `bounds.json` | `declineOf` over the server test lists, the eval texts, and variants (kin words × outcome questions, `PERSON` × harm/finding, `ASSETS` × bets, the unless/unlessText pairs, sentence-split edge cases) | 1,028 (health 72, legal 17, pregnancy 12, bets 95, finding 142, harm 164, none 526) | 54 KB (12 KB) |
| `where.json` | `countryOf` for every zone that any engine or Apple names, plus aliases (503 in all), under 13 language lists. Compact form: one answer per zone, or a per-language list for the 34 silent zones. Also the help lines and emergency numbers | 503 × 13 | 16 KB (4 KB) |
| `glyphs.json` | `OBJECT_SVG` markup, seed syllables with their scalars, the eyes, the seal geometry | | 2 KB (1 KB) |
| `meta.json` | Engine, OS, and the sha256 of sources and fixtures | | 3 KB |
| **total** | | | **3.6 MB (0.32 MB gzipped)** |

Lunar-dependent rows (`calendar`, `lots.lotFor`, `nights`, `tonight`, `readings`) can only be made with jsc. With a bundled table (option B), any engine would do.

### 5.3 How the Swift tests read them

**Package.swift.** The test target gets the fixtures as a copied folder:

```swift
.testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit"], resources: [.copy("Fixtures")])
```

**Loading.** Each file has rows of mixed types, so one small JSON value type is easier than a Codable struct per file. This sketch has not been compiled:

```swift
import Foundation
import Testing

enum JSON: Decodable, Equatable {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSON].self)) }
    }
    subscript(i: Int) -> JSON { if case .array(let a) = self, a.indices.contains(i) { return a[i] }; return .null }
    subscript(k: String) -> JSON { if case .object(let o) = self { return o[k] ?? .null }; return .null }
    var int: Int? { if case .number(let n) = self { return Int(exactly: n) }; return nil }
    var double: Double? { if case .number(let n) = self { return n }; return nil }
    var string: String? { if case .string(let s) = self { return s }; return nil }
    var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    var array: [JSON] { if case .array(let a) = self { return a }; return [] }
}

func fixture(_ name: String) throws -> JSON {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try JSONDecoder().decode(JSON.self, from: Data(contentsOf: url))
}

/// One test per behaviour: walk every row, collect what differs, report the count and the first few.
func expectRows(_ misses: [String], _ what: String, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(misses.isEmpty, "\(what): \(misses.count) rows differ; first: \(misses.prefix(8).joined(separator: " | "))",
            sourceLocation: sourceLocation)
}
```

**One `@Test` per behaviour.** Each test walks every row and collects the mismatches, so one run shows the whole picture instead of stopping at the first failure:

| Test | Reads | Compares |
|---|---|---|
| `mansionEveryDay`, `lunarMonths`, `specialAndHoliday`, `guardianByYear` | calendar | Walk `from` + i days. Mansion letter `a`..`z` = 0..25, `A` = 26. Month rows `[first, year, month, leap, length]` against `Lunar.of(day)` |
| `kindsAndBetween` | kinds | 27×27 exact |
| `castLotDomain`, `matterNumber`, `lotFor` | lots | exact |
| `lampNights`, `loosen`, `whenToAct` | nights | exact (kind index, still/special codes, keepOff nights) |
| `tonightOf`, `tonightLineFlagSpace` | tonight | The struct as JSON, and the line strings by pool index |
| `composeReading`, `markOf`, `markFor`, `remedyAndBlock` | readings | The Swift result, encoded with the JS key names, compared as a `JSON` value with a path-of-first-difference message |
| `staticWords`, `wordFunctions` | copy | Strings compared as `unicodeScalars` arrays |
| `civilNight(zone:)` | civil | Parameterised over the 11 zones. Calls `civil(of:in:)` and `guessDoor(at:in:)` with the zone passed in, **never by changing the process zone** |
| `moon` | moon | age within 1e-9 days; phase and full moon exact |
| `crisisCheck`, `normalised` | safety | Verdicts exact. `normalised` exact |
| `declines` | bounds | exact |
| `countryOfZone` | where | exact. Skip it if the app uses only the storefront country |

**What the Swift API needs so it can be tested this way:**

- **Explicit inputs.** Every rule function takes its inputs explicitly: a `CivilDate`, an instant, a `TimeZone`. The app layer supplies `.now` and `.current`.
- **One lunar entry point.** All Chinese-calendar access goes through `Lunar.of(_: CivilDate)`, so option B can replace it.
- **JS key names.** Enum raw values and `CodingKeys` use the JS keys (`breaking`, `sweetdew`, `markToday`, …), so a whole result can be compared as JSON.
- **Arrival line by numbers.** `arrivalLine` takes hour and weekday numbers, not a `Date`, which matches the fixture.

**Where to run the tests:**

- **On the macOS host** with `swift test`.
- **On an iOS Simulator destination** with `xcodebuild test`. iOS carries its own ICU, so a calendar test failing there and not on the Mac means the OS's calendar has moved. That is exactly the risk in 4.4.
- **Time:** the 73,414-day walk through Foundation's Chinese calendar should take a second or two. Cache the `Calendar` instance, do not build it per call.

**Parity of the words by construction (suggested).** The 685 static strings could be generated into `Words.generated.swift` by the same tool (`--words`), with `--check` guarding drift. Only the 33 functions would then be written by hand, and `copy.json`'s function rows test exactly those. Hand-copying is also fine, because `staticWords` catches every character that differs.

### 5.4 Coverage, and what the fixtures do not prove

**Covered:** every export of rules.js (49), copy.js (48, with 33 functions), safety.js (2), bounds.js (2), where.js (1) and glyphs.js (`OBJECT_SVG` and the seal/bija data), plus `compose`, `actNight`, `markOf` and `markFor`.

**Not covered here:**

- The look of the seal, the hexagram and the mark. Use snapshot tests against the web drawings.
- Screen flow and inline words beyond the list in 2.3. See `map-flow-front.md` and `map-flow-back.md`.
- `lamp.js`'s opener timing.
- Server-side and model behaviour. See `map-server-contract.md` and its contract fixtures.
- The model's own lines. In `readings.json` they are fixed stand-ins.

**Worth noting for the eval:** `safety.json` and `bounds.json` record what the **local check** does, not what a person would want. A row where the local check misses a crisis that the eval expects the model to catch is still "parity".
