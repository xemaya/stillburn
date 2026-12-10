# Stillburn: port map, from the reading to the lamp closing, plus Privacy & help

Source of truth: the web prototype on branch `move-star`, commit `10ea427` (2026-12-10). Every behaviour, timing
and line of copy below is read from the code; file:line references point at that commit. Where the web does
something a native app may want to do differently, it is listed under 7.5 as a decision to raise, not changed here.

Files covered: `web/js/reading.js`, `clearing.js`, `mark.js`, `lamp.js`, `keeping.js`, `fx.js`, `glyphs.js`, and what
they use from `ui.js`, `api.js`, `rules.js`, `copy.js`, `consent.js`, `help.js`, `where.js`, `safety.js`, `paywall.js`,
`asking.js` (`markFor` only), `main.js` (lines 26-58 and 60-107), `web/css/app.css`, and the server routes they call
(`server/src/app.js`).

Placeholders: `<API_BASE_URL>` for the server, `<PUBLIC_SITE_URL>` for the public pages (privacy, terms, health data,
crisis protocol). Nothing here names a host, key or provider.

---------------------------------------------------------------------------------------------------------------------

## 0. Before porting this part

### 0.1 Where this part sits in the flow (main.js)

```
askAndRead (main.js:26-58)
  ... doors, shadows, consent, tell, confirm, lampFor, planAhead, theirStar  (the asking: another map)
  sealed = civilOf(new Date())                      main.js:41  (fixed before planAhead; the "sealing night")
  reading = turnAndRead({...})                      main.js:47  -> section 1
    reading.crisis  -> return {crisis}  -> boot loop shows crisis() help page, then doors
    reading.decline -> turnAway -> declined screen -> doors
  clearing(reading.remedy, {line, guardian})        main.js:52  -> section 2
  mark = markOf({plan, reading, chart, sealed})     main.js:54  -> section 3
  if (mark) giveMark(mark, {lampLit: remedy=='lamp'})
  firstLamp({reading: {...reading, mark: mark && {label, day}}, warm})   main.js:56 -> section 4 (never resolves)

boot (main.js:60-107)
  saved = local.get()
  if (saved.lamp) await nightly(saved.lamp)         main.js:75  -> section 4; resolves only once the lamp closes
  ... then the asking loop (doors). out.rested -> sanctuary() -> loop.
```

The web re-evaluates the lamp only on page load (`boot`). `resting()` returns a promise that never resolves, so a
burning lamp ends every session on the rest screen.

### 0.2 Timing model (ui.js:5-9)

- `wait(ms)` really waits `ms * SPEED`. `SPEED = 0.12` with `?fast`, `0.5` when the OS asks for reduced motion,
  else `1`. All the waits, staggers, hint delays and `screen()` fades below go through it.
- Not scaled: `hold()` durations (only `?fast` turns a hold into a tap), `ring.spin()` (600 ms under reduced motion,
  else its own length), the fx particle lifetimes, and CSS transitions.
- Reduced motion also: no dust at all, and the CSS animations `orb.idle`, `orb.flicker`, `hint.on` breathe, door
  spill, eye pulse are switched off (app.css:411-413).
- Port: one `Pace` value (1, 0.5, 0.12) read from `accessibilityReduceMotion` and a debug flag; every `wait` and
  stagger multiplies by it; holds and spins do not.

### 0.3 Screen primitives (ui.js) used by every step

Port these first; every sequence below is written in them.

| Primitive | Behaviour (exact) |
| :--- | :--- |
| `screen(...cls)` (ui.js:38-50) | The old screen loses `in` (opacity 0 over .55 s), wait 560, remove it; append the new `section.screen`, add `in` (opacity 1 over .55 s). One screen at a time. Default layout: column, centred both ways, gap 26 px, padding top safe+28, sides 26, bottom safe+64, max width 460, text centred. `top`: content from the top, padding-top safe+9vh. `scroll`: scrolls vertically, from the top, padding-top safe+7vh. `night`: from the top, gap 16, padding-top safe+5vh. |
| `say(parent, text, {cls='voice', stagger=1000, before})` (ui.js:52-70) | Splits text into sentences with `/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g` (trimmed). Each sentence is a span (text + one space) starting at opacity 0 and blur 7 px; it turns on with a 1.2 s opacity and blur transition. Timeline: wait 60, sentence 1 on, then each next sentence after `stagger`, then wait 800. `done` = 60 + (n-1)*stagger + 800 ms. `before` inserts it above an element instead of appending. |
| `vanish(el, ms=600)` | Opacity to 0 over `ms`, then remove. |
| `hint(parent, text, delay=2200)` | A line pinned to the foot of the screen (bottom safe+26, mono 10 px, tracking .24em, uppercase, pearl at .40). It appears after `delay`, then breathes (opacity 1 to .35 and back, 3.4 s). `clear()` cancels and removes it. |
| `holdHint(parent, text, delay)` | A hint for a hold: shown after `delay`; gone on press; if she lets go before the hold is done it comes back after 1400 ms. |
| `tap(parent, {text='Tap to go on', delay=2400})` | Hint after `delay`; resolves on a pointer-up anywhere on the screen that is not a button, link or input; the listener is attached only 350 ms after the call. |
| `choose([[btn, value]...])`, `clicked(btn)` | First button pressed wins. Listeners are attached when called, so a button shown earlier does nothing until then. |
| `hold(el, {ms=800, accumulate=false, onProgress, onDown, onUp})` (ui.js:130-177) | Press and hold. Progress p = held/ms, reported every frame. With `accumulate` letting go keeps the progress; without, letting go resets it to 0 (and reports 0). Resolves once p reaches 1 (reports 1). Pointer capture, no context menu. `?fast`: the first press finishes it. |
| `centreOf(el)` | Centre of the element in screen coordinates (fx effects use screen space). |

Type and colour (app.css:9-25, 62-102) used throughout this part:

| Token | Value |
| :--- | :--- |
| night | `#0B0C0E` (background radial: 130%x90% at 50% 36%, `#17181C` 0%, `#0F1013` 46%, `#08090A` 100%) |
| pearl / dim / faint / hair | `#EAE6DD` / alpha .66 / alpha .40 / alpha .16 |
| glow | `rgba(242,226,196,.45)` |
| paper | `#F3EFE6` |
| cinnabar / deep | `#C8372D` / `#B32821` |
| ember (only where something burns) | `#D96B27` |
| serif | Cormorant Garamond (VF, italic VF) |
| sans | Inter VF |
| mono | JetBrains Mono VF |
| deva (the seed syllable) | Noto Serif Devanagari VF |

The four fonts ship in `ios/StillburnKit/Sources/StillburnKit/Resources/Fonts` (the web serves them from there too).

| Class | Style |
| :--- | :--- |
| `.voice` | serif italic 400, clamp(24px, 6.5vw, 31px), line-height 1.3, max-width 16.5em, balanced. `.voice.small`: clamp(21px, 5.6vw, 26px). In the night room: clamp(20px, 5.3vw, 24px). Under 700 px tall: 23 px. |
| `.meta` | mono 10.5 px, tracking .22em, uppercase, pearl .40, line-height 1.7. `.meta.red`: cinnabar. |
| `.note` | sans 12.5 px, pearl .40, line-height 1.5, max-width 26em. `.note.plain`: pearl .66. |
| `.btn` | pill: 1 px border pearl .32, radius 999, min-height 48, padding 14x26, sans 11.5 px 500, tracking .22em, uppercase. Pressed: scale .97, fill pearl .06. `.quiet`: no border, pearl .66. Disabled: opacity .22, no input. `.row`: buttons side by side, gap 10, wrap. |
| `.fade` | opacity 0, to 1 over 1.1 s when `on`. |

Layers (index.html, app.css:36-48): background gradient (z0), `#dust` canvas (z1), `#stage` screens (z2), `#fx`
particle canvas (z4, pointer-events none), film grain (z5: fractal noise tile 180 px at opacity .06, pointer-events
none), `.sheet` overlays (z8: Privacy & help, the mark again). In SwiftUI: one root ZStack in that order; the fx
layer must take screen-space points, so effects need the global frame of the element they start from.

---------------------------------------------------------------------------------------------------------------------

## 1. The reading (reading.js)

### 1.1 `turnAndRead` (reading.js:19-43)

Inputs: `chart {birth, natal 0..26, guardian}`, `warm {bucket, ms, object, first, switched}`, `door`, `shadow` (key),
`text` (her own words, used only for the server call), `line` (the confirmed matter), `plan {route, act, occasion,
occasionInDays}`, `between {x, y} | null`, `matter` (server matter id or null), `sealed {y,m,d}`, `ai` (bool: she
agreed to the notice and a model is on, decided at `beforeTelling`).

1. `sk = skeleton({door, shadowKey: shadow, line, natal, sealed})` (rules.js:430-446): `{door, shadow, cls, lot
   {number, upper, lower, moving, lines[6], grade}, block, candidates, tonight (mansion of the sealing night), kind
   (that night's kind for her), special ('sweetdew'|'diamond'|'still'|null), still (bool), loosen {night 2..7, kind}}`.
2. Only if `ai`: start `POST /api/reading` now, in parallel with the sky:
   `{door, shadow, grade: sk.lot.grade, line, text, object: warm.object || null, still: sk.still, matter}`.
   Any error (network, 402 `lamp`, 429 `limit`/`busy`, 400) becomes `null`. Without `ai` nothing is sent.
3. `await turnSky(sk, chart)` (1.2). It ends with her tap.
4. Race the request against `wait(16000)`. The 16 s count starts after her tap, not when the request left; no
   waiting state is shown (the ring screen just stays). Late = `null`.
5. `r.crisis` -> return `{crisis: true}`. `r.decline` -> return `{decline: kind}` (main.js turns her away; no phone
   event is sent for either, the server already counted it).
6. No answer: `r = {block: blockFor(shadow, grade), focus: null, line: null, source: ai ? 'offline' : 'local',
   ...chooseRemedy({candidates, object, pick: null, still})}`.
   Server answer: `{block, focus|null, line|null, emotion, crisis:false, source: 'model'|'template', remedy,
   foretold, matter}` (oracle.js:213-249; `focus` and `line` are null when the model was not used or failed checks).
7. Event `reading {source, grade, lot}`.
8. `reading = {...compose(...), plan, matter}`; `await showReading(reading)` (resolves on the remedy button);
   return it.

`chooseRemedy` (rules.js:306-312): still night -> `lamp` (foretold if the warm-up object was the lamp); else the
object's remedy (`lamp->lamp, key->seal, thread->untie, paper->burn`) if it is a candidate (foretold); else the model's
pick if a candidate; else the first candidate.

### 1.2 `turnSky` (reading.js:45-103): the sky turns and the lot is cast

Layout (default screen): `slot` (min-height 7.4em, lines bottom-aligned so the ring never moves), the ring
(min(86vw, 380 px) square), and under it the caption `Your star` (meta) + `MANSION_STARS[natal]` (note, e.g.
"Antares, the red star of Scorpius").

| Step | What happens | Timing |
| :--- | :--- | :--- |
| 1 | Ring built, turned so her natal mansion is at the top (`rotateTo(natal)`), opacity 0. | |
| 2 | `say(slot, TURN.born(natal), small, stagger 1300)`: "The night you were born, the sky stood at The Heart." Ring fades in (1.1 s) from +80 ms. | done 860 ms |
| 3 | Flare at the natal star (r 30). Caption fades in. | |
| 4 | Wait, then the born line vanishes. | 2200, vanish 500 |
| 5 | `say(slot, "Turn the sky.")` (voice, stagger 1000). | done 860 |
| 6 | Hint "Swipe the ring" at the foot. | after 1800 |
| 7 | `drag()`: she turns the ring with a finger; resolves on release with an angular velocity. | hers |
| 8 | Hint cleared, event `turn`, caption fades out. | |
| 9 | `spin(tonight, velocity)`: spins on in the same direction and stops with tonight's mansion at the top. | 3.2 to 5.5 s (formula below) |
| 10 | `light(tonight)`: star r 4.2, fill `#FFF6E4`, drop-shadow 6 px `rgba(255,240,210,.9)`, its name shown. If tonight sits next to her star (`(tonight - natal + 27) % 27` is 1 or 26) her star's name is hidden (`quiet`), the red dot stays. | |
| 11 | Flare at tonight's star (r 30); the prompt vanishes. | vanish 400 |
| 12 | `say(slot, TURN.tonight(m) + ' ' + TURN.forYou(kind), small, stagger 1300)`: "Tonight the sky stands at The Maiden. For you, an Edge night." | done 2160 |
| 13 | The lot forms in the ring's centre: hexagram (86 px wide), bottom line first, one line every 420 ms (each line scales in from the centre over .7 s). | 6 x 420 |
| 14 | Wait 500; the caption is replaced by `Lot 34 · The Ram at the Fence` (meta) and `Cast from the night, your star, and your words` (meta), fading in. | 500 + 60 + 1400 |
| 15 | `tap(el, {delay: 1200})`: "Tap to go on". | hers |

Ring geometry (fx.js:395-527), SVG viewBox 400x400, centre C=200, step = 360/27 deg:
- fixed rims r=186 and r=128; on the turning group a rim r=148 (`stroke rgba(234,230,221,.13)`, width .8);
- per mansion i, rotated i*step: a tick from r128 to r136 (`rgba(234,230,221,.22)`, .8), a star at (200, 52) r 2.1
  (`rgba(234,230,221,.55)`), natal r 3.6 cinnabar; a label at y=38 (mono 9 px, tracking .16em, uppercase,
  `rgba(234,230,221,.8)`, hidden except the natal name in cinnabar .95 and tonight's once lit; fades over 1 s);
- a fixed marker at the top: triangle `M 200 4 l -4.5 -8 h 9 z`, pearl;
- names come from `MANSIONS` (rules.js:10-14), shown as "The Heart" etc. via `mansionName` (uppercased by CSS).
- Index i is at the top when the rotation is `-i*step`. Screen point of mansion i: angle `(i*step + rot - 90)` deg,
  radius 148 * (width/400) from the ring's centre.

`drag()` (fx.js:442-489): angle of the finger from the ring's centre (atan2); each move adds the delta (wrapped to
+-180) to the rotation; keeps the last 8 samples (time, rotation). On release: velocity = (last.r - first.r) /
max(16, last.t - first.t) over the samples of the last 120 ms, in deg/ms; if |v| < 0.05 (a tap or a slow drag) it
becomes 0.6. Only one drag.

`spin(i, v)` (fx.js:492-510): dir = sign(v); turns = 1 + min(3, |v| * 1.2); end = rot + dir*turns*360, then moved on
in the same direction to land exactly on `-i*step` (mod 360); duration = 600 ms under reduced motion, else
min(5600, 2600 + |end - from| * 1.6) ms; easing 1 - (1-k)^4.

### 1.3 `compose` (reading.js:118-149): what the reading holds

| Field | Source | Example (golden vector 8.1) |
| :--- | :--- | :--- |
| `sealedDay` | `dayKey(sealed)` | `2026-12-10` |
| `dateLabel` | `MONTHS[m-1] + ' ' + d` (Jan..Dec) | `Dec 10` |
| `line` | the confirmed matter | her line |
| `lot` | `sk.lot` + `name, poem[2]` from `LOTS[number]` (copy.js:305-370), `gradeName` from `GRADES` (rules.js:187-193), `clause` from `GRADE_CLAUSES` (copy.js:372-378) | `{number 34, moving 5, lines [1,1,1,1,0,0], grade 'hand', name 'The Ram at the Fence', poem ['A ram at the fence.', 'Strength wins best when it waits for the gate.'], gradeName 'Your Hand on It', clause 'Slow, but it is in your hands.'}` |
| `block` | `r.block || sk.block` | `hollow` |
| `blockName` | `BLOCK_NAMES[block]` (rules.js:271-287) + `' ' + r.focus` when the model gave a focus | `the Hollow in the open doorway` |
| `verdict` | `[BLOCK_LINES[block] (copy.js:383-399), WHY_NOW[sk.kind] (copy.js:402-414), r.line]`, empty ones dropped | 2 or 3 sentences |
| `special` | `SPECIAL[sk.special]` only for `diamond`/`sweetdew` (copy.js:416-420); `still` is shown elsewhere | null |
| `still` | `sk.still` | false |
| `loosen` | `sk.loosen {night, kind}` | `{night 5, kind 'kin'}` |
| `loosenText` | `loosenLine(loosen)` (copy.js:429-433) | "It gives on the fifth night, a Kin night. Keep the lamp to the seventh, then return the vow." (night 7: "... Keep the lamp to the end, then return the vow.") |
| `when` | `plan.route == 'when'` ? `actNight(...)` : null (1.4) | `{act, night, day, kind, meta, lines[2]}` |
| `between` | `between` ? `{x, y, meta: 'Between your stars', lines: [BETWEEN.falls, current + ' ' + stand]}` : null (copy.js:488-513) | |
| `remedy` | `r.remedy` | `untie` |
| `foretold` | `r.foretold && warm.object` ? `READING.foretold(object)` : null | "You took the red thread before you knew why." |
| `guardianLine` | `GUARDIANS[guardian].stand` with `{block}` replaced by `BLOCK_NAMES[block]` (copy.js:10-59) | "My light reaches past the Hollow. It has not left you once." |
| `bija` | `GUARDIANS[guardian].bija` (Devanagari) | `ह्रीः` |
| `byChart` | `READING.byChart(natal, sk.tonight, sk.kind)` | "Your star The Heart · Tonight The Maiden · Edge night" |
| `door`, `shadow`, `source` | from `sk` and `r` | `love`, `left`, `model` |

`turnAndRead` adds `plan` and `matter`. main.js adds `mark: {label, day} | null` before the lamp is lit.

### 1.4 The stars' parts: when it gives, when to act, between

- `actNight({natal, sealed, act, loosen})` (reading.js:106-115) uses `whenToAct` (rules.js:363-374): from the lamp's
  nights 2..7 (`sealed + n - 1`), drop still nights and the act's `avoid` kinds; pick the first of its `best` kinds,
  else the first night of each `then` kind in order, else the first open night; `keepOff` = still or avoided nights
  before the pick. No pick: `{act, night: null, meta, lines: [NIGHTS.none]}` ("No night this week is for it. Let the
  lamp burn down first.").
- `meta` = `When to ` + `ACT_VERBS[act]` (`speak: say it, leave: go, mend: reach out, finish: finish it, begin: begin`).
- `lines[0]` = `NIGHTS.on`: "Say it on Saturday the 12th, a Break night." or, when the pick is also the night it
  gives, "Say it on the night it gives: Saturday the 12th." (`dayLabel` = weekday + ordinal day; the pick is never a
  still night, but a still night to keep off reads "a still night").
- `lines[1]` = `NIGHTS.why(pick)` + `NIGHTS.keepOff(keepOff)`: the "kept for" line. When the pick is one of the act's
  `best` kinds: `KEPT_FOR[kind]` ("The old book keeps Break nights for facing down what works against you."); otherwise
  the plain line `PLAIN_WHY[kind]` (echo, bloom, friend, kin, ease). Then at most the last two nights to keep off: "Not
  on Saturday the 12th: a Break night." Empty parts are dropped; if both are empty there is no second line.
- `day` (`YYYY-MM-DD`) is what the later nights compare against (`actDay`).
- Between: `currentOf({x, y})` (rules.js:415-422) -> `both|toHer|fromHer|still|old|forming`; lines from
  `BETWEEN.falls`, `BETWEEN.current[c]`, `BETWEEN.stand[c]`.

### 1.5 `showReading` (reading.js:153-192): the reading screen

Screen classes `scroll reading`: scrolls, content from the top (padding-top safe+7vh), gap 16 px. Every part is
appended at once at opacity 0, translated 6 px down, then revealed in order: wait 250 ms before a `div.meta`, 650 ms
before anything else, then fade in and rise over 1 s.

| # | Section | Element and style | Data | Shown when |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Header | meta | `Your reading · Dec 10` (`READING.meta`, `dateLabel`) | always |
| 2 | The lot | row, gap 18, left-aligned: small hexagram (46 px wide, gap 5, lines 4 px, all shown, moving line cinnabar) + column: meta `Lot 34 · The Ram at the Fence`, meta in cinnabar `Your Hand on It` (grade), note `Slow, but it is in your hands.` (clause) | `lot` | always |
| 3 | The poem | serif italic 19.5 px, line-height 1.35, max 19em; two lines with a break | `lot.poem` | always |
| 4 | Rule | 46 x 1 px, pearl .16 | | always |
| 5 | The block and its focus | h1, serif 500, clamp(29px, 8vw, 36px), line-height 1.08, max 12em, balanced; first letter capitalised | `blockName` ("The Hollow in the open doorway") | always |
| 6 | The verdict | serif 19.5 px, line-height 1.42, max 19em; each sentence its own block, 8 px apart | `verdict`: what it is, why now (the kind of the sealing night), the model's line about her matter | always (2 or 3 lines) |
| 7 | Special night | serif italic 17 px, pearl .66, max 20em | `special` (Diamond-Peak / Sweet-Dew) | if any |
| 8 | When it gives | meta `When it gives` + serif 19 px line-height 1.4 max 19em | `loosenText` | always |
| 9 | When to act | meta (`When to say it`) + `.gives` line + `.special` line | `when.lines` | `plan.route == 'when'` |
| 10 | Between your stars | meta `Between your stars` + `.gives` (falls) + `.special` (current + stand) | `between.lines` | route `between` and she gave their birthday |
| 11 | Rule | | | always |
| 12 | The guardian's syllable | deva 18 px cinnabar | `bija` | always |
| 13 | The guardian's word | serif italic 20 px, line-height 1.38, max 18em | `guardianLine` | always |
| 14 | Still night | `.special` | `SPECIAL.still + ' ' + READING.still`: "A still night. The old book says to start nothing tonight but the lamp. On a still night we don't burn or untie. Tonight we only light the lamp." | `still` |
| 15 | Foretold | serif italic 20 px, paper colour | `foretold` | if any |
| 16 | The remedy | `.btn` | `REMEDIES[remedy].verb` ("Untie it") | always (hidden in the unused `review` mode) |
| 17 | Footer | meta at 9 px, margin-top 6 | `byChart` | always |
| 18 | Spacer | 20 px | | always |

Under 700 px tall, the verdict and gives lines drop to 18 px.

Tap and scroll: nothing on this screen reacts to a tap except the button, and the button's listener is attached only
after the last part (the spacer) has been revealed, so a press before then does nothing. There is no auto-scroll: on
a small phone she scrolls down to the button herself. Reveal time is 7.9 s for the shortest reading (no special,
still, foretold, when or between), plus 650 ms for each of special, still and foretold, and up to 1550 ms for the
when or between block (900 ms when it has no second line). The reading cannot be opened again later (the `review`
flag is never used).

SwiftUI: a `ScrollView` with a `VStack(spacing: 16)`, an index of revealed parts driven by a task that waits
250/650 ms per part, `.opacity` + `.offset(y: 6)` with a 1 s ease, the button `.disabled` (and not hit-testable)
until the index reaches the end.

---------------------------------------------------------------------------------------------------------------------

## 2. The clearing (clearing.js)

### 2.1 `clearing(remedy, {line, guardian})` (clearing.js:10-21)

1. `screen()`; `say(R.say, voice small)` at the top.
2. The act's elements are appended under it at once, but no gesture is accepted until the line has fully arrived
   (`ready = say.done`).
3. The act runs (2.2). Event `clear {remedy}`.
4. The opening line vanishes (500); `say(R.after)` in the larger `voice` size, appended below what the act left.
5. `tap` ("Tap to go on", after 2400).

What stays on screen after the act: burn, untie and send-off remove their object; seal leaves the stamped seal over
the paper (dimmed to .35); lamp leaves the flickering orb; call back leaves the grown core.

### 2.2 The six acts

| Remedy | Shown | Gesture | Length (k=1) | Again (k=.5) | Keeps progress on release | Hint (delay) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| burn | the matter on a paper card | press and hold the card | 2800 ms | 1400 ms | yes | "Press and hold the words" (1400) |
| seal | paper card + the large seal | press and hold the seal | 900 ms | 900 ms (k not used) | no | "Press and hold the seal" (1200) |
| untie | a knot of light (240 px canvas) | press and hold anywhere on it | 2400 ms | 1200 ms | yes | "Press and hold the centre" (1200) |
| lamp | an unlit orb in a 190 px circle | one touch (pointer down) | instant | never used again | n/a | "Touch the wick" (1200, plain hint) |
| sendoff | paper card | drag it up more than 70 px | until 70 px | same | no: snaps back | "Swipe it up and away" (1200) |
| callback | a small core in a 220 px circle + 70 scattered lights | press and hold the circle | 4200 ms or all lights home, whichever first | 2100 ms | yes | "Press and hold the centre" (1200) |

The paper card (`.paperline`): full width up to 330 px, padding 24x22, radius 6, border 1 px `rgba(243,239,230,.3)`,
fill `rgba(243,239,230,.045)`, serif 22 px, line-height 1.35, centred; it shows `line` (the confirmed matter).

**Burn** (clearing.js:39-63). While held, `--burn` = p clips the card from the bottom up (`clip-path: inset(0 0
p*100% 0)`), so the burning edge sits at `bottom - p*height`. At most every 45 ms while 0 < p < 1:
`embers(left+8, right-8, bottom - p*height, 5)`. Done: hint cleared, wait 900, card removed.

**Seal** (clearing.js:65-84). The seal (6.5, 134 px) shows a progress ring that fills clockwise from the top while
held (resets if released). Done: the seal moves onto the centre of the card and shrinks to .8 (transform .5 s,
cubic-bezier(.4,0,.2,1)); wait 480; `stamped` (6.5: fills cinnabar, syllable turns paper colour, bounce .55 s);
flare at the card centre (r 70, `#C8372D`, 900 ms); wait 1200; the card fades to opacity .35 over 1 s.

**Untie** (clearing.js:86-99). wait 30, draw the knot (6.4). While held, `knot.set(p)` morphs the trefoil into a
gently waving horizontal line; the glowing heart fades as it loosens. Done: canvas fades out over 1.2 s, wait 1000,
removed. Copy says "the centre" but the whole canvas takes the hold.

**Lamp** (clearing.js:101-114). Orb `out` at scale 1.4. One touch: orb lit and flickering (6.1), flare at its centre
(r 60), wait 1400.

**Send-off** (clearing.js:116-154). Pointer down records y0 (hint gone). Pointer move: the card follows upward only
(`translateY(min(0, y - y0))`); past -70 px it is done. Released before that: it jumps back at once (the card has
no transform transition until it flies), hint returns. Done: the card
flies off from where it is: `translateY(-60vh) scale(.5) rotate(-4deg)` and opacity 0 over 2.4 s
(cubic-bezier(.4,0,.6,1)); wait 2200; removed.

**Call back** (clearing.js:156-183). A 220 px circle holding a core orb at scale .6. After `ready` + 50 ms,
`scattered(centre, 70)` (6.4) spreads 70 points of light across the screen. Every 120 ms the core's scale =
0.6 + 2.2 * home/70 (transform eases over .3 s). Holding pulls the lights home; letting go stops them where they are.
The act ends when all 70 are home or the hold reaches 4200 ms (simulated at 60 fps on a 390 x 844 screen, the
farthest light is home after about 1.1 s of holding, so in practice the lights decide). Then the pull
stays on, wait for the rest to come home (at most 1500), core to scale 2.8, flare (r 70), wait 1200.

### 2.3 `clearAgain(remedy, {line, guardian, intro})` (clearing.js:27-35)

On a later night (4.6): new screen, `say(intro)` small ("Then we break its hold once more, smaller this time."), the
same act with k = .5, intro vanishes (500), `say(R.after)` small, wait 1200. No tap, no `clear` event (it is counted
in the night's `night {again: true}` event). Never offered for `lamp` (the condition excludes it).

### 2.4 Copy (copy.js:543-562)

| Remedy | Button (`verb`) | Opening line (`say`) | Hint | After |
| :--- | :--- | :--- | :--- | :--- |
| burn | Burn it | Give it to the light. Hold until it's gone. | Press and hold the words | Gone to light. It can't hold you the way it did. |
| seal | Seal it | Close the door on it. Press the seal, and hold. | Press and hold the seal | Sealed. Nothing gets in that you don't let in. |
| untie | Untie it | A knot comes loose at its heart. Hold the heart of it. | Press and hold the centre | Loose at the heart. The rest will slip on its own. |
| lamp | Light the lamp | This one gives to time, not force. Light the lamp. | Touch the wick | Lit. I'll keep it with you. |
| sendoff | Send it off | See it out like an old guest, with courtesy. Send it on its way. | Swipe it up and away | Seen off. The old goes, and the new can come. |
| callback | Call it back | Part of you ran when it happened. Hold still, and call it back. | Press and hold the centre | Back. All of you is here now. |

---------------------------------------------------------------------------------------------------------------------

## 3. The mark (mark.js)

### 3.1 When a mark is given

Right after the clearing, before the first lamp, only if `markOf(...)` is not null (main.js:54-55). It is not null
when `markFor(plan, sealed)` (asking.js:238-248) gives a label:

| Plan | Label |
| :--- | :--- |
| `occasion` and `occasionInDays == 0` | For today |
| `occasion`, 1 | For tomorrow |
| `occasion`, 2..6 | For <weekday of sealed + n> ("For Sunday") |
| `occasion`, null or 7..30 | For the day you walk in |
| no occasion, `route == 'when'` | For the night you <ACT_VERB> ("For the night you say it") |
| otherwise | no mark |

`plan` is the one after the "between" fallback (no birthday given turns `between` into `knot`). Never sold, never
said to ward anything off; it goes when the lamp closes.

### 3.2 `markOf`, `markOfLamp`, the stamp (mark.js:15-53)

`markOf({plan, reading, chart, sealed})` -> `{bija, lot, natal, label, day, stamp}`:
- date = `sealed + occasionInDays` if `occasion` and the number is known; else, if `route == 'when'` and the stars
  chose a night, that night (`reading.when.day`); else null. So an occasion with an unknown day on a `when` plan is
  labelled "For the day you walk in" but dated on the act night.
- `day` = `dayKey(date)` or null; `stamp` = `"<Weekday> · <Mon> <d>"` ("Sunday · Dec 13") or, with no date, the label.

`markOfLamp(lamp, chart)` rebuilds the same object from what the lamp keeps (`reading.mark.label/day`,
`reading.lot`) and the chart. Null if the lamp had no mark, the lot has no `lines`, or the chart or guardian is
missing.

### 3.3 Drawing the mark: `drawMark` (mark.js:55-146)

Everything is drawn in a 300 x 470 box and scaled by `s`, offset by `(ox, oy)`.

```
W = 300, H = 470
SPINE = { x 150, top 26, bottom 448 }
SEAL  = { x 150, y 74, r 38 }
HEX   = { top 172, gap 24, width 124, thick 7 }
STAR  = { x 150, y 382, r 11 }
PEARL #EAE6DD   CINNABAR #C8372D   NIGHT #0B0C0E
```

One pass draws, in order (line cap round):
1. The spine, pearl, width 1.4, broken around the seal and the star: segments y 26-30, 118-158, 313-363, 401-448
   (seal ±(r+6), hexagram from top-14 to top+5*gap+thick+14, star ±(r+8)).
2. The seal, cinnabar: circle r 38 width 3, circle r 32 width 1; the syllable `bija`, font 600 30 px Noto Serif
   Devanagari, centred (align center, baseline middle) at (150, 77).
3. The six lines, bottom first: line i (0 = bottom) at y = 172 + 24*(5-i), x from 88, height 7; whole = one bar 124
   wide; broken = two bars 50.84 wide (0.41 * 124) at each end. The moving line (`i+1 == lot.moving`) cinnabar, the
   rest pearl.
4. Her star: a four-pointed star, 8 vertices from -90 deg in 45 deg steps, radius alternating 11 and 3.08 (0.28 * 11),
   pearl; under it her mansion name uppercased ("THE HEART"), 400 10 px JetBrains Mono, tracking 3 px, centred at
   (151.5, 416), baseline middle.

`drawMark(ctx, mark, {s, lit 0..1, ox, oy})`: first a faint pass (alpha .16, no glow) of everything; then, if
lit > 0, a bright pass (alpha 1, shadow `rgba(242,226,196,.55)` blur 10*s) clipped to the rows above
`oy + litY*s`, where `litY = 26 + 422*lit`.

### 3.4 The picture she keeps: `markImage` (mark.js:149-174)

PNG 1080 x 1620: fill `#0B0C0E`; radial glow centred (540, 760) from r 20 to r 760, `rgba(242,226,196,.10)` to 0;
the mark fully lit at s = 2.7, ox = 135, oy = 150 (so it spans x 135-945, y 150-1419); the stamp uppercased,
`rgba(234,230,221,.55)`, 400 30 px JetBrains Mono, tracking 9 px, centred at x 540, baseline (alphabetic) y 108;
`STILLBURN`, `rgba(234,230,221,.28)`, 400 22 px, tracking 8 px, centred, baseline y 1560. The Devanagari font is
loaded before drawing. File name `stillburn-mark.png`.

SwiftUI: a `Canvas` (or `GraphicsContext` in `ImageRenderer`) port of `drawMark`; letter spacing via
`Text(...).tracking(...)` resolved in the context; glow via `context.addFilter(.shadow(...))`; the lit part via
`context.clip(to:)`. Render the PNG with `ImageRenderer` at 1080 x 1620, scale 1 (testable on macOS).

### 3.5 `giveMark(mark, {lampLit})` (mark.js:201-298)

1. Load the Devanagari font; `screen()`; `say(MARK.give(label), small)`: "For Sunday, a mark to carry in."
2. The canvas: width min(60vw, 250 px), aspect 300:470, pixel ratio min(2, device). Painted faint (lit 0).
3. After the line: hint "Trace the light, top to bottom" (1200).
4. Tracing (mark.js:237-272), in mark units (finger position scaled to 300 x 470):
   - only while the finger is down (pointer capture); touching hides the hint (it is not cleared; if she touches
     before 1200 ms the hint still appears later);
   - a move counts only if |x - 150| <= 46 and y is within 70 of the current lit point (`26 + 422*lit`), so she must
     start near the top (y <= 96, at the seal) and go down without jumping ahead;
   - `lit = max(lit, min(1, (y - 26)/422))`: going up does nothing; lifting the finger keeps the progress;
   - while 0 < lit < 1, a point of light at (150, litY): radial gradient radius 16 (`rgba(255,246,228,.95)` to 0);
   - lit >= 0.97 finishes: lit = 1, listeners removed. `?fast`: the first touch finishes it.
5. Flare at the seal (x centre, y = top + 74/470 of the canvas height; r 46, `#F6C9A8`); the canvas gets a soft glow
   (`drop-shadow 0 0 22px rgba(242,226,196,.16)`); the first line vanishes (400).
6. The PNG starts rendering in the background. `say(MARK.done, small)` above the canvas: "It's yours. Carry it in
   with you, and you won't walk in alone."
7. Buttons: `Keep the mark` (pill) and, quiet, `Light the lamp`, or `Back to the lamp` when `lampLit` (the remedy was
   the lamp, so the lamp is already lit). Loop: Keep -> `keep(png)`; if it returns true the button reads `Kept` and
   is disabled. The other button ends it.
8. Event `mark {saved}`; wait 200.

`keep(blob)` (mark.js:177-194): the share sheet with the file when the browser can share files (cancelled = not
saved, she can try again; another error falls through); otherwise a download (counts as saved).
iOS: `UIActivityViewController` with the PNG (guard `#if os(iOS)`), `saved` = the completion's `completed`; a
`PHPhotoLibrary` add-only save would need a usage string; see 7.5.

### 3.6 `showMark(mark)` from the lamp at rest (mark.js:306-344)

A full-screen sheet (the overlay of 5.1, `role=dialog`), centred: meta stamp ("SUNDAY · DEC 13"), the canvas drawn fully lit,
and a row `Keep the mark` / `Back to the lamp`. Escape = back. Same keep loop. Event `markAgain {saved}`. Fades out
over .4 s; focus returns. Guarded so only one opens. The button that opens it on the rest screen reads
`MARK.again(label)`: "Your mark for Sunday", "Your mark for the night you say it", "Your mark for today".

### 3.7 Copy (copy.js:518-530)

`give(label)` "<label>, a mark to carry in." · `aria` "The mark" · `hint` "Trace the light, top to bottom" · `done`
"It's yours. Carry it in with you, and you won't walk in alone." · `save` "Keep the mark" · `saved` "Kept" · `next`
"Light the lamp" · `file` "stillburn-mark.png" · `again(label)` "Your mark " + label with a leading "For " lowercased ·
`back` "Back to the lamp".

---------------------------------------------------------------------------------------------------------------------

## 4. The lamp (lamp.js)

### 4.1 The night boundary, and two different counts

- `civilOf(date, 4)` (rules.js:41-44): subtract 4 hours of absolute time, then take the local calendar date. The
  night runs until 04:00: 01:10 on Dec 11 is still the night of Dec 10. Port it the same way (subtract 14400 s, then
  local components): on daylight-saving days the effective boundary moves (US spring-forward day: 04:30 still belongs
  to the night before, the boundary is 05:00; fall-back day: it is 03:00). Vectors in 8.4.
- `dayKey` `YYYY-MM-DD`; `parseDayKey` rejects anything else and impossible dates; `addDays` and `daysBetween`
  (rules.js:46-63) work on UTC dates so there is no DST drift; `weekdayOf` 0 = Sunday.
- **Calendar night** = `daysBetween(sealed, today) + 1` (`tonightOf`, rules.js:383-400). It drives what the stars say:
  the kind of night, still, special, the night it gives (`phase` before/gives/after), the night to act and its eve,
  the mark's day and its eve. A missed night still passes.
- **Tend count** = `lamp.night` (1 when lit, +1 per tended civil night, the server's number when it answers). It
  drives "Night N of 7", the seven dots, whether nights 2-6 talk happens (`lamp.night + 1 < 7`), and when "Has it
  given?" is asked (the seventh tend). Missing a night leaves the lamp a night short.

### 4.2 What the phone keeps

One JSON object in `localStorage['stillburn.v1']` (api.js:58-71): `{warm, chart, invited, lamp, past}`.
`chart = {birth: 'YYYY-MM-DD', natal, guardian}` (the birth date stays here). `past = [{day: sealedDay, outcome:
'returned'|'tied'}]`, only to know whether this is her first lamp.

The lamp, exactly as stored (built in `firstLamp`, then updated by `tend`, `seventh`):

```json
{
  "id": "uuid from POST /api/lamp, or null",
  "night": 1,
  "lastDay": "2026-12-10",
  "lastAt": 1765400000000,
  "vow": "yes | no (absent until the seventh question is answered)",
  "reading": {
    "sealedDay": "2026-12-10", "dateLabel": "Dec 10",
    "line": "<the confirmed matter>",
    "lot": { "number": 34, "upper": 4, "lower": 1, "moving": 5, "lines": [1,1,1,1,0,0], "grade": "hand",
             "name": "The Ram at the Fence", "poem": ["...", "..."], "gradeName": "Your Hand on It",
             "clause": "Slow, but it is in your hands." },
    "block": "hollow", "blockName": "the Hollow in the open doorway",
    "verdict": ["<block line>", "<why now>", "<model line>"],
    "special": null, "still": false,
    "loosen": { "night": 5, "kind": "kin" }, "loosenText": "...",
    "when": { "act": "speak", "night": 3, "day": "2026-12-12", "kind": "breaking", "meta": "When to say it",
              "lines": ["...", "..."] },
    "between": null,
    "remedy": "untie", "foretold": "...", "guardianLine": "...", "bija": "ह्रीः", "byChart": "...",
    "door": "love", "shadow": "left", "source": "model",
    "plan": { "route": "when", "act": "speak", "occasion": false, "occasionInDays": null },
    "matter": "<server matter id or null>",
    "mark": { "label": "For the night you say it", "day": "2026-12-12" }
  }
}
```

Her own words (`text`) are not in it. What is read again after the first night: `id`, `night`, `lastDay`, `lastAt`,
`vow`, `reading.sealedDay`, `reading.loosen.night` (default 5), `reading.when.day` and `.act`, `reading.mark.label`
and `.day`, `reading.lot.lines/.moving` (the mark), `reading.block` (the question), `reading.door` + `.shadow` (the
reply's class), `reading.remedy` (once more), `reading.line` (rest screen, once more, the vow). The rest is stored
but never shown again. When the lamp closes, `archive` drops the whole lamp and keeps only `{day, outcome}`.

`lastDay` at lighting is the sealing night (`reading.sealedDay`), not the moment the lamp was lit.

### 4.3 Shared pieces

- `lampView(el, night, {lit=true})` (lamp.js:18-25): a 190 px round touch area (150 px on night screens) holding the
  orb at scale 1.7, lit (`flicker`) or unlit (`out`); meta `Night N of 7`; seven 7 px dots, the first `night` lit.
- `lampRoom(night, {lit=false})` (lamp.js:267-274): a `night` screen: the lamp, then `slot` (min 6.6em, lines
  bottom-aligned, the voice at clamp(20px, 5.3vw, 24px)), then `below` (min 176 px, column, centred) for buttons
  and the input.
- `speak(room, ...lines)` (lamp.js:277-283): vanish everything in `slot` and `below` (400 ms, together), then say each
  line in `slot` (small, stagger 1100), 700 ms between lines.
- `askAbout(room, [question, a1, a2, a3])` (lamp.js:286-294): speak the question; three pill buttons stacked (gap 8,
  width up to 290 px) fade in under it; resolves `worse`, `better` or `same` (the buttons in that order).
- `wrap(text, n)` (lamp.js:339-350): greedy break at spaces into lines of at most n characters; a longer single word
  stays whole on its own line; empty text gives no lines.

### 4.4 `firstLamp({reading, warm})` (lamp.js:28-50)

1. `screen()`, `lampView(el, 1)`: lit, flickering, "Night 1 of 7", one dot lit. No gesture.
2. `POST /api/lamp` with `{sealedDay, door, shadow, block, remedy, lot: lot.number, grade, loosenNight: loosen.night,
   matter}`. 201 `{id, night: 1}`. Any error (400 `input`, 402 `lamp`, 409 `lit`, offline) leaves `id = null`.
3. `first` = no `past` lamps on this phone. Save `lamp = {id, night: 1, lastDay: reading.sealedDay, lastAt: now,
   reading}`. Event `lamp {night: 1}`.
4. Say (small, stagger 1400) `LAMP.first`: "I'll keep it lit while you sleep. Come back tomorrow night, and we'll tend
   it." plus, on her first lamp when she took the lamp in the warm-up but the remedy was not the lamp, "You took the
   lamp before you knew why."
5. `tap` with the text `Rest` (2400) -> `resting(lamp)`.

### 4.5 `resting(lamp)` (lamp.js:53-68)

Default screen: `Privacy & help` in the top corner (section 5); the lamp lit at `lamp.night`; a static small voice
line; the matter as a note (max 18em); and, if the lamp has a mark, a quiet button `Your mark for ...` opening
`showMark` (3.6). It waits forever (until the next launch).

| Lamp state | Line |
| :--- | :--- |
| night < 7, or no vow yet | The lamp is lit. Come back tomorrow night. |
| vow `yes` | Then tomorrow we return the vow. Come back, and bring nothing. |
| vow `no` (tied, still on the phone until the next night) | Then tie it here, and leave it with me. Nothing more is owed. |

A tied lamp is still drawn lit on this screen.

### 4.6 `nightly(lamp)`: coming back (lamp.js:80-139)

`now`, `today = civilOf(now)`, `last = parseDayKey(lamp.lastDay)`.

Entry, in this order:

| Condition | Goes to |
| :--- | :--- |
| `last` invalid, or `daysBetween(last, today) <= 0` (same civil night, or the clock went back) | `resting(lamp)` |
| `night >= 7` and `vow == 'yes'` | `returnVow` (4.9), no opener |
| `night >= 7` and `vow == 'no'` | `letGo` (4.11): no screen at all, straight on to the doors |
| otherwise | the night room below |

The night room:
1. `gap = daysBetween(last, today)`. `evening(d)` = minutes since 18:00, wrapping (`(h*60 + m - 1080 + 1440) % 1440`),
   so 01:00 (420) counts as later than 23:00 (300) and 17:00 (1380) as the latest of all. `diff = evening(now) -
   evening(lastAt or now)`. Opener: `gap > 1` -> missed; else `|diff| <= 30` -> same; `diff < 0` -> earlier; else
   later.
2. `t = tonightOf({natal, sealed: reading.sealedDay, today, loosen: reading.loosen.night || 5, actDay:
   reading.when.day, markDay: reading.mark.day})` if the chart and the sealed day exist, else null.
3. `room = lampRoom(lamp.night, {lit: lamp.night >= 7})`: on nights 2-6 she finds the lamp unlit.
4. `speak(opener)`; wait 900.
5. `night >= 7` (seventh tended, never answered): `seventh(room, {...lamp, lastDay: today, lastAt: now}, today,
   {past: true})` (4.8). Stop.
6. Nights 2-6 talk, only if `lamp.night + 1 < 7` and `t` and the block has a question:
   1. `answer = askAbout(NIGHT_ASK[block])`.
   2. `cls = shadowOf(door, shadow).cls || 'season'`; `speak(NIGHT_REPLY[cls][answer], tonightLine(t, {act:
      when.act}))`; `tap` (1400).
   3. Once more: if `answer == 'worse'` and `!t.still` and the remedy is not `lamp`: `clearAgain(remedy, {line,
      guardian, intro: NIGHTLY.again})` (2.3); then a fresh unlit `lampRoom`. `again = true`.
   4. `gave = giveToLamp(room)` -> `true`, `false` or `'crisis'`.
   5. Event `night {answer, again, gave: gave === true}`.
   6. `'crisis'`: event `crisis {where: 'phone'}` (the server keeps it untied from her account); `crisis()` help page
      until "I'm safe. Take me back."; then a fresh unlit `lampRoom`. The night goes on.
7. `actTonight = lamp.night + 1 >= 7 && t.act && when.act`: the tend about to happen is the seventh and tonight is the
   night to act. Then `speak(tonightLine(t, {act}))` (e.g. "Tonight is the night to say it. Carry the mark with
   you.") and `tap` (1400).
8. `next = tend(room, lamp, today, now)` (below).
9. `next.night >= 7` and not `actTonight` -> `seventh(room, next, today)`. Stop.
10. `phase = t ? t.phase : (next.night < loosen ? 'before' : next.night == loosen ? 'gives' : 'after')`;
    `speak(actTonight ? NIGHTLY.tellMe : NIGHTLY[phase])`; `tap` text `Rest`; `resting(next)`.

`tend(room, lamp, today, now)` (lamp.js:353-374): `speak(LAMP.tend)` "Hold the lamp until it's bright again."; hold
hint "Press and hold the lamp" (1000); `hold(lamp, 1400 ms, no accumulate)`, the orb's scale = 1.7 + p (back to 1.7
if released early); done: the orb lit and flickering (it keeps scale 2.7), flare (r 60). `night = lamp.night + 1`;
if `id`: `POST /api/lamp/tend {id, day: dayKey(today)}` and use the server's `night` (errors: keep the local count).
Save `{...lamp, night, lastDay: today, lastAt: now}`; event `tend {night}`; meta and dots updated.

`giveToLamp(room)` (lamp.js:300-336): `speak(GIFT.ask)`. Under it: a one-line input (max 90 characters, placeholder
"One thing from today", sentence capitals, no autocomplete, return key "done"; serif 21 px, centred, bottom hairline,
cinnabar caret), the note "It burns here. It never leaves this phone.", and `Give it` (disabled until there is
non-blank text) / `Not tonight` (quiet). Return gives when there is text. It is not focused automatically.
- Not tonight -> `false` (the box stays until the next `speak` clears it).
- Given: the text is taken, the input emptied and blurred. `flagsCrisis(words)` (safety.js, the same list the server
  uses, run on the phone only) -> `'crisis'`; the words are dropped unseen.
- Otherwise: `wrap(words, 24)` into lines (serif 21 px, no wrap) that replace the box; the question vanishes (400);
  wait 400; each line turns into light rising into the lamp: `dissolveToPoint(line, lampCentre, {ms: 1900})`, lines
  220 ms apart (6.4); flare at the lamp (r 44, `#F6C9A8`); `speak(GIFT.given)` "It's in the lamp now."; wait 1000;
  `true`. The words are never sent, logged or saved.

### 4.7 What tonight is: `tonightOf` and `tonightLine`

`tonightOf` returns `{night (calendar), kind, still, special (diamond|sweetdew|null), gives (night == loosen), phase,
act (actDay == today), actEve (actDay == tomorrow), markToday, markEve}`.

`tonightLine(t, {act})` (copy.js:676-687), parts joined by spaces:
1. the night to act (`t.act` and an act): `TONIGHT.act` "Tonight is the night to say it." or, if it is also the night
   it gives, `actGives` "Tonight is the night to say it, and the night it gives.";
   else the night it gives: "Tonight it gives. You'll feel it before you see it.";
   else a still night (or a kind with no tail: origin, seed): "Tonight is a still night for you. Start nothing.
   Keeping the lamp is enough.";
   else `TONIGHT.kind(kind)` "Tonight is a Ripen night for you. What is ripe comes loose." + the special night's line
   if any.
2. "Carry the mark with you." only on the night to act when the mark is for that same day.
3. "Tomorrow is the night to say it." on the act's eve; otherwise "Tomorrow you walk in. Carry the mark with you." on
   the mark's eve. On the mark's own day (when it is not the act night) nothing is said about it.

It is said on nights 2-6 (inside the reply) and on the seventh tend only when that night is the night to act. So on a
seventh tend that is not the act night, a "gives" night 7 or an eve falling on night 7 is not mentioned.

### 4.8 `seventh(room, lamp, today, {past})` and the act on night 7 (lamp.js:146-159)

1. `speak(past ? NIGHTLY.seventhPast : NIGHTLY.seventh)`: "Seventh night. Has it given?" / "The seventh night is
   behind us. Has it given?"
2. Row in `below`: `It has` (pill) / `Not yet` (quiet).
3. Event `vow {answer: yes|no}`; save `{...lamp, vow}`.
4. Not yet: `closeLamp(lamp, 'tied', today)` now (event `close {outcome: 'tied'}`, `POST /api/lamp/close`). Free; no
   shop, no next lamp. The lamp stays on the phone until the next night.
5. `speak(saidYes | saidNo)`; `tap` text `Rest`; `resting(kept)`.

`past` happens when she tended the seventh time but never answered (left before answering), or when the seventh
night was the night to act.

The act-on-night-7 path (only possible with no missed night and the stars' act night = night 7): night 7 room ->
opener -> no question, no gift -> "Tonight is the night to <act>." (+ "Carry the mark with you.") -> tap -> tend
(Night 7 of 7) -> "Come back tomorrow night, and tell me if it has given." -> Rest -> rest screen ("The lamp is lit.
Come back tomorrow night."). Next night: lit lamp room -> opener -> `seventh(past)`. The night after "It has": the vow.

### 4.9 `returnVow(lamp, today)`: the night after "It has" (lamp.js:165-209)

1. `lampRoom(7, {lit: true})`. `speak(VOW.open)` "You came back with nothing in your hands. That is how a vow is
   returned."; wait 900; `speak(VOW.hold)` "Hold the lamp one last time."
2. Hold hint "Press and hold the lamp" (1000); `hold(lamp, 2400 ms, no accumulate)`, scale 1.7 + 0.8p.
3. The orb turns gold, the seven dots turn gold, flare (r 70, `#F4CF7E`); the slot lines vanish (400).
4. Her matter goes in: `wrap(reading.line, 26)` lines shown dim (pearl .66), fading in; wait 2200; each line
   dissolves into the lamp (`#F6D79A`, 2000 ms, 200 ms apart). Skipped if there is no line.
5. The guardian's small seal (64 px, decorative) is placed over the lamp, invisible; the orb rises and fades
   (`translateY(-46px) scale(s*.6)`, opacity 0, 1.6 s); wait 1100; the seal is stamped (fades in .4 s, bounce); flare
   (r 60, cinnabar, 900 ms); the meta reads `Returned`.
6. `closeLamp(lamp, 'returned', today)` (event `close {outcome: 'returned'}`, `POST /api/lamp/close`) and
   `archive(lamp, 'returned')`: the lamp, her words and the reading leave the phone.
7. `speak(VOW.taken)` "It's returned. I'll keep it from here."; `tap`; `shop()`.

No opener line on this night, and no gap check: coming back days later after "It has" goes straight to the vow.

### 4.10 `shop()` and `sanctuary()` (lamp.js:215-247)

Shop (only here, never at a tie): meta `The next lamp`; `say(VOW.shop)` "One vow returned. When something else weighs
on you, light another."; two pack cards side by side (each up to 150 px, hairline border, radius 10, padding 16x12):
`One lamp` / "One matter, seven nights" and `Three lamps` / "The next three matters" (not tappable on the web); a note
(web preview only: "Purchases come with the app. In this preview, the next lamp is on the house." or "Purchases come
with the app."); `Bring something` (pill) / `Not now` (quiet). Event `shop {choice: bring|later}`. Bring -> the doors.
Not now -> `sanctuary()` -> the doors when she taps.

In the app the packs are bought here (paywall.js:5-6, doc 11 §6 item 6): products `stillburn.lamp.one` (1 lamp) and
`stillburn.lamp.three` (3), prices from the App Store, purchase with the `appAccountToken` from `GET /api/me`, then
`POST /api/iap/verify {signedTransaction}` and finish the transaction after a 200. The two preview notes must not
ship in the app.

Sanctuary (no lamp burning): `Privacy & help` corner; the guardian's small seal, stamped; `say(VOW.rest)` "Nothing is
burning now. When something weighs on you, bring it to me."; a quiet `Bring something`; resolves on tap. Also shown
when she sets a new matter down at the paywall (main.js:98-101).

### 4.11 Closing: `closeLamp`, `letGo`, `archive` (lamp.js:250-264)

- `closeLamp(lamp, outcome, today)`: event `close {outcome}`; if `id`, `POST /api/lamp/close {id, outcome, day:
  dayKey(today)}`, errors ignored.
- `letGo(lamp)` (tied, a night later): if `id`, the same call again with `day: lamp.lastDay` (a retry; the server
  answers `already` if the first one got through); `archive(lamp, 'tied')`. No screen, no event.
- `archive(lamp, outcome)`: `lamp = null`, `past += {day: reading.sealedDay || lastDay, outcome}`. The mark goes with
  it (it was only ever rebuilt from the lamp).

### 4.12 Every API call and event in this part

All calls are JSON POSTs except `/api/me`; the server takes `Authorization: Bearer <token>` as well as its cookie.
Any failure is swallowed by the caller unless noted.

| Call | When | Body | Answers |
| :--- | :--- | :--- | :--- |
| `POST /api/reading` | `turnAndRead`, only with AI consent | `{door, shadow, grade, line, text, object, still, matter}` | 200 reading `{block, focus, line, emotion, crisis:false, source, remedy, foretold, matter}`, or `{crisis:true}`, or `{decline, matter}`; 402 `lamp` (no lamp left; crisis and decline are checked before it); 429 `limit`/`busy`; 400 `input` |
| `POST /api/lamp` | `firstLamp` | `{sealedDay, door, shadow, block, remedy, lot, grade, loosenNight, matter}` | 201 `{id, night:1}`; 400 (fields, or `sealedDay` more than 2 days from the server's date); 409 `lit` (another lamp lit and tended within 14 days); 402 `lamp` |
| `POST /api/lamp/tend` | `tend`, only with an id | `{id, day}` | `{night, missed}`; `{night, already:true}` (that day already tended); `{night:7, done:true}`; 404; 400 (day before the sealing, more than 14 days after it, or before the last tend) |
| `POST /api/lamp/close` | `closeLamp`, `letGo`, only with an id | `{id, outcome: returned|tied, day}` | `{status}`; `{status, already:true}`; 404; 409 `not yet` (the server's count is under 7); 400 (returned needs a day at least 1 after the server's last tend, tied at least 0, both at most 30) |
| `GET /api/me` | not called here; the shop reads the copy cached by the last call (`wallet.gift`); Privacy & help refreshes it before Erase | | `{user, lamps, model, ai {on, provider, version}, consent, wallet, appAccountToken}` |
| `POST /api/consent` | Privacy & help (5) | `{version, ai, health}` | `{consent}`; 409 `version` |
| `POST /api/account/delete` | Erase everything | `{confirm: 'delete'}` | `{ok:true}`; 401 counts as done; 429 `busy` |
| `POST /api/event` | below | `{name, props}` | `{ok:true}`; only whitelisted names and props are kept (app.js:41-54) |

| Event | Props | Fired |
| :--- | :--- | :--- |
| `turn` | | she lets go of the ring |
| `reading` | `source` (model, template, offline, local), `grade`, `lot` | the reading is ready |
| `clear` | `remedy` | the first clearing is done |
| `mark` | `saved` | she leaves the mark |
| `lamp` | `night: 1` | the first lamp is kept |
| `night` | `answer` (worse, better, same), `again`, `gave` | after the gift step, nights 2-6 |
| `crisis` | `where: 'phone'` | crisis words given to the lamp (kept untied from her account) |
| `tend` | `night` | after each tend |
| `vow` | `answer: yes|no` | the seventh question |
| `close` | `outcome: tied|returned` | `closeLamp` |
| `shop` | `choice: bring|later` | the shop |
| `markAgain` | `saved` | she leaves the mark opened from the rest screen |

### 4.13 Copy for the nights (copy.js:566-728)

LAMP: `meta(n)` "Night n of 7" · `first` "I'll keep it lit while you sleep. Come back tomorrow night, and we'll tend
it." · `resting` "The lamp is lit. Come back tomorrow night." · `tend` "Hold the lamp until it's bright again." ·
`tendHint` "Press and hold the lamp".

NIGHTLY: `earlier` "Earlier than last night. It's lighter, isn't it?" · `later` "Later tonight. It held on to you
longer today." · `same` "Same hour as last night. You're keeping time with me." · `missed` "You missed a night. I kept
the lamp anyway." · `before` "It's still holding. So am I." · `gives` "Let it go when it goes. I have the lamp." ·
`after` "Looser now. Keep the light steady." · `again` "Then we break its hold once more, smaller this time." ·
`seventh` "Seventh night. Has it given?" · `seventhPast` "The seventh night is behind us. Has it given?" · `tellMe`
"Come back tomorrow night, and tell me if it has given." · `yes` "It has" · `notYet` "Not yet" · `saidYes` "Then
tomorrow we return the vow. Come back, and bring nothing." · `saidNo` "Then tie it here, and leave it with me. Nothing
more is owed."

NIGHT_ASK (question; worse / better / same):

| Block | Question | Worse | Better | Same |
| :--- | :--- | :--- | :--- | :--- |
| hiddenHand | Did the hand press today? | It pressed | It eased | Nothing yet |
| drinker | Did it drink from your light today? | It drank | It let me be | Nothing yet |
| twoTigers | Did the other tiger come to the bowl today? | It came | It kept off | Nothing yet |
| knotWithin | Did the knot pull today? | It pulled | It slackened | Nothing yet |
| crossedYear | Did the year run against your grain today? | Hard against | Smoother | The same |
| lingering | Did the doorway hold you today? | It held me | It let go a little | Nothing yet |
| hollow | Did the hollow ache today? | It ached | It was quieter | Nothing yet |
| redMouth | Did the third voice come between you today? | It did | It stayed out | Hard to say |
| loneStar | Did you keep watch at the door today? | All day | I rested a little | Hard to say |
| heavyHope | Did their hope weigh on you today? | It weighed | It was lighter | Nothing yet |
| oldKnot | Did the old knot pull today? | It pulled | It gave a little | Nothing yet |
| overstayed | Did the old guest come to your table today? | It came | It stayed away | Nothing yet |
| startled | Did the fear find you today? | It found me | It kept away | Nothing yet |
| lowOil | Did the day burn through your oil? | Down to the wick | Some was left | About the same |
| lowTide | Did the tide feel far out today? | Far out | Coming in | About the same |

NIGHT_REPLY (by the shadow's class):

| Class | worse | better | same |
| :--- | :--- | :--- | :--- |
| hand | Then I stand nearer. What it pressed on is still yours. | What it gives back is yours again. I'll keep it with you. | Quiet ground is still ground. I keep watch on it with you. |
| self | It came for you today, and you're still here. I'll keep the watch while you sleep. | That's it loosening. You don't have to help it along. | Some days nothing moves. That isn't losing ground. I'm still beside you. |
| season | Then rest under it. A season leans on everything, not only on you. | It's turning. Let it carry you a little. You've carried enough. | Seasons turn slower than days. I'm counting them with you. |
| tie | Then I'll hold the thread while you sleep, so your hands can rest. | A little slack is room to breathe. It is yours. | A tie can stay still for days. I'm on your side of it. |

TONIGHT tails by kind (copy.js:644-654): bloom "Your light is up." · ebb "What presses on you weighs the most tonight.
Keep close to home." · ease "The ground settles under you." · edge "Everything feels one step from falling. It is
not." · ripen "What is ripe comes loose." · breaking "What holds you is at its tightest, and that's where it cracks." ·
friend "Help is nearer than it looks." · kin "You are less alone than you feel." · echo "The old book says whatever you
do goes well." Special: diamond "It is a Diamond-Peak night too, which the old book keeps for subduing what works
against you." · sweetdew "It is a Sweet-Dew night too, which the old book keeps for vows."

VOW: `open`, `hold`, `hint` "Press and hold the lamp", `taken`, `meta` "Returned", `shopMeta` "The next lamp", `shop`,
`packs`, `preview`, `bring` "Bring something", `later` "Not now", `rest` (all quoted above).
GIFT: `ask` "If there is one thing from today you want to set down, give it to the lamp." · `placeholder` "One thing
from today" · `note` "It burns here. It never leaves this phone." · `give` "Give it" · `skip` "Not tonight" · `given`
"It's in the lamp now."

---------------------------------------------------------------------------------------------------------------------

## 5. Privacy & help (keeping.js, consent.js, help.js, where.js)

### 5.1 The way in

`keepingEntry(el)` puts a quiet `Privacy & help` button in the top-right corner (top safe+6, right 8, min-height 44,
padding 12x14, mono 9.5 px, tracking .2em, uppercase, pearl .66) of three resting screens only: the doors, the lamp
at rest, the sanctuary. Not on the reading, the clearing, the mark, the night rooms or the shop.

`openKeeping()` opens a full-screen sheet over the current screen (opaque `#090a0c`, fades in .4 s, scrolls; content
max 460 px, padding top safe+7vh, sides 26, bottom safe+48, left-aligned column, gap 14; paragraphs sans 14.5 px
weight 300, line-height 1.55; `h1` serif 500 31 px; `h2` mono 10.5 px, tracking .22em, uppercase, pearl .66, 18 px
above). One at a time. Escape closes it. Closing (fade .4 s) leaves the screen under it exactly as it was. Each view
replaces the sheet's content and scrolls to the top.

### 5.2 Main view (keeping.js:58-85), in order

1. meta `Privacy & help`; h1 `What is kept`.
2. "Your birth date, your words and your readings are kept on this phone."
3. "Our server keeps an anonymous account: your star, your guardian, your answer to the notice about the AI, your
   lamps, with the nights you kept them and how each one ended, and the lamps you bought. Never your words."
4. Quiet button `Erase everything` -> 5.4.
5. h2 `The AI`, then one of (from the cached `/api/me`):
   - no model on (or no account loaded): "No AI model is in use. Nothing you write leaves this phone."
   - model on and she agreed to the current notice for the current provider: "What you write about a matter goes to
     a model from <provider>, to write the lines that speak of it. Stillburn keeps none of it." + "Stillburn is for
     adults. Companion chatbots may not be suitable for some minors." + quiet button `Keep my words here from now on`
     -> 5.3;
   - model on, not agreed: "Nothing you write leaves this phone. The lines you see are written ones." + the minors line
     + quiet button `Read the notice again` -> the notice (5.3).
   With no provider name set the text shows `[LLM_PROVIDER_NAME]` (must never ship).
6. Links: `Privacy notice` (`/privacy.html`), `Health data` (`/health-data.html`), `Terms` (`/terms.html`), each
   opening outside the app; mono 10.5 px, uppercase, underlined, 12 px vertical padding. App: `<PUBLIC_SITE_URL>/...`.
7. h2 `Someone to talk to`; pill button `Talk to someone tonight` -> 5.5.
8. Quiet button `Close`.

### 5.3 Changing her answer about the AI

- `Keep my words here from now on`: disables itself, `POST /api/consent {version: me.ai.version, ai: false, health:
  false}`, then redraws the main view (now "not agreed"). A failed call is ignored and the view redraws unchanged.
  The lamp is not affected (no model at night).
- `Read the notice again` -> `notice(el, {quick: true})` (consent.js:52-82) inside the sheet, left-aligned: meta
  `Before you tell me`; the title (no sentence animation) "What you write next is read by an AI."; three paragraphs:
  "A model from <p> reads it. It writes the line that says your matter back to you, and the words in your reading
  that speak of it directly. It also helps choose which old tools to bring. Everything else here was written
  beforehand.", "It is a model, not a person. Stillburn is for adults. Companion chatbots may not be suitable for some
  minors.", "Stillburn passes your words on and keeps none of them. What <p> may keep, and for how long, is in the
  privacy notice."; two separate tick boxes (rounded 12 px bordered rows, a ring that fills cinnabar with a paper dot):
  "I agree to my words being sent to <p> to write those lines." and "I understand that what I write may say something
  about my health or how I feel, and I agree to it being used for this alone."; the three links; `Agree` (disabled
  until both are ticked) and `Keep my words here` stacked left; the foot "If you keep them here, nothing you write
  leaves this phone, and the lines you see are written ones. You can change this at any time under Privacy & help."
  Either answer -> `POST /api/consent {version, ai: yes, health: yes}` -> back to the main view.

### 5.4 Erase everything (keeping.js:97-128)

1. Refresh `GET /api/me` (cached copy if it fails). View: meta `Privacy & help`; h1 `Erase everything?`; "Your account
   is erased from our server, with all it keeps: your star, your guardian, your answer about the AI, and your lamps,
   lit and bought."; "What this phone keeps is cleared too: your birth date, your words and your readings."; if a
   lamp is burning on the phone "The lamp you are keeping goes out."; if she bought lamps (bought - refunded > 0) and
   has some left "Lamps you bought and have not lit are lost with it."; "It cannot be undone."
2. `Keep it` (the prominent pill) -> main view. `Yes, erase it all` (quiet, pearl text with a cinnabar underline).
3. Yes: both buttons disabled; `POST /api/account/delete {confirm: 'delete'}` (401 counts as done).
   Failure: "It could not be erased just now. Try again in a moment." in a status line; buttons back on.
   Success: the phone's store is cleared; the sheet shows h1 "It is all erased."; after 1800 ms (400 in fast mode) the
   page reloads at its bare address, so she starts again at the invitation door as someone who has not been here.
   App: also delete the session token from the Keychain, then route to the first-run start.

### 5.5 Someone to talk to (help.js, where.js)

`helpLines(el, {body})`: h1 "You don't have to carry this alone tonight."; the body (here "If tonight is heavier than a
lamp can hold, reach someone now. They are there all night."; on the crisis page "What you wrote sounds heavier than a
lamp can hold. Please reach someone now. They are there all night."); the lines for her country as bordered rows
(label left, service name right in mono 11 px faint); then "If you are in danger right now:" and `Call 911`
(`Emergency`) -> `tel:<first number>`, or, with no known number, "If you are in danger right now, call your local
emergency number."; then an underlined link "Lines in other countries" -> `/crisis.html` (app:
`<PUBLIC_SITE_URL>/crisis.html`). The sheet view adds a quiet `Back`.

| Country | Lines (label, service, link) | Emergency |
| :--- | :--- | :--- |
| US | Call or text 988, 988 Lifeline, `tel:988`; Text HOME to 741741, Crisis Text Line, `sms:741741?&body=HOME` | 911 |
| GB | Call 116 123, Samaritans, `tel:116123`; Text SHOUT to 85258, Shout, `sms:85258?&body=SHOUT` | 999 |
| CA | Call or text 988, 9-8-8, `tel:988` | 911 |
| AU | Call 13 11 14, Lifeline, `tel:131114`; Text 0477 13 11 14, Lifeline, `sms:0477131114` | 000 |
| IE | Call 116 123, Samaritans, `tel:116123`; Text TALK to 50808, Text About It, `sms:50808?&body=TALK` | 112 or 999 (`tel:112`) |
| NZ | Call or text 1737, 1737, `tel:1737` | 111 |
| other | Find a line where you are, Find A Helpline, `https://findahelpline.com/` | (the local-number sentence) |

`countryOf(zone, languages)` (where.js): the time zone first (London, Belfast, GB, GB-Eire -> GB; Dublin, Eire -> IE;
Auckland, Chatham, NZ, NZ-CHAT -> NZ; Honolulu and the listed US zones -> US; the listed Canadian zones -> CA;
`Australia/*` -> AU); any other named zone -> other; only a silent zone (empty, UTC, GMT, UCT, Universal, Zulu,
`Etc/*`) falls back to the region of her preferred languages; else other. The comment says the app will use the App
Store country instead (see 7.5). Tests: `server/test/where.test.js`.

`crisis()` page (help.js:26-32), used when crisis words are given to the lamp: a `top` screen with `helpLines` and a
quiet "I'm safe. Take me back.".

---------------------------------------------------------------------------------------------------------------------

## 6. Effects and glyphs (fx.js, glyphs.js)

### 6.1 The lamp orb (CSS, app.css:114-126, 337-342)

Base 22 px circle scaled by `--s`; lit fill radial `#FFFBF2` 0%, `#F5E9D2` 38%, transparent at 72%; glow shadows
`0 0 26px 7px rgba(242,226,196,.34)` and `0 0 90px 24px rgba(201,231,226,.08)` (scale with it). `out`: radial
`rgba(234,230,221,.35)` to 0 at 65%, no glow. `flicker` (2.6 s loop): scale x1.07 at 30%, x.96 at 55%, x1.04 at 75%.
`idle` (3.2 s): x1.18 and opacity .82 at 50%. `gold`: radial `#FFF6DC` 0%, `#F4CF7E` 40%, transparent 72%, shadows
`0 0 30px 9px rgba(244,207,126,.45)`, `0 0 100px 30px rgba(244,207,126,.12)`; gold lit dots `#F4CF7E` with
`0 0 10px rgba(244,207,126,.8)`. `away`: translateY(-46px) scale(s*.6), opacity 0, 1.6 s. Dots: 7 px, gap 13, unlit =
1 px ring pearl .40, lit = `#FFF6E4` with `0 0 10px rgba(255,240,210,.7)`, .8 s transitions.

### 6.2 Dust in the dark (`startDust`, fx.js:20-52)

46 motes over the whole screen: x, y random; radius 0.4-1.6; vx in +-0.03, vy in -0.03..-0.11 (moved by v * dt * 0.96
px per frame, dt clamped to 50 ms: they rise about 29-106 px/s and drift sideways up to 29 px/s); base alpha
0.05-0.27 times (0.6 + 0.4 sin(phase)), phase += dt * 0.0012; colour `#EAE6DD`. Leaving the top re-enters at the
bottom at a random x; sides wrap. Skips drawing while the page is hidden. Off entirely under reduced motion.

### 6.3 The particle layer (fx.js:56-93)

One full-screen canvas over the screens; every particle draws additively (`lighter`; SwiftUI `.plusLighter`); dt
clamped to 48 ms; the loop stops and clears when no particle is left. Helpers: `dot(x, y, r, colour, alpha)`,
`ease = 1-(1-t)^3`, `easeInOut` = cubic in-out.

### 6.4 Effects

| Effect | Parameters |
| :--- | :--- |
| `embers(x0, x1, y, n=6)` | n particles at x in [x0, x1], y +-2; vx +-0.015, vy -0.03..-0.10 px/ms, plus a sway of sin(life*0.004 + s)*0.012; radius 0.8-2.6 shrinking to 40%; life 900-2200 ms; colour `#D96B27` until 55% of life, then ash `#6E5A4E`; alpha (1-t)*0.9; a halo of radius 3r in `#D96B27` at alpha (0.35-t)*0.35 for the first 35%. |
| `dissolveToPoint(el, target, {colour '#F6ECD8', ms 2200})` | Draws the element's text (its own font, centred) into an offscreen bitmap, samples every 3 px where alpha > 120, hides the element. Each sample waits a random delay up to 0.35*ms (drawn as a still dot r .9, alpha .8), then travels for ms*(0.55..0.80) along a quadratic curve through a control point at the midpoint x +-60 and min(y, target.y) - 40..160 (above), eased in-out; radius 1.1 to 0.6, alpha .9 to .5. Resolves when every sample has arrived (at most about 1.15*ms). Port: render the line with `ImageRenderer` and sample its alpha. |
| `flare(x, y, {colour '#FFF4DE', r 30, ms 1100})` | A radial glow from `colour` to `rgba(255,244,222,0)` with radius r*(0.6+t), alpha (1-t)*0.9, t = life/ms. |
| `scattered(centre, n=70)` | Points at a random angle, 90 to 90 + 0.45*max(screen w, h) from the centre; drift +-0.015 px/ms; radius 0.7-2.0; alpha 0.25-0.75 twinkling *(0.7 + 0.3 sin(ph)), ph += dt*0.003; colour `#F6ECD8`. Pulling: each moves toward the centre by min(dist, 0.05*dt + 0.0028*dist*dt) px per frame; within 6 px it is home and disappears. Returns `pull(on)`, `done` (all home), `homeCount()`, `total`. |
| `knot(canvas)` | 260 segments; R = 0.13*min(w, h); trefoil seen from above: (cx + R(sin t + 2 sin 2t), cy + R(cos t - 2 cos 2t) + 0.3R); target line from x 0.04w to 0.96w at cy + 3 sin(3 pi i/N). `set(t)`: e = easeInOut(t); polyline lerp(knot, line, e); width 1.6, colour `#EDE3CF`, shadow `rgba(242,226,196,.7)` blur 8; alpha 1, falling to .4 over t .85..1; the heart: radial glow radius 18 at (cx, cy + 0.3R), `rgba(255,246,228,.95)` to 0, alpha 1-e. |
| `ring({natal})` | 1.2 above. |
| `haze(canvas, need)` | The opening only (wiping the plate): a grey veil with 140 soft blobs, erased by a soft brush max(26, 10% of width); done when `need` (0.55) of a 24x32 probe is clear. Listed for completeness; not used in this part. |

### 6.5 The seal (glyphs.js:24-40, app.css:196-207)

A round element 134 px (small 64 px; 42 px in the plan rows). SVG 120 x 120, every circle roughened by
`feTurbulence fractalNoise baseFrequency 1.1, numOctaves 2, seed 7` + `feDisplacementMap scale 2.6`:
a disc r 54 filled cinnabar (opacity 0, .94 once stamped), a ring r 54 stroke 4.5 cinnabar, a ring r 47 stroke 1 at
.7; outside them a progress ring r 63 (pearl, width 1.2, round caps, opacity .7) drawn from the top
(`stroke-dasharray = 2 pi 63 p, 400`), hidden once stamped. In the middle the seed syllable, Noto Serif Devanagari 600,
46 px (small 22 px), cinnabar (paper colour once stamped), nudged down 4 px (small 2 px). `stamped`: bounce .55 s
cubic-bezier(.3,1.6,.5,1), scale 1.18 -> .94 (60%) -> 1. `setProgress(p)` drives the ring.

Syllables (copy.js:10-59): acala `हां`, amitabha `ह्रीः`, vairocana `वं`, manjushri `धीः`, samantabhadra `अं`,
mahasthamaprapta `सः`, akasagarbha `त्राः`, sahasrabhuja `ह्रीः`. Checked: all eight equal `bija_devanagari` in
`data/guardians.json` code point for code point, so the Swift port should load them from that file rather than
retype them (the rule in the repo's AGENTS.md). Devanagari, not Chinese; shaping needs the bundled
font (CoreText handles the conjuncts). The rough edge has no SwiftUI filter equivalent: either pre-render the ring
art from the SVG once, or displace the circle paths with a seeded noise.

### 6.6 The six lines (glyphs.js:43-52, app.css:254-262)

Bottom line first (a reversed column); width 86, gap 9, line 7 px (small: 46, 5, 4); whole = one bar; broken = two
bars 41% wide at each end; bars pearl with a 10 px glow `rgba(242,226,196,.35)`, the moving line cinnabar with
`rgba(200,55,45,.5)`; radius 1. Hidden lines are scaled to 0 width and transparent; `on` grows them from the centre
over .7 s (cubic-bezier(.2,.8,.2,1)).

### 6.7 Line drawings (glyphs.js:7-21)

`OBJECT_SVG` lamp, key, thread (stroke cinnabar 1.4), paper: 64 x 64, stroke 1.25, round caps. Used by the warm-up and
the plan screen, not in this part; port the path data as is.

---------------------------------------------------------------------------------------------------------------------

## 7. States, transitions, edge cases

### 7.1 What is kept between launches (this part)

| State | Stored lamp | Meaning |
| :--- | :--- | :--- |
| none | `lamp == null` | no lamp burning (doors) |
| burning n | `night = n < 7`, no vow | tended n times |
| seventh unanswered | `night = 7`, no vow | the seventh tend done, "Has it given?" not answered yet (or the act night was night 7) |
| given | `night = 7`, `vow = yes` | the vow is returned on the next night |
| tied | `night = 7`, `vow = no` | closed on the server already; leaves the phone on the next night |

### 7.2 Transitions

| # | From | Trigger and condition | To | Kept on the phone | Server | Event |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | plan / their star | | sky turns | | `/api/reading` starts (AI only) | |
| 2 | sky | she lets go of the ring | spin, lot forms | | | `turn` |
| 3 | lot shown | tap; answer or 16 s | reading | | | `reading` |
| 3a | lot shown | answer is crisis | help page, then doors | | | (server counted) |
| 3b | lot shown | answer is decline | turned away, then doors | | | (server counted) |
| 4 | reading | remedy button (after the reveal) | clearing | | | |
| 5 | clearing | act done | after-line, tap | | | `clear` |
| 6 | clearing | tap, a mark is due | mark | | | |
| 7 | clearing / mark | tap / "Light the lamp" or "Back to the lamp" | first lamp | lamp lit, night 1 | `/api/lamp` | `mark` (if shown), `lamp` |
| 8 | first lamp | tap "Rest" | rest | | | |
| 9 | rest | "Your mark for ..." | mark sheet; back -> rest | | | `markAgain` |
| 10 | rest, doors, sanctuary | "Privacy & help" | sheet (section 5); close -> same screen | | | |
| 11 | launch with a lamp | same civil night or bad date | rest | | | |
| 12 | launch | given | the vow | | | |
| 13 | launch | tied | doors, no screen | lamp dropped, past += tied | close retried (`lastDay`) | |
| 14 | launch | seventh unanswered | lit night room, opener, "Has it given?" (past) | | | |
| 15 | launch | burning n | unlit night room, opener | | | |
| 16 | night room | n+1 < 7, chart and sealed day ok | question | | | |
| 17 | question | answer | reply + tonight, tap | | | |
| 18 | reply | worse, not still, remedy not lamp | once more (half holds), new room | | | |
| 19 | reply / once more | | gift | | | |
| 20 | gift | given, no crisis words | words rise into the lamp | (nothing) | | `night {gave:true}` |
| 21 | gift | "Not tonight" | | | | `night {gave:false}` |
| 22 | gift | crisis words | help page; "I'm safe" -> new unlit room | (words dropped) | | `night {gave:false}`, `crisis {where:phone}` |
| 23 | night room | n+1 >= 7 and tonight is the act night | act line, tap | | | |
| 24 | | hold 1400 ms | tend | night, lastDay, lastAt | `/api/lamp/tend` | `tend` |
| 25 | tend | reached 7, not the act night | "Seventh night. Has it given?" | | | |
| 26 | tend | otherwise | phase line or "tell me" line, "Rest" | | | |
| 27 | seventh | "It has" | "Then tomorrow...", rest | vow yes | | `vow {yes}` |
| 28 | seventh | "Not yet" | "Then tie it here...", rest | vow no | `/api/lamp/close tied` | `vow {no}`, `close {tied}` |
| 29 | the vow | hold 2400 ms | gold, words in, seal, "Returned", tap | lamp dropped, past += returned | `/api/lamp/close returned` | `close {returned}` |
| 30 | | tap | shop | | | |
| 31 | shop | "Bring something" | doors | | | `shop {bring}` |
| 32 | shop | "Not now" | sanctuary; "Bring something" -> doors | | | `shop {later}` |
| 33 | sheet | "Keep my words here from now on" | main view, not agreed | | `/api/consent` false | |
| 34 | sheet | notice answered | main view | | `/api/consent` | |
| 35 | sheet | "Yes, erase it all" ok | "It is all erased.", then the invitation door | everything cleared | `/api/account/delete` | |

### 7.3 Edge cases

1. **Missed nights.** Opener "You missed a night. I kept the lamp anyway." (any gap over one civil day, also before
   the seventh-past question). The count goes up by one only; the calendar does not wait, so "Night 3 of 7" can sit
   on calendar night 5 and the reply speaks of night 5 (phase, kind, gives). An act night or a mark day that fell on a
   missed night is never mentioned; eves are lost too. The server answers `{missed: true}`.
2. **Coming back days later, past calendar night 7.** The lamp just carries on: talk while the count is under 6
   (`tonightOf` keeps working for night 8, 9...; `act` false, `phase` after), the seventh question when the count
   reaches 7. There is no local lapse. The server refuses tends more than 14 days after the sealing (400) and the
   phone keeps its own count; on the server a lamp untended for 14 days no longer blocks a new one and is closed as
   `lapsed` when the next is lit. A returned vow more than 30 days after the last server tend gets a silent 400.
3. **Same night again.** Reopening on the same civil night shows the rest screen; that includes after "It has"
   (saidYes) and after "Not yet" (saidNo, the lamp still drawn lit). A night that was left before the tend replays from
   the opener (the question and the gift again; the `night` event can be counted twice); after the tend it is saved.
4. **Between midnight and 04:00** it is still the night before. Lit at 01:00 and back at 21:00 the same day is the
   next night (gap 1); the opener compares 420 with 180 and says "Earlier than last night". An afternoon visit counts
   as the latest of all (17:00 = 1380), so 17:00 then 19:00 reads "earlier". Clock set back, or flying west across the
   date: `daysBetween <= 0` -> rest. Daylight-saving days move the 04:00 boundary by an hour (4.1). The flip at 04:00
   is absolute: tended at 03:50 and opened again at 04:10 is the next night (the room, the question, another tend),
   twenty minutes apart.
5. **Tied, then the next night.** `letGo` closes again on the server (a harmless retry) with `lastDay`, drops the lamp
   and goes straight to the doors: no line, no seal, no shop. The doors then say "A new matter takes a new lamp." when
   she has none left.
6. **"It has", then days later.** No gap check: the vow, then the shop.
7. **A crisis during a night.** Only the gift text is checked (on the phone, no model). The words are dropped unseen;
   `night` then `crisis {where: phone}` events; the help page; "I'm safe. Take me back." returns to a fresh unlit lamp
   room and the night continues to the tend. A crisis in the reading's answer (server or model) shows the help page and
   then the doors; no lamp is lit and the free lamp is not used.
8. **No server id for the lamp** (`/api/lamp` failed: offline, 402 no lamp, 409 another lamp still lit, 400 a
   `sealedDay` more than 2 days from the server's date). Silent. The lamp works fully on the phone; tends and closes
   are never sent; the server's wallet is not charged. A common cause: the previous lamp's close never reached the
   server, so it still counts as lit (409) until 14 days untended.
9. **Server count differs from the phone's.** When the server answers a tend, its number wins. After a failed tend the
   server is a night behind, so the next tend can show the same "Night N of 7" twice; a server at 7 returns `{night: 7,
   done: true}` and jumps the phone to the seventh question. If the phone reaches 7 while the server is under 7, the
   close gets 409 and the server lamp stays lit (8).
10. **Offline.** The reading falls back to the written lines as soon as the sky stops (`source: offline`), or after 16 s
    if the request hangs; the lamp has no id; tends count locally; closes are lost (except the tied retry); events are
    dropped (no queue); the shop shows the no-purchase note; Erase everything says "It could not be erased just now.
    Try again in a moment."; the consent change silently does nothing; the help lines still dial. On the web, being
    offline at launch shows the invitation door (`api.me` fails -> `gate`), which blocks the lamp until the server is
    back.
11. **Remedy is the lamp, or tonight is still.** "It pressed" brings no second act. A still sealing night forces the
    lamp as the remedy and adds the still line to the reading.
12. **No chart or a bad sealed day** (should not happen): no question, no gift, phase from the count, the vow's seal
    without a syllable, no mark on the rest screen.
13. **Seventh tend on the act night** (4.8): the question moves to the next night. If a night was missed the act day
    is already behind, so the question comes at once.
14. **Gives on night 7, or an eve on night 7**, on a seventh tend that is not the act night: not said (4.7).
15. **The mark.** No date (occasion day unknown and no act night, or no night found for the act): the stamp is the
    label and the nights say nothing about it. An occasion more than 6 days out: "For the day you walk in" with a date
    that can be past night 7. A day 0 mark is "For today" and is only for the first night. The mark can be seen again
    only while its lamp is on the phone.
16. **Killed mid-flow.** Before `firstLamp` saves the lamp (anywhere in the reading, clearing or mark) the matter is
    gone; next launch shows the doors and the server has no lamp. During the vow before `archive` the vow replays the
    next launch; after `archive` the shop is skipped.
17. **Erase everything while a lamp burns:** the lamp goes out, every server row goes, and she must come back through
    the invitation door.
18. **Long words in the gift or the matter** stay on one line each (`wrap` never breaks a word); lines are `nowrap`.
19. **Consent withdrawn during a lamp:** no effect on the nights.

### 7.4 Suggested Swift shape for this part (not in the web; a proposal)

- `Lamp` / `LampReading` / `PastLamp` `Codable` structs matching 4.2 field for field (keep unknown fields out; keep
  `vow` optional).
- A pure `NightRouter.entry(lamp:chart:now:calendar:) -> .rest | .returnVow | .letGo | .seventhPast(opener) |
  .night(opener, talk: Bool, actTonight: Bool)` and pure helpers `opener(gap:now:lastAt:)`,
  `shouldClearAgain(answer:tonight:remedy:)`, `phase(...)`, so every branch in 4.6-4.8 is tested without UI.
- Port `rules.js` and the copy functions (`loosenLine`, `NIGHTS.*`, `tonightLine`, `markFor`, `markOf`, `stampOf`,
  `wrap`, `civilOf`, `evening`) as pure Swift and check them against node output (section 8). Export the copy tables
  from `copy.js` to JSON with a node script instead of retyping them.
- One `FX` model (particles in global coordinates) drawn by one `TimelineView(.animation)` + `Canvas` overlay with
  `.plusLighter`; effects as functions on it returning `async` completion where the web awaits them.

### 7.5 Decisions to raise before porting (the web does X; the app might do otherwise)

1. When the lamp is re-checked: the web only on load. The app could re-run the router on launch, on returning to the
   foreground, and at 04:00 while open.
2. Offline at launch: the web shows the invitation door; a native app with a stored session could go to the lamp
   from the phone's own state.
3. Sending tends, closes and events: fire and forget on the web (only the tied close is retried). An outbox would keep
   the server's one-lamp rule, the counts (7.3 items 8 and 9) and the funnel right.
4. Nothing is shown while the reading waits up to 16 s after her tap.
5. A small screen has to scroll to find the remedy button; the web never scrolls for her.
6. The stored reading is never shown again; it could be dropped to the fields in 4.2 or offered again.
7. No local lapse for a lamp left for months.
8. Where the phone's state lives: the web's localStorage is not backed up; the app's file (birth date, chart, matter,
   reading) should probably be excluded from backups to keep "stays on this phone" true.
9. Keeping the mark: share sheet (as the web) or a direct save to Photos (needs a permission string). Tracing has no
   VoiceOver alternative on the web.
10. Help-line country: time zone and language (as the web) or the App Store storefront (as where.js says the app will).
11. The shop sells in the app (StoreKit, 4.10); the web's preview notes must go.
12. The session token: the server sets it as a cookie on `POST /api/session` and accepts a Bearer header; a native
    client needs either the cookie jar or a small server addition returning the token (belongs to the opening map).
13. After Erase everything the web needs a new invitation to come back in.
14. The web has no haptics, no reminders (doc 11 §8) and no voice; the old app's `EveningReminder.swift` exists if a
    reminder is wanted.
15. The repo's root `AGENTS.md` still describes the earlier on-device book (Compass, Sanctuary, Keeper, a
    subscription, no server, no model). It does not describe this flow, and its scope and paywall sections conflict
    with the decisions that stand (pay per lamp, the server, the model behind it). Its language and material rules
    (no Chinese characters, Devanagari seed syllables from `data/guardians.json`, the palette, the four fonts) do
    match what the web does. Whoever leads the rebuild should say which document a Swift engineer follows.

---------------------------------------------------------------------------------------------------------------------

## 8. Golden vectors (from the web modules under node)

Regenerate with the scripts in `ios/docs/rebuild/.work-flow-back/`
(`node examples.mjs`, `node mark-edge.mjs`, `TZ=America/New_York node civil.mjs`). `shim.mjs` stubs the browser globals
so `reading.js`, `mark.js` and `asking.js` load.

### 8.1 One matter

Birth 1994-03-02 -> `{natal: 15 (The Heart), guardian: 'amitabha'}`. Sealed 2026-12-10; door `love`, shadow `left`;
line "Since they left, you keep the door open and call it hope, and it's wearing you down."; warm object `thread`.

Skeleton: class `tie` (so the nightly replies use the `tie` row), lot 34 (upper 4, lower 1, moving 5, lines
`[1,1,1,1,0,0]`, grade `hand`), block `hollow`, candidates `[sendoff, untie]`, tonight 19 (The Maiden), kind `edge`,
special null, still false, loosen `{night 5, kind kin}`. Remedy `untie`, foretold true ("You took the red thread
before you knew why."). The script feeds a stand-in model answer (focus "in the open doorway" and a third verdict
line) so the composed reading shows every field.

| Plan | `when` | Mark |
| :--- | :--- | :--- |
| knot | null | none |
| when / speak | night 3, `2026-12-12`, breaking: "Say it on Saturday the 12th, a Break night." / "The old book keeps Break nights for facing down what works against you." | For the night you say it, `2026-12-12`, "Saturday · Dec 12" |
| when / leave, occasion in 3 days | night 6, `2026-12-15`, echo: "Go on Tuesday the 15th, an Echo night." / "On an Echo night, the old book says, whatever you do goes well. Not on Saturday the 12th: a Break night." | For Sunday, `2026-12-13`, "Sunday · Dec 13" |
| between (their star 5) | null; between x kin, y bloom, `both`: "Their star falls on your Kin. Yours falls on their Bloom." / "The current runs both ways. The old book counts this good from either side. On your side, you can stop bracing." | none |

Other marks for the same chart (door `love`, shadow `wontchoose`): when/mend + occasion with no day -> label "For the
day you walk in", day `2026-12-13` (the act night), stamp "Sunday · Dec 13"; occasion 0 -> "For today", "Thursday · Dec
10"; occasion 1 -> "For tomorrow", "Friday · Dec 11"; occasion 9 -> "For the day you walk in", "Saturday · Dec 19";
when/finish -> "For the night you finish it", "Friday · Dec 11".

### 8.2 The nights of the "when / speak" lamp (loosen 5, act day and mark day 2026-12-12)

| Night | Day | kind | flags | `tonightLine` |
| :--- | :--- | :--- | :--- | :--- |
| 2 | 12-11 | ripen | actEve, markEve | Tonight is a Ripen night for you. What is ripe comes loose. Tomorrow is the night to say it. |
| 3 | 12-12 | breaking | act, markToday | Tonight is the night to say it. Carry the mark with you. |
| 4 | 12-13 | friend | | Tonight is a Friend night for you. Help is nearer than it looks. |
| 5 | 12-14 | kin | gives | Tonight it gives. You'll feel it before you see it. |
| 6 | 12-15 | echo | after | Tonight is an Echo night for you. The old book says whatever you do goes well. |
| 7 | 12-16 | bloom | after | Tonight is a Bloom night for you. Your light is up. |
| 8 | 12-17 | ebb | after | Tonight is an Ebb night for you. What presses on you weighs the most tonight. Keep close to home. |
| 9 | 12-18 | ease | after | Tonight is an Ease night for you. The ground settles under you. |

The "leave + occasion in 3 days" lamp (act 12-15, mark 12-13): night 3 "... Tomorrow you walk in. Carry the mark with
you."; night 4 (mark day) nothing about the mark; night 5 "Tonight it gives. You'll feel it before you see it.
Tomorrow is the night to go."; night 6 "Tonight is the night to go."

Still nights for natal 15 in December 2026: 12-06 (origin), 12-24 (seed), 12-31 (friend, a rakshasa night).

### 8.3 The opener (gap 1)

| Last | Now | evening | Opener |
| :--- | :--- | :--- | :--- |
| 22:00 | 22:25 | 240 -> 265 | same |
| 22:00 | 22:31 | 240 -> 271 | later |
| 23:00 | 01:00 | 300 -> 420 | later |
| 01:00 | 23:00 | 420 -> 300 | earlier |
| 17:00 | 19:00 | 1380 -> 60 | earlier |
| 19:00 | 17:59 | 60 -> 1439 | later |
| 03:30 | 04:30 the same morning | 570 -> 630 | later (03:30 counts for the night before, 04:30 for the new day: gap 1) |

### 8.4 `civilOf` (TZ America/New_York)

12-10 03:59 -> 12-09; 12-10 04:00 -> 12-10; 12-11 01:10 -> 12-10; 2026-03-08 04:30 -> 03-07; 03-08 05:00 -> 03-08;
2026-11-01 03:00 -> 11-01.

### 8.5 `wrap`

`wrap("The meeting ran long and I said nothing again", 24)` -> `["The meeting ran long and", "I said nothing again"]`;
the 8.1 line at 26 -> `["Since they left, you keep", "the door open and call it", "hope, and it's wearing you",
"down."]`; a 38-letter word stays whole; `""` -> `[]`.
