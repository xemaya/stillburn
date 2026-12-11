# Stillburn web prototype, front half: from launch until the reading appears

A map for the SwiftUI rebuild. Read from `web/` and `server/src/app.js` on branch `move-star`, 2026-12-10 (read-only). Every claim carries a `file:line` so it can be checked. The API examples in Appendix C were captured from the real server, run locally with a throwaway database and a dummy model endpoint, so every model job fell back to its prewritten lines. Hostnames, keys and tokens are placeholders (`<API_BASE_URL>`, `<token>`, `<uuid>`).

**Scope.** Boot, the invitation door, the warm-up, the birth night, inviting the guardian, the asking (doors, shadow, AI notice, telling, restatement, sealing), the next-lamp paywall, the plan, their star, and the call into `turnAndRead` (reading.js). The sky, the reading, the clearing, the mark and the lamp's nights are the back half (reading.js, clearing.js, mark.js, lamp.js). They appear here only where the front half hands over to them or loops back.

Contents: 0 Orientation · 1 ui.js primitives · 2 api.js, the store, events, URL flags · 3 The flow, step by step (S1 to S25) · 4 Screens and transitions · 5 Odd, buggy or to decide · 6 Port notes · Appendices A (data tables), B (literal strings outside copy.js), C (API examples), D (arrival, guess, chart and country rules).

---

## 0. Orientation

### 0.1 Modules in the front half

| module | what it holds |
| :--- | :--- |
| `main.js` | `boot()` (the launch decisions and the outer loop), `askAndRead()` (one matter, from doors to the lamp), `turnAway()` |
| `ui.js` | DOM primitives, `FAST`, `wait` (section 1) |
| `api.js` | server calls, the account cache, the phone's store (section 2) |
| `opening.js` | `gate`, `arrival`, `breath`, `take`, `warmClose`, `birth`, `inviteGuardian` |
| `asking.js` | `doors`, `shadows`, `tell`, `confirm` (with `listening`, `sayItYourWay`, `sealMatter`), `declined`, `markFor`, `planAhead`, `theirStar` |
| `consent.js` | `beforeTelling`, `notice`, `aiAllowed`, `noticeDue`, `legalLinks` |
| `help.js` | `crisis`, `helpLines` (uses `where.js` `countryOf`) |
| `paywall.js` | `lampsLeft`, `lampFor`, `packs` |
| `keeping.js` | the "Privacy & help" sheet, reached from the corner of the doors screen |
| shared with the server (pure) | `rules.js` (calendar, chart, doors, shadows), `copy.js` (every line), `safety.js` (`flagsCrisis`), `bounds.js` (`declineOf`) |
| visual helpers | `fx.js` (`startDust`, `reduceMotion`, `haze`, `dissolveToPoint`, `flare`), `glyphs.js` (`OBJECT_SVG`, `seal`, `hexagram`) |

### 0.2 Notation

- **W(n)**: `ui.wait(n)`, a JS timer scaled by SPEED. SPEED is 1 normally, 0.5 when the system asks for reduced motion, and 0.12 with `?fast` (FAST wins). See 1.1.
- **raw n**: anything not scaled. That covers `setTimeout` used directly, the particle effects, CSS transitions and keyframes, and every real-time measurement (the breath, holds).
- **say(k, s)**: a line of k sentences at stagger s. Its `done` resolves after W(60 + (k−1)·s + 800). The sentence counts used below come from the same regex (1.4).
- **.fade**: in the DOM at opacity 0. It shows when `.on` is added (CSS opacity transition 1.1 s raw).
- **appended visible**: no fade class, so it appears with its screen.
- Copy is quoted exactly, with its `copy.js` key. Strings not in copy.js are marked *(literal, file:line)* and listed in Appendix B.

### 0.3 The page shell (`index.html`, `css/app.css`)

- `<html lang="en">`, `viewport-fit=cover`, `theme-color #0B0C0E`, `robots noindex` (index.html:1–17).
- **Layers**, bottom to top:
  - z0, `body::before`: radial gradient (130% 90% at 50% 36%), #17181C 0% → #0F1013 46% → #08090A 100%.
  - z1, `canvas#dust` (aria-hidden).
  - z2, `main#stage` with **`aria-live="polite"`**, so every screen's text is announced.
  - z4, `canvas#fx` (aria-hidden): flares and particles.
  - z5, `body::after`: SVG fractal-noise grain at opacity .06, pointer-events none (app.css:28–48).
- **No page scroll.** html and body are `overflow:hidden`; only `.screen.scroll` and the sheet scroll. There is no text selection except in inputs, no tap highlight and no long-press callout (app.css:29–35).
- **One screen at a time:** `section.screen` in `#stage` (app.css:50–58).
  - Box: max-width 460 px. Padding: safe-area-top + 28, 26 at the sides, safe-area-bottom + 64.
  - Layout: flex column, centred both ways, gap 26, text centred. Opacity transition .55 s.
  - Variants:
    - `.top`: flex-start; top padding safe + 9vh.
    - `.scroll`: overflow-y auto, flex-start; top padding safe + 7vh.
    - `.plate-screen`: flex-start, gap 18; top padding safe + 4vh.
    - `.help`: left-aligned, stretch, gap 18.
    - `.notice`: left-aligned, stretch, gap 18; its meta and title are centred.
- **Colour tokens** (app.css:9–25):
  - night #0B0C0E
  - pearl #EAE6DD; dim .66, faint .40, hair .16
  - glow rgba(242,226,196,.45)
  - mint #C9E7E2
  - paper #F3EFE6
  - cinnabar #C8372D; deep #B32821
  - ember #D96B27, only where something burns
- **Fonts.** All four live in `ios/StillburnKit/Sources/StillburnKit/Resources/Fonts/`, which the server serves at `/assets/fonts/`.
  - Cormorant Garamond VF (serif). The guardian's voice is italic 400.
  - Inter VF (sans): notes and buttons.
  - JetBrains Mono VF: meta lines, hints, labels.
  - Noto Serif Devanagari VF: the guardian's name line and the seal syllable. Devanagari, not Chinese.
- **Type.**
  - `.voice`: serif italic, clamp(24px, 6.5vw, 31px)/1.3, max-width 16.5em, `text-wrap: balance`. `.voice.small` is clamp(21px, 5.6vw, 26px). On screens under 700 px tall, `.voice` is 23px.
  - `.meta`: mono 10.5px, .22em tracking, uppercase, pearl-faint.
  - `.note`: Inter 12.5px, pearl-faint, max-width 26em. `.note.plain` is pearl-dim and is used for disclosures.
  - `.matter`: serif roman, clamp(25px, 6.8vw, 31px)/1.28, max-width 15em.
- **Buttons** (`.btn`):
  - Pill: radius 999, 1px border at pearl .32, min-height 48, padding 14×26.
  - Text: Inter 11.5px, weight 500, .22em tracking, uppercase.
  - Pressed: scale .97 and a faint fill.
  - `.quiet`: no border, pearl-dim. `[disabled]`: opacity .22 and no pointer (app.css:92–104).

---

## 1. ui.js primitives

### 1.1 Speed: `FAST`, `SPEED`, `wait` (ui.js:5–9)

```js
const params = new URLSearchParams(location.search);
export const FAST = params.has('fast');
const SPEED = FAST ? 0.12 : reduceMotion ? 0.5 : 1;
export const wait = (ms) => new Promise((r) => setTimeout(r, ms * SPEED));
```

- `FAST` is read once at load. `?fast`, `?fast=1` and `?i=X&fast` all count.
- `reduceMotion` is `matchMedia('(prefers-reduced-motion: reduce)').matches`, also read once (fx.js:6).
- **Scaled:** `wait()`, and hint delays, which multiply by SPEED themselves (ui.js:85).
- **Not scaled:**
  - CSS transitions and animations.
  - `tap()`'s 350 ms arming.
  - `haze()`'s 900 ms.
  - `dissolveToPoint` (2.2 s) and `flare` (1.1 s by default).
  - The breath measurement and every `hold()` duration. Under FAST, though, a hold completes on press.
- **Consequences:**
  - Reduced motion makes the whole pacing twice as fast, not calmer.
  - Timeouts built from `wait()` shrink with it. The minimum "Listening" time (asking.js:143, 1.8 s) and the reading's model timeout (reading.js:30, 16 s) become 0.9 s and 8 s under reduced motion, and 216 ms and 1.92 s under `?fast`.
- **Reduced motion in CSS** (app.css:411–413) switches off these looping animations:
  - the objects' bob;
  - the orb's idle pulse and flicker;
  - the lit door's breathing light;
  - the eyes' pulse;
  - the hint's breathing.
- **Also under reduced motion:** the dust never starts (1.14). One-off transitions such as fades, the stamp and the zoom still run.

### 1.2 `h(tag, attrs = {}, ...children)` (ui.js:11–33)

- `tag` is `name.class1.class2`; the name defaults to `div`.
- Attributes:
  - null or false: skipped.
  - `style`: an object. Keys starting with `--` go through `setProperty`; others through `style[key]`.
  - `text`: sets `textContent`.
  - `svg`: sets `innerHTML`, only ever with the code's own fixed SVG strings.
  - `onX` with a function: `addEventListener('x')`.
  - Anything else: `setAttribute`, with `true` becoming `''`.
- Children are flattened. null and false are skipped; anything that isn't a Node becomes a text node.

### 1.3 `async screen(...classes)` → Promise of the new section (ui.js:35–50)

Every caller writes `const el = await screen(...)`.

1. Build `section.screen.<classes>`.
2. If a screen is showing, remove its `.in` (CSS opacity 1 → 0 over .55 s raw), wait **W(560)**, then remove it from the DOM. The caller's `await` includes this wait.
3. Append the new section to `#stage`, force layout, and add `.in` (opacity 0 → 1 over .55 s raw).
4. Make it current and resolve with it **without waiting for the fade-in**: the caller fills it while it fades in.

Effects:

- Screens never overlap. The old one fades out completely before the new one starts fading in.
- The first screen of a page load has no fade-out.
- There is no role or label; the live region announces what is appended.
- With `?fast` the old screen is removed after 67 ms, before its 550 ms CSS fade has run, so it pops out.

### 1.4 `sentences(t)` (private, ui.js:52)

```js
(t.match(/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g) || [t]).map((s) => s.trim()).filter(Boolean)
```

- A sentence ends at one or more of `. ! ?`, plus an optional closing quote. Text after the last terminator is the last sentence.
- Abbreviations split: "Dec. 9" is two sentences.
- Model lines also go through this, so port it exactly or the pacing changes.

### 1.5 `say(parent, text, { cls = 'voice', stagger = 1000, before = null })` → `p` with `.done` (ui.js:55–70)

- **DOM.** A `p` whose classes come from `cls` split on spaces ('voice small' gives `p.voice.small`; 'matter' gives `p.matter`).
  - Each sentence is a `span.s` holding the sentence plus one trailing space.
  - It is inserted before `before` if given, else appended to `parent`.
- **`done` sequence:** W(60); then for each span, W(stagger) before every span after the first, and add `.on`; then W(800).
- **CSS** (app.css:62–71):
  - Under `.voice`, a span goes from opacity 0 and blur 7px to opacity 1 and blur 0 over **1.2 s raw**.
  - `.voice` itself has an opacity transition of .6 s; `.voice.dim` sits at opacity .28 (used by the breath).
  - `p.matter` has no span rule, so its sentences show at once; its only caller passes `stagger: 0` anyway.
- **Timing.** `done` resolves 800 ms after the last sentence starts to appear, about 400 ms before that sentence's 1.2 s fade ends. Whatever comes next starts while the last sentence is still sharpening.
  - 1 sentence: W(860)
  - 2 at 1000: W(1860)
  - 3 at 1000: W(2860)
- **A11y.** The whole text is in the DOM from the start (the spans are only transparent), so the live region announces it before it can be seen.
- `text` must be a string; null would throw inside `sentences`.

### 1.6 `vanish(el, ms = 600)` (ui.js:73–79)

- Does nothing for null.
- Otherwise: inline `transition: opacity <ms>ms ease`, opacity 0, **W(ms)**, then remove the element.
- The CSS duration is raw but the removal is scaled, so under `?fast` the element pops.

### 1.7 `hint(parent, text, delay = 2200)` → `div.hint` with `.clear()` (ui.js:82–88)

- Appends `div.hint` with the text at once, at opacity 0.
- Adds `.on` after `setTimeout(delay × SPEED)`.
- **CSS** (app.css:82–88):
  - Absolute, across the screen's bottom: left and right 0, bottom at safe-area + 26 px.
  - Mono 10px, .24em tracking, uppercase, pearl-faint, centred, pointer-events none.
  - `.on`: fades in over 1 s, then breathes forever (opacity down to .35 at 50%, 3.4 s). The breathing is off under reduced motion.
- `clear()` cancels the timer and removes the hint at once, with no fade.
- A11y: it sits in the live region, so it may be announced before it shows.

### 1.8 `holdHint(parent, text, delay)` → `{ down, up, clear }` (ui.js:94–101)

- Shows `hint(parent, text, delay)`.
- `down()` clears it; pass it to `hold` as `onDown`.
- `up()` clears it and shows a new hint with delay 1400, so it comes back if she lets go early; pass it as `onUp`.
- `clear()` removes it.
- **Not used before the reading.** The seal hold in S10d uses a plain hint. lamp.js and clearing.js use `holdHint`.

### 1.9 `tap(parent, { text = 'Tap to go on', delay = 2400 })` → Promise<void> (ui.js:104–115)

- Shows `hint(parent, text, delay)`.
- After **raw 350 ms** it listens for `pointerup` on `parent`, the screen section.
- A pointerup whose target is inside a `button, a, input, textarea, select` is ignored. The first other one removes the listener, clears the hint and resolves.
- She can tap through any time after 350 ms, before the hint shows.
- **Pointer only:** no keyboard or switch path.
- The section is at most 460 px wide. On a wide window, taps beside it don't count; on a phone it is full width.
- The default text "Tap to go on" is *(literal, ui.js:104)*.

### 1.10 `choose([[element, value], …])` → Promise<value> (ui.js:118–122)

- Adds a `{ once: true }` click listener to each element and resolves with the value of the first one clicked.
- Elements are **not disabled** afterwards. Later clicks do nothing, because the promise is settled, but they are still possible.
- Callers use native `button`s, so keyboard and assistive tech work.

### 1.11 `clicked(btn)` → Promise<void> (ui.js:124)

Resolves on the first click.

### 1.12 `hold(el, { ms = 800, accumulate = false, onProgress, onDown, onUp })` → Promise<void> (ui.js:130–177)

- Prevents the context menu on `el`.
- **pointerdown** (ignored once done):
  - `preventDefault`, `setPointerCapture`, `onDown()`.
  - **With FAST:** finish at once, i.e. `onProgress(1)` and resolve.
  - Otherwise start a requestAnimationFrame loop that adds real frame time to `held` and calls `onProgress(min(1, held/ms))` each frame.
  - At 1 it finishes: stop the loop, remove the pointerdown listener, `onProgress(1)`, resolve.
- **pointerup, pointercancel or lostpointercapture** while holding:
  - Stop the loop and call `onUp()`.
  - Unless `accumulate` is set, `held` resets to 0 and `onProgress(0)` is called, so progress is lost.
- Durations are real time, not scaled.
- There is no keyboard path, even where `el` has `role=button`.
- Before the reading it is used only for the guardian's seal (900 ms, S10d).

### 1.13 `centreOf(el)` → `{ x, y }` (ui.js:180–183)

The centre of `getBoundingClientRect()`, in viewport px. It aims flares and dissolving text.

### 1.14 Visual helpers used before the reading

- **`startDust()`** (fx.js:20–52): 46 motes on `#dust`.
  - Each mote: random position; radius 0.4–1.6 px; vx ±0.03; vy −0.03 to −0.11, rising.
  - Movement: velocity × dt × 0.96 px.
  - Alpha .05–.27, multiplied by (0.6 + 0.4·sin phase); the phase moves .0012 per ms.
  - Colour #EAE6DD. Motes wrap at the edges; dt is capped at 50 ms; paused while the page is hidden; DPR capped at 2.
  - Never starts under reduced motion, which leaves the canvas blank.
- **`flare(x, y, { color = '#FFF4DE', r = 30, ms = 1100 })`** (fx.js:180–200): a radial-gradient disc on `#fx`, drawn with additive ("lighter") compositing.
  - The colour fades to transparent at the edge.
  - Radius r·(0.6 + t); alpha (1 − t)·0.9, where t = elapsed / ms.
- **`dissolveToPoint(el, target, { color = '#F6ECD8', ms = 2200 })`** (fx.js:124–177): turns `el`'s text into light that flies to `target`.
  - Draws the text with `el`'s computed font onto an offscreen canvas, samples every 3rd pixel with alpha > 120, and makes one particle per sample.
  - Hides `el` (opacity 0) at once.
  - Each particle waits a random 0–35 % of `ms`, drawn as a dot in place, then flies a quadratic Bézier from its pixel to `target`.
    - Control point: x midway ± 60; y = min(own y, target y) − 40 − random 0–120.
    - Flight time ms·(0.55–0.80), ease-in-out cubic.
    - Dot radius 1.1 → 0.6; alpha .9 → .5.
  - Resolves when the last particle arrives, about 2.5 s at most. Raw time.
- **`haze(canvas, need = .55)`** (fx.js:249–331): see S10a.
- **`seal(bija, { small })`** (glyphs.js:24–40): `div.seal(.small)` with `role=button` and `aria-label="Seal"`.
  - Size 134 px; `.small` is 64 px; 42 px inside a plan row.
  - SVG 120×120, roughened by a turbulence displacement filter:
    - a cinnabar disc, opacity 0 until stamped, then .94;
    - an outer ring r54, stroke 4.5;
    - an inner ring r47, stroke 1 at .7.
  - A progress circle r63 (pearl, 1.2, round caps, opacity .7) starts at 12 o'clock. `setProgress(p)` sets its dash to 2π·63·p.
  - The bija: Noto Serif Devanagari 46 px (22 px small), cinnabar, turning paper-coloured when `.stamped`.
  - `.stamped` also plays the `stamp` keyframe (scale 1.18 → .94 → 1, .55 s) and hides the ring (app.css:196–207).
- **`hexagram(lot, { small, shown })`** (glyphs.js:43–52): `div.hex(.small)` with `aria-label="Lot N"`.
  - Six bars, bottom first (column-reverse). Each is whole or broken (two 41 % pieces); the moving one is cinnabar.
  - `.on` scales a bar in over .7 s.
  - Before the reading it is only an icon on the plan screen.
- **`OBJECT_SVG`** (glyphs.js:7–21): 64×64 line drawings of the lamp, key, thread and paper. Stroke 1.25 in currentColor; the thread is cinnabar at 1.4.
- **The orb** (app.css:114–126): a 22 px light inside a 190 px round hit area.
  - Fill: radial #FFFBF2 → #F5E9D2 → transparent, with soft glows. Scaled by `--s`.
  - `.idle` pulses (×1.18, opacity .82, 3.2 s).
  - The breath adds a halo ring: scale `--h`, opacity `--ho`.

### 1.15 Accessibility, as built

- **Present:**
  - `lang=en`; canvases are aria-hidden; the stage is a live region.
  - Every control is labelled (see each step); every choice is a native button.
  - The AI notice's agreements are `role=checkbox` with `aria-checked`.
  - The plan's icons are aria-hidden.
  - The Privacy & help sheet is `role=dialog aria-modal`, focused when it opens; Esc closes it.
- **Gaps** (fix these in iOS rather than copying them):
  - Tap-to-continue, the breath, the haze, the eyes and every hold have no keyboard or switch path. The eyes are `role=button` divs without `tabindex`; the haze canvas has an `aria-label` but no action.
  - `say()` lines and hints are announced before they are visible.

---

## 2. api.js, the phone's store, the account cache, events

### 2.1 Transport (api.js:3–28)

- **Paths.** Same origin, relative paths, `credentials: 'same-origin'`, so the `sb_session` cookie rides on every call. In iOS: `<API_BASE_URL>` + path.
- **POST**:
  - Sends a JSON body (`{}` when there is none) with `content-type: application/json`. The server answers 415 `json only` without that header (verified).
  - The response is parsed as JSON; a parse failure gives `{}`.
  - Non-2xx throws an `Error` with `.status` (the HTTP code) and `.code` (`data.error`); its message is `data.error || "http <status>"`.
- **No timeouts and no retries**, except the reading, which reading.js:30 races against W(16000).
- **Origin check.** The server refuses a POST whose `Origin` names another host: 403 `origin` (app.js:169–176, verified). URLSession sends no `Origin`.
- **Error bodies** are always `{ "error": "<code>" }`.

### 2.2 Every call

| call | request | callers | success | failures and what the caller does |
| :--- | :--- | :--- | :--- | :--- |
| `api.me()` | `GET /api/me` | main.js:65 boot (caught → null → gate); main.js:68 after the gate (**not caught**: a failure ends on ERR, S25); paywall.js:20 `lampsLeft` (caught → null); keeping.js:98 (caught → cached value) | 200 `{ user:{id, since, guardian, mansion}, lamps:[…], model, ai:{on, provider, version}, consent: null \| {version, provider, ai, health, at, current, granted}, wallet:{balance, free, bought, refunded, given, used, products, purchases, gift}, appAccountToken }` (Appendix C) | Any non-2xx, such as 401 `auth`: cache = null and **returns null** (doesn't throw). Network error: throws, and the cache keeps its old value. |
| `api.session(invite)` | `POST /api/session {invite}` | opening.js:20, 38 | 201 (new account) or 200 (already signed in): `{ user }`, with `Set-Cookie` on 201 | 403 `invite`, 429 `busy` (20 per IP per hour), network: the door shows `GATE.busy` for 429, otherwise `GATE.wrong` |
| `api.consent(p)` | `POST /api/consent {version, ai, health}` | consent.js:77 (the notice); keeping.js:73 (turning the AI off) | `{ consent }`, also written into the cached `me.consent` (api.js:30–34) | 400 `input` (a value is not boolean); 409 `version` (not the server's notice version). The notice resolves false: words stay on the phone this time, and she is asked again next time. keeping.js ignores the error. |
| `api.profile(p)` | `POST /api/profile {mansion: 0–26, guardian}` | main.js:87, fire-and-forget | `{ ok: true }` | 400 `input`. Ignored and **never retried** (see 5.2). |
| `api.restate(p)` | `POST /api/restate {door, shadow, text, probe, rejected, matter, today}` | asking.js:140, only when `ai` | see S17a | Any failure (429 `limit`/`busy`, 400, network) means the prewritten line, with source `template` |
| `api.reading(p)` | `POST /api/reading {door, shadow, grade, line, text, object, still, matter}` | reading.js:24, only when `ai` (handoff, S24) | `{ block, focus, line, emotion, crisis:false, source, remedy, foretold, matter }`, or `{ crisis: true }`, or `{ decline, matter }` | Checked in this order (app.js:344–371): 400 `input` (unknown door/shadow or grade, `line` over 300 or `text` over 800 characters, `object` not one of the four, `still` not boolean); crisis; decline; 402 `lamp` (no lamp left); then 429 `limit` (12 a day) or `busy`. Any error, a network failure, or no answer within W(16000) gives null, and the reading is built on the phone. |
| `api.lamp(p)` | `POST /api/lamp {sealedDay, door, shadow, block, remedy, lot, grade, loosenNight, matter}` | lamp.js:33 (back half) | 201 `{ id, night: 1 }` | Checked in this order (app.js:373–396): 400 `input` (`sealedDay` more than 2 days from the server's UTC date, an unknown door, shadow, block, remedy or grade, `lot` outside 1–64, `loosenNight` outside 2–7); 409 `lit` (another lamp is still lit, and it was tended, or lit, `LAPSE_DAYS` = 14 days ago or less; an older one is closed as lapsed and this one goes ahead); 402 `lamp` (no lamp left). The caller catches every error and keeps the lamp on the phone with `id: null`. |
| `api.tend(p)` | `POST /api/lamp/tend {id, day}` | lamp.js:366 | `{ night, missed? }`, `{ night, already: true }`, `{ night: 7, done: true }` | caught; the phone keeps its own count |
| `api.close(p)` | `POST /api/lamp/close {id, outcome: 'returned'\|'tied', day}` | lamp.js:251, 257 | `{ status }` | caught |
| `api.gift()` | `POST /api/lamp/gift {}` | paywall.js:48 | `{ given, wallet }` | 404 when `PREVIEW_FREE_LAMPS` is off. Caught → null → the button is re-enabled with no message. |
| `api.event(name, props)` | `POST /api/event {name, props}` | everywhere (2.5) | `{ ok: true }` | never throws: errors are swallowed and callers don't await it |
| `api.deleteAccount()` | `POST /api/account/delete {confirm:'delete'}` | keeping.js:114 | `{ ok: true }`; the server clears the cookie; the cache becomes null. A 401 also counts as done. | 429 `busy` and others throw; the sheet then shows `KEEPING.forgetFailed` |

The server also has `POST /api/iap/verify {signedTransaction}` (StoreKit 2, for iOS; app.js:236–252), `POST /api/logout`, `GET /api/health` and `POST /api/apple/notifications`. The web never calls them.

### 2.3 How an invitation link creates the session

1. **The link** is `<origin>/?i=<CODE>`. server.js:47 prints `http://<host>:<port>/?i=XXXX-XXXX` at start; `npm run invite` makes more.
2. **Boot.** Boot sends `GET /api/me`. Without a valid session, the answer is 401, `me` is null, and boot calls `gate(params.get('i'))` (main.js:65–67).
3. **Auto path.** With a code present, `gate` POSTs `/api/session {invite: code}` before showing anything. On success the door never appears. On any failure (wrong or used code, 429, offline) it shows the door with the code typed in (opening.js:19–21, 29).
4. **Server side** (app.js:204–217):
   1. A request that already carries a valid session (cookie or Bearer) gets 200 `{ user }`, and the invitation is not used.
   2. A per-IP window (`LIMIT_SESSIONS`, default 20 an hour) answers 429 `busy`.
   3. `normalizeInvite` uppercases, drops everything outside A–Z and 0–9, requires exactly 8 characters, and re-formats as `XXXX-XXXX`, so "ddbh ppeu" works (verified). Anything else is 403 `invite`.
   4. One seat is redeemed (`uses < max_uses`, not revoked), or 403 `invite`.
   5. It creates an anonymous user tied to the code; guardian and mansion stay null until `/api/profile`.
   6. It makes a 32-byte random token (base64url) and stores only its SHA-256, with a 365-day expiry.
   7. It logs `join`.
   8. It answers **201** `{ user }` with `Set-Cookie: sb_session=<token>; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000`, plus `; Secure` when `COOKIE_SECURE=1`.
5. **Codes** use the alphabet `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (no I, L, O, 0 or 1), eight characters (app.js:86–90).
6. **Back in boot.** `GET /api/me` again, uncaught (main.js:68). Then `history.replaceState(null, '', pathname + (FAST ? '?fast' : ''))` strips `?i=` and every other parameter except `?fast` (main.js:71).
7. **Later requests** authenticate by the cookie or by `Authorization: Bearer <token>` (app.js:108–126; Bearer verified locally).
   - For iOS: the token only ever appears in `Set-Cookie`, never in the JSON body.
   - Either keep the cookie (URLSession's `HTTPCookieStorage` stores HttpOnly cookies), or add a small server change that returns the token in the body for native clients, so it can live in the Keychain and go out as Bearer.

### 2.4 The account cache (api.js:20, 56)

- It is the module variable `me`. `account.get()` returns it without a request.
- **Set by every `api.me()`:** the JSON on 2xx, null on any HTTP error. A network failure leaves it untouched, so the previous value stays.
- `api.consent()` patches `me.consent`; `api.deleteAccount()` sets the cache to null.
- **Read by:**
  - consent.js: `noticeDue`, `aiAllowed`, and the provider name and version shown on the notice.
  - keeping.js: the sheet.
  - lamp.js `shop`: `wallet.gift`.
- **Refreshed** at boot (twice when the door was shown), at the start of every matter (`lampsLeft`, main.js:27) and again at `lampFor` (paywall.js:30). The notice decision therefore uses the `/api/me` fetched at the start of this matter.

### 2.5 `event(name, props)` (api.js:43)

- `POST /api/event {name, props}`, with `props` omitted when undefined. It never throws.
- **Server whitelist** (app.js:41–54):
  - An unknown name gets 400 (swallowed).
  - Only the whitelisted prop keys are kept.
  - A value is kept only if it is a finite number, a boolean, or a string matching `/^[a-z0-9_-]{1,24}$/i`.
  - `crisis` is stored without the account (app.js:58).
- **Events the server writes itself:** `join`; `decline` with `where: server | model`; `crisis` with `where: restate-server | restate-model | reading-server | reading-model`.
- **Events fired in the front half, in order:**

| name | props | when | file:line |
| :--- | :--- | :--- | :--- |
| `arrive` | `hour` (local, 0–23) | after the arrival **tap**, not on arrival | opening.js:63 |
| `breath` | `bucket` | on letting go | opening.js:115 |
| `take` | `object`, `switched` | after "Take it" | opening.js:162 |
| `birth` | none | on "Give it" | opening.js:215 |
| `wipe` | none | haze cleared | opening.js:253 |
| `eyes` | none | both eyes opened | opening.js:301 |
| `seal` | none | seal held | opening.js:338 |
| `door` | `door`, `hit` (guess was right) | a door chosen | asking.js:53 |
| `shadow` | `door`, `shadow` | a card chosen | asking.js:78 |
| `tell` | `words` (a count) | on "Give it to me", before the checks | asking.js:107 |
| `restate` | `source` (`model`/`template`/`local`), `attempt` | each time a restatement is shown | asking.js:164 |
| `confirm` | `attempt`, `edited` | the matter sealed | asking.js:205 |
| `decline` | `where: 'phone'` | turned away by the **phone's** check only | main.js:21 |
| `crisis` | `where: 'phone'` | the phone's check only (stored untied) | main.js:104 |
| `paywall` | `choice` (`gift`/`later`) | each choice on the next-lamp screen | paywall.js:45 |
| `plan` | `route`, `act` (or `'none'`), `occasion` | after the plan rows, before the tap | asking.js:281 |
| `between` | `given` | their-star choice | asking.js:326 |
| `turn` (handoff) | none | the ring swiped | reading.js:74 |
| `reading` (handoff) | `source`, `grade`, `lot` | reading composed | reading.js:39 |

No event is fired for the invitation door, for showing the notice, or for her answer to it (the answer itself is stored by `/api/consent`).

### 2.6 The phone's store: localStorage `stillburn.v1` (api.js:58–71)

- One JSON object.
  - `local.get()` parses it; bad JSON or a missing key gives `{}`.
  - `local.set(patch)` shallow-merges the patch and writes the whole object back.
  - `local.clear()` removes the key.
- Nothing in it is ever sent to the server.
- These are **all** the fields read or written anywhere in `web/js`:

| field | type | meaning | written by | read by |
| :--- | :--- | :--- | :--- | :--- |
| `chart` | `{ birth: 'YYYY-MM-DD', natal: 0–26, guardian: 'acala'\|… }` | her birth date and what it decides | main.js:86, right after `birth()` | main.js:77 (skip the warm-up and birth); lamp.js:61, 92, 166, 234 (nights, mark, vow seal, sanctuary seal). `birth` itself is never read back. |
| `warm` | `{ bucket: 'flash'\|'short'\|'even'\|'deep'\|'long', ms: int, object: 'lamp'\|'key'\|'thread'\|'paper', first: same set, switched: bool }` | the warm-up result | main.js:83, right after `take()`, **before** the warm close and the birth night | main.js:77. `inviteGuardian` uses `bucket` for the callback line. `turnAndRead` uses `object` for the remedy and "foretold" (reading.js:25, 37, 141). `firstLamp` uses `object === 'lamp'` (lamp.js:45). `ms`, `first` and `switched` are stored but never read. |
| `invited` | `true` | the guardian has been invited (seal pressed) | main.js:92 | main.js:77, 90 |
| `lamp` | `null` or `{ id: string\|null, night: 1–7, lastDay: 'YYYY-MM-DD', lastAt: epoch ms, reading: {…}, vow?: 'yes'\|'no' }` | the lamp burning now. `reading` is the composed reading (reading.js:122–148) plus `plan`, `matter` and `mark {label, day}`: her confirmed line, lot, block, verdict, remedy, when, between kinds and so on, **never her told text** | lamp.js:42 (first lamp), 154 (vow), 263 (null when it closes), 369 (tend) | main.js:73–75 (boot: tend it first); keeping.js:103 (the erase warning); lamp.js:49 (resting right after the first lamp) and the nightly code |
| `past` | `[{ day: 'YYYY-MM-DD', outcome: 'returned'\|'tied' }]` | lamps closed: only the day and how it ended | lamp.js:263 | lamp.js:41 (is this her first lamp ever), 262 |

**Never stored anywhere:** her told text, the probe and its answer, their birthday, and the words given to the lamp at night.

**Order of writes in the front half:** `warm` after the object, `chart` after the birth night, `invited` after the seal. The rest are written in the back half.

### 2.7 URL parameters

- **`?i=CODE`**: the invitation. It is used only when there is no session (S2), then removed from the address bar and history (main.js:71).
- **`?reset`** (any value): `local.clear()` before anything else (main.js:62).
  - It clears **only the phone's store**. The cookie and the server's account stay: the wallet with the free lamp already used, the consent answer, a lit lamp, the profile.
  - So with an existing account, `?reset` replays the warm-up and the invite. Then the doors show the paywall note, `lampFor` shows the paywall, and `/api/lamp` answers 409 `lit` if the earlier lamp is still lit, which leaves the new lamp on the phone only.
  - For a truly fresh start, also drop the cookie, or use "Erase everything".
  - Removed from the URL at main.js:71.
- **`?fast`**: `FAST` (ui.js:7).
  - **Changes:**
    - Every W() is ×0.12, and so are hint delays.
    - Every `hold()` completes on press.
    - It is kept in the URL by main.js:71 and by the reload after Erase everything (keeping.js:125), which also waits 400 ms instead of 1800.
  - **Unchanged:**
    - CSS.
    - The breath: a real hold, still measured, so a quick tap gives `flash`.
    - The haze: it must still be wiped.
    - Dissolve and flare times.
    - `tap()`'s 350 ms arming.
  - **Side effects:** the reading's model budget after the sky becomes 1.92 s and the minimum Listening time 216 ms, so with a model on, `?fast` walks nearly always get the prewritten reading.

---

## 3. The flow, step by step

**Run order for a new person with the model on:** GATE → ARRIVAL → BREATH → TAKE → WARM → BIRTH → INVITE (wipe, eyes, name and words, seal) → DOORS → SHADOWS → NOTICE (once) → TELL → LISTEN → [PROBE → LISTEN] → IS-THIS → [Not quite → LISTEN → IS-THIS → Not quite → YOUR-WAY] → SEALED → [PAYWALL] → PLAN → [THEIRS] → handoff to the sky and the reading.

**A returning person** with a chart and no lamp goes straight to DOORS. **With a lamp**, `nightly()` runs first (S4).

### S1 · Boot (main.js:60–65)

- `params = new URLSearchParams(location.search)`.
- `?reset` → `local.clear()`.
- `startDust()`.
- `me = await api.me().catch(() => null)`.
- **On screen:** only the background, grain and dust. `#stage` stays empty until the first screen.
- **Branches:** `me` null (no session, or offline) → S2. Otherwise → S3, never showing the door.

### S2 · GATE: `gate(code)` (opening.js:18–47). Only without a session.

- **Auto path:** with `code` (from `?i=`), `api.session(code)`, no screen. Success → S3. Failure → the door, below.
- **On screen** (`screen()`, centred). The input and button are appended visible:
  1. `div.meta` "Stillburn" *(literal, opening.js:23)*.
  2. `say(GATE.line)`, default voice: "This door opens by invitation." (1 sentence, W860).
  3. `input.code`:
     - Placeholder and `aria-label`: `GATE.placeholder` "Invitation".
     - `autocomplete=off`, `autocapitalize=characters`, `spellcheck=false`, `maxlength=12`.
     - Pre-filled with the failed code, if any.
     - Style: 12em wide, transparent, bottom hairline, mono 20px, .3em tracking, centred, shown uppercase.
  4. `div.note`, a single space: the message line.
  5. `button.btn` `GATE.enter` "Enter".
- **Interaction:** the listeners are attached only after the line is done (W860); earlier clicks do nothing. The button click and the Enter key in the input both run `go()`:
  1. Disable the button.
  2. `api.session(input.value)`.
  3. Success resolves.
  4. Failure sets the message to `GATE.busy` "Too many tries. Wait a little, then try again." on 429, else `GATE.wrong` "That one doesn't open it." (offline too), and re-enables the button.
  - There is no format check on the phone; the server normalises (2.3).
- **API:** `POST /api/session`. **Events:** none from the phone; the server logs `join`.
- **Odd:** Enter ignores the disabled button (double submit possible); offline reads as a wrong code.

### S3 · After the door (main.js:68–73)

- `me = await api.me()`, uncaught.
  - A network failure throws, and the page ends at ERR (S25).
  - An HTTP error returns null without throwing, and boot carries on; `me` is not used again in `boot()`. This happens if the cookie did not stick, for example a `Secure` cookie over plain http, or a blocked cookie.
  - In that case every later call answers 401, and the whole run is silently local: no notice, no model, no paywall note, and the lamp is kept on the phone only.
- `history.replaceState` keeps only `?fast` (2.3 step 6).
- `saved = local.get()`.

### S4 · A lamp still burning (main.js:73–75): `nightly(saved.lamp)` (lamp.js:80; back half)

The days below are "civil" dates, where the day starts at 04:00 local (rules.js:41 `civilOf`).

The checks run in this order (lamp.js:84–102):

1. **`lastDay` missing, or not before today's civil date:** `resting(lamp)`. The resting screen's promise **never resolves** (lamp.js:67), so the page stays there until a reload.
2. **Night ≥ 7, vow `yes`:** `returnVow`, then `shop`. It resolves after "Bring something", or after "Not now" → `sanctuary` → "Bring something".
3. **Night ≥ 7, vow `no`:** `letGo` closes the lamp as tied and archives it. It resolves at once, with no screen.
4. **Otherwise, a later night:** the night's ritual (nights 2–6), or the seventh night's question if night 7 was reached without an answer yet. It then ends on `resting`, which never resolves.

**When `nightly` resolves**, boot continues at main.js:77. A lamp exists only after a reading, so the chart and `invited` are already set and the flow goes straight to S11 (doors).

**iOS:** the web relies on a reload to notice a new night. The app must re-run this decision when it comes to the foreground.

### S5 · ARRIVAL: `arrival()` (opening.js:51–64). Only when there is no `chart`.

- **Clock:** `now = new Date()`; `weekday = now.getDay()`, the **calendar** weekday (not the civil one).
- **On screen** (`screen()`, centred):
  1. `div.meta.fade` from `arrivalMeta` (copy.js:84–87): "`<Weekday>` · `<h:mm AM/PM>` · `<moon phase>`", for example "Thursday · 11:42 PM · New moon". The time comes from `toLocaleTimeString('en-US', {hour:'numeric', minute:'2-digit'})`; the phase from `moonPhase(now)` (Appendix D).
  2. `say(arrivalLine(...))`, default voice, stagger 1000. The line depends on the civil holiday, the full moon, the weekday and the hour (copy.js:67–82; decision table in Appendix D.1). 1 or 2 sentences.
- **Timeline:** screen; W700 → the meta fades in (1.1 s); W1200 → the line (W860 or W1860); then `tap(el)` with "Tap to go on" after W2400.
- **Interaction:** a tap anywhere.
- **Event:** `arrive {hour}` **after** the tap (opening.js:63).
- **Odd:** the holiday check uses the civil date and the weekday uses the calendar date. The solstice is fixed to December 21 (northern hemisphere only) and the "gathering" days are December 24, 25, 31 and US Thanksgiving.

### S6 · BREATH: `breath()` (opening.js:68–120)

- **On screen** (`screen()`, centred):
  1. `say(BREATH_PROMPT, 'voice small')`: "Rest your thumb on the light. Breathe in until you're full, then let go." (2 sentences, W1860).
  2. `div.orb-hit`, appended visible: `role=button`, `aria-label` "The light" *(literal, opening.js:73)*, 190×190, round, `touch-action:none`. It contains `div.halo` and `div.orb.idle` (pulsing).
- After the prompt is done: hint "Press and hold the light" *(literal, opening.js:76)* after W5000. The orb's listeners are attached only then, so a press during the prompt does nothing.
- **Interaction:** a single press-and-release, measured in real time.
  - **pointerdown:**
    - `preventDefault`, capture the pointer, clear the hint for good.
    - The orb drops `idle`; the prompt gets `.dim` (opacity .28 over .6 s).
    - Start a requestAnimationFrame loop. With t in seconds since the press:
      - orb `--s = 1 + 3.4·(1 − e^(−t/3.4))`
      - halo `--h = 0.18 + 0.82·(1 − e^(−t/2.8))`
      - halo `--ho = min(0.8, t/2)`
  - **pointerup or pointercancel:** `held` = ms since the press, resolve.
  - There is no minimum: a stray tap gives `flash`, and there is no retry.
  - The listeners are never removed. Pressing the orb again while the bucket line shows starts the growth again, and the orb stays at whatever size it reached. The result is not affected. A pointerup on the orb also counts as the tap that follows.
- **Then:**
  1. The orb settles to scale 1.5 (1.6 s cubic-bezier(.2,.8,.2,1)); the halo fades out (1.4 s).
  2. `vanish(prompt, 500)`.
  3. `breathOf(held)` buckets the time: <1000 `flash`, <3000 `short`, <6000 `even`, <10000 `deep`, otherwise `long`. Lines are in Appendix A.3.
  4. **Event** `breath {bucket}`.
  5. `say(bucket.line, default voice, before the orb)`: 2 or 3 sentences, W1860 or W2860.
  6. `tap(el)`.
- **Returns** `{ ms: Math.round(held), bucket }`.
- **Under FAST:** unchanged; she really holds.

### S7 · TAKE: `take()` (opening.js:124–168), then main.js:82–83

- **On screen** (`screen()`, centred):
  1. `say(TAKE_PROMPT)`, default voice: "Take one." (W860).
  2. `div.objects.fade`: a 2×2 grid (gap 22 × 46) of four `button.obj` in the order lamp, key, thread, paper.
     - Each has `aria-label` = `OBJECTS[k].name`, its SVG inside, and a bob animation (6 s; delays 0, −1.7, −3.4, −5.1 s; off under reduced motion).
     - Style: 98×98, round; SVG 62×62.
  3. `div.meta` with a single space: the label line.
  4. `button.btn.fade` "Take it" *(literal, opening.js:135)*.
- **Timeline:** after the prompt is done, the grid fades in (1.1 s), and `t0` = now.
- **Interaction:**
  - **Tapping an object:**
    - The first tap records `first` and `firstMs` (real ms since `t0`).
    - That object becomes `.lifted`: its SVG rises 10 px and scales 1.18 with a stronger glow. The grid gets `.has-lift`, which puts the others at opacity .3.
    - The label shows its name ("The lamp", "The key", "The red thread", "The folded paper").
    - "Take it" fades in.
  - **Switching** is allowed: tap another object.
  - **"Take it"** resolves `{ object: lifted, first, ms: round(firstMs), switched: first !== lifted }`. Before anything is lifted it is invisible but clickable, and does nothing.
- **Then:**
  1. The grid gets `.taken`: the others go to opacity 0 and stop taking taps.
  2. `vanish(keep, 300)`, then `vanish(prompt, 300)`, one after the other.
  3. The label is cleared. The kept object's click listener is never removed, so a tap on it during the line puts its name back in the label (a small glitch).
  4. **Event** `take {object, switched}`.
  5. `say(OBJECTS[object].line + (extra ? ' ' + extra : ''), 'voice small', stagger 1300)`, where `extra = hesitationLine({ms, first, taken})` (copy.js:123–128):
     - switched: "You reached for `<first's noun>` first. Remember that."
     - else under 1500 ms: "No hesitation. You already know what you came with."
     - else over 6000 ms: "You took your time. You weigh everything, sometimes until it weighs on you."
     - else nothing.
  6. `tap(el)`.
- **Local state:** main.js:82–83 writes `warm = { bucket, ms, object, first, switched }`.

### S8 · WARM CLOSE: `warmClose()` (opening.js:170–175)

- **On screen:** `say(WARM_CLOSE, default voice, stagger 1400)`: "I see you. Now see who's been watching." (2 sentences, W2260).
- **Then:** `tap(el)`.

### S9 · BIRTH NIGHT: `birth()` (opening.js:179–230), then main.js:85–87

- **On screen** (`screen()`, centred):
  1. `say(INVITE.birth, 'voice small')`: "Every guardian knows its own by the night they were born. Tell it yours." (2 sentences, W1860).
  2. `div.datebox.fade` with three `select`s. Each starts with a disabled, selected placeholder option, its `aria-label` is that placeholder, and it shows faint (class `unset`) until chosen.
     - **Month** *(literal)*: January … December, values 1–12, width 8.2em.
     - **Day** *(literal)*: 1–31, width 3.6em.
     - **Year** *(literal)*: from (current year − 18) down to 1930, newest first, width 4.8em.
     - Style: mono 16px, bottom border.
  3. `div.note.fade` `INVITE.birthNote`: "It stays on this phone."
  4. `button.btn.fade` `INVITE.give` "Give it", disabled.
- **Timeline:** after the line is done, all three fade in.
- **Validation:** on each change, "Give it" is enabled only when all three are set and the date exists (`Date.UTC(y, m−1, d)` keeps month m; so no February 30).
  - **18+ is checked by year only** (opening.js:190; the gap is known, doc 11 §8): someone born late in (current year − 18) can be 17.
- **On "Give it":**
  1. `date = {y, m, d}`; `chart = chartOf(date)` gives `{ natal, guardian }` (Appendix D.3). The zodiac animal is never shown or stored.
  2. **Event** `birth`.
  3. `div.date-big` "`<Month> <d> <yyyy>`" (for example "May 17 1990"; mono 22px, .2em tracking, uppercase) replaces the date box.
  4. `vanish(note, 300)`, `vanish(give, 300)` and `vanish(line, 500)` together (W500).
  5. W700.
  6. `dissolveToPoint(bigDate, p)`, where p is the screen's centre raised by 16% of its height (where the guardian will appear). Raw, about 2.2 to 2.5 s.
  7. `flare(p, r 36)`; remove the big date; W900.
- **Returns** `{ birth: 'YYYY-MM-DD', natal, guardian }`.
- **Local state:** main.js:86 writes `chart`.
- **API:** main.js:87 sends `POST /api/profile {mansion: natal, guardian}`, fire-and-forget. **The birth date never leaves the phone.** Her star's name is not shown here; she first sees it on the sky, in the back half.

### S10 · INVITING THE GUARDIAN: `inviteGuardian(chart, warm)` (opening.js:234–340), then main.js:90–93

It runs when `invited` is not set, including after leaving halfway: then it starts again from the haze. `g = GUARDIANS[chart.guardian]` (Appendix A.2).

- **Screen** `screen('plate-screen')`, top-aligned, gap 18:
  - `div.slot`: min-height 7.4em, content bottom-aligned; the lines appear here.
  - `div.plate`:
    - Size min(70vw, 330px), or min(62vw, 270px) on screens under 700 px tall (app.css:416); aspect 896/1200, radius 2.
    - Inside, `div.plate-in` holds `img` `/assets/plates/<guardian>.jpg` (alt empty, not draggable; from `ios/.../Resources/Plates/`). It is dimmed with `grayscale(.6) brightness(.38) contrast(.92)`.
    - Over it, `canvas.haze` with `aria-label="Haze"` *(literal)*.
- **Before anything else:** `await img.decode()`; errors are ignored.

**S10a · The haze (opening.js:246–253)**

1. `say(slot, INVITE.wipe, 'voice small')`: "It has waited a long time." (W860).
2. Hint `INVITE.wipeHint` "Wipe away the haze" after W1600.
3. `haze(cover, .55)` (fx.js:249–331):
   - **The fill:** rgba(205,207,205,.93), plus 140 random light or dark blotches (radius 10–70).
   - **The brush:** radius max(26 px, 10% of the plate width).
   - **Wiping:** pointer moves erase along the path with `destination-out` radial strokes, spaced at 35% of the brush.
   - **Checking:** every 6th move, and on pointerup, the canvas is shrunk to 24×32 and the share of pixels with alpha < 90 is counted.
   - **Done:** at 55% or more, the listeners are removed and the canvas fades to opacity 0 (CSS 1 s); it resolves **raw 900 ms** later.
4. Clear the hint, remove the canvas.
5. **Event** `wipe`.

Not skipped under `?fast`; there is no accessible alternative.

**S10b · The eyes (opening.js:255–308)**

1. `vanish(line, 400)`.
2. **Zoom in:** `face` = the midpoint of the two eye points (percent of the plate). `.plate-in` scales ×2.8 about `face`, `.closeup` (CSS 1.5 s, cubic-bezier(.4,0,.2,1)). The frame stays put.
3. `say(slot, INVITE.eyes, 'voice small')`: "An image is only wood until its eyes are opened." Wait for both the line and W1500.
4. Hint `INVITE.eyesHint` "Touch its eyes" after W1400.
5. **Two `div.eye` targets**, each `role=button`, `aria-label="Eye"` *(literal)*.
   - Placed at `left = face.x + (x − face.x)·2.8 %` and `top = face.y + (y − face.y)·2.8 %`.
   - 30×30, centred, `pointer-events:none`.
   - Inside, a 13 px ring at pearl .6 that pulses (1.9 s).
6. **Opening:** a pointerdown anywhere on the plate opens the **nearest unopened eye within 64 px**, so the two never compete for one finger. A click on an eye element also opens it; that path is for assistive tech.
   - An opened eye becomes an 8 px cinnabar dot with a red glow, plus a `flare` r18 #FF8E7E (800 ms).
   - When both are open, the eyes step resolves.
7. Clear the hint. **Event** `eyes`.
8. W600 → `.awake`: the image filter clears over 2.4 s, with a warm glow round the plate (2 s). Both eyes `.glint`: scale to 2.2 with a white glow, then to .4 and gone (1.6 s).
9. W2000 → the eyes are removed and the zoom goes back (1.5 s); W1500.

**S10c · The name and its first words (opening.js:310–322)**

1. `vanish(line, 400)`.
2. **The name:** `div.fade` in the slot with `h1.title` `g.name` (serif 500, clamp(36px, 10vw, 46px)) and `div.deva` `g.deva` (Noto Serif Devanagari 15px, pearl-dim). W60 → fade in; W1800.
3. **The plate shrinks:** `.small`, to min(42vw, 190px) over 1.2 s; W900.
4. **The words:** `say(el, `${INVITE.watching} ${callback} ${g.own}`, 'voice small', stagger 1500)`, appended under the plate.
   - `INVITE.watching` is "It was me, watching."
   - `callback` is `BREATH[bucket].callback`, or the `short` one if the bucket is missing.
   - Example: "It was me, watching. Your breath has been short for days. I don't move. Whatever comes at you comes through me first."
   - 3 or 4 sentences: W3860 to W5360.
5. `tap(el)`.

**S10d · The seal (opening.js:324–339)**

1. `vanish(plate)`, `vanish(words)` and `vanish(name)`, 600 each, together.
2. The slot's min-height goes to 0 and the screen centres its content.
3. `say(el, INVITE.seal, 'voice small')`: "Press here, and I'll stand at your door from tonight." The large `seal(g.bija)` (134 px, `role=button`, `aria-label` "Seal") is appended visible right after it.
4. After the line: hint `INVITE.sealHint` "Press and hold" after W1200. It is a **plain hint**: it stays visible while she holds, unlike the other holds.
5. `hold(seal, { ms: 900, onProgress: seal.setProgress })`: the progress ring draws round. Letting go early resets it.
6. Clear the hint. `.stamped` (the stamp keyframe; the disc fills and the syllable turns paper-coloured) and `flare` r70 #C8372D (900 ms).
7. **Event** `seal`. W1800.

**Local state:** main.js:92 writes `invited: true`.

### S11 · The asking loop (main.js:95–106) and `askAndRead(chart, warm || {})` (main.js:26–58)

```
for (;;) {
  out = await askAndRead(chart, warm || {})
  again   → continue                       (turned away: back to the doors)
  rested  → await sanctuary(); continue    (no lamp: "Not now" at lampFor; in the app also a 402 at the lamp,
                                            set down at the next lamp: paywall-402)
  crisis  → if (out.local) event('crisis', {where:'phone'}); await crisis(); continue
  else    → break                          (unreachable: firstLamp ends on resting, which never resolves; in the app
                                            it also returns, false, after a 402 set down, and askAndRead returns rested)
}
```

`askAndRead` runs these steps in order:

1. `lampsLeft` (S12)
2. `doors` (S13)
3. `shadows` (S14)
4. `beforeTelling` (S15)
5. `tell` (S16); its crisis or decline returns
6. `confirm` (S17); its crisis or decline returns
7. `lampFor` (S20); false returns `{rested: true}`
8. `sealed = civilOf(now)` (S21)
9. `planAhead` (S22)
10. `theirStar` if the route is `between` (S23)
11. `turnAndRead` (S24); its crisis or decline returns
12. back half: `clearing`, the mark, `firstLamp` (in the app, `firstLamp` false returns `{rested: true}`: paywall-402)

`turnAway(out)` (main.js:20–24) sends `decline {where:'phone'}` only when `out.local` is set, awaits `declined(out.decline)` (S18), and returns `{again: true}`.

### S12 · Lamps left (main.js:27; paywall.js:19–22)

- `left = (await api.me().catch(() => null))?.wallet || null`. This also refreshes the account cache.
- If `left` exists and `left.balance < 1`, the doors get the note `PAYWALL.doors`. A null wallet (server unreachable) shows no note.

### S13 · DOORS: `doors(guessDoor(new Date()), { note })` (asking.js:33–59)

- **The guess** (rules.js:483–495, Appendix D.2): from the civil date, the hour and the holidays. The guessed door is `.lit`.
- **On screen** (`screen()`, centred):
  1. `button.corner` `KEEPING.entry` "Privacy & help", top right: mono 9.5px, at least 44 px tall (keeping.js:14–19; sheet in S13a).
  2. `say(ASK.bring)`, default voice: "Bring me what weighs on you." (W860).
  3. `div.doors.fade` with four `button.door` (`aria-label` = the door name).
     - Each has `span.frame` (a 58×142 px arch: radius 29 29 3 3, hairline border, faint gradient) and `span.label`: Work, Love, Family, Myself, in mono 10px uppercase.
     - The `.lit` door has a warm light rising from its foot at .55 that breathes (3.6 s, down to .3). Under reduced motion the light stays but does not breathe.
  4. Only when no lamp is left: `div.note.plain.fade.doors-note` `PAYWALL.doors`, "A new matter takes a new lamp."
- **Timeline:** after the line is done, the doors and the note fade in.
- **Interaction:** tap a door (`choose`).
  - The chosen door gets `.open` (bright border and glow, full light); the row gets `.chosen` (the others at .12, over .7 s).
  - The other doors stay clickable but do nothing.
- **Then:**
  1. **Event** `door {door, hit: door === guess}`.
  2. `vanish(line, 400)` and `vanish(note, 400)` together.
  3. `say(hit ? ASK.hit : ASK.miss, 'voice small', before the row)`: "I thought so." (W860) or "Not that one, then. That one can wait. This one first." (W2860).
  4. W900.
- **Returns** the door key: `work`, `love`, `family` or `myself`.

#### S13a · The Privacy & help sheet (keeping.js), over the doors

- **Opening.** The corner word opens `div.sheet`:
  - Fixed, z-index 8, background #090a0c, fades in over .4 s.
  - `role=dialog`, `aria-modal`, `aria-label` "Privacy & help", `tabindex=-1`, focused on open; Esc closes.
  - The doors screen under it is left exactly as it was.
- **Views:**
  - **Main** (keeping.js:58–85):
    1. Meta "Privacy & help"; `h1` "What is kept"; `KEEPING.phone`; `KEEPING.server`.
    2. Quiet button "Erase everything".
    3. `h2` "The AI", then one of:
       - the model is off: `KEEPING.aiNone`;
       - she agreed: `KEEPING.aiOn(provider)`, `AI_NOTICE.minors`, and a quiet button "Keep my words here from now on" (`POST /api/consent {version, ai:false, health:false}`, then this view again);
       - otherwise: `KEEPING.aiOff`, `AI_NOTICE.minors`, and a quiet button "Read the notice again" (the notice in quick mode inside the sheet, then this view again).
    4. Legal links.
    5. `h2` "Someone to talk to"; button "Talk to someone tonight" (the help lines, with `KEEPING.helpBody` and "Back").
    6. Quiet button "Close".
  - **Erase** (keeping.js:97–128):
    1. A fresh `/api/me`.
    2. `h1` "Erase everything?", `forgetServer`, `forgetPhone`; `forgetLamp` if a local lamp exists; `forgetBought` if `bought − refunded > 0` and `balance > 0`; `forgetUndo`.
    3. Two buttons:
       - "Keep it" (prominent): back to Main.
       - "Yes, erase it all" (quiet, cinnabar underline): `POST /api/account/delete`, then `local.clear()`, then "It is all erased.", then after 1800 ms (400 under `?fast`) a reload of the bare path. With no cookie left, that lands on the door (S2).
    4. A failure shows `forgetFailed` in a `role=status` line.
- **Effect on the flow.** Answering the notice here updates the cache, so the next `beforeTelling` reflects it.

### S14 · SHADOWS: `shadows(door)` (asking.js:61–85)

- **On screen** (`screen('top')`):
  1. `div.meta` with the door's name ("Work" and so on).
  2. `say(ASK.shadow, 'voice small')`: "There's a shadow on it. Which one?" (W1860).
  3. `div.cards.fade` with four `button.card`, one per shadow label (Appendix A.1). Each is full width, left-aligned, serif 22px, radius 14, with a hairline border.
- **Timeline:** after the line, the cards fade in.
- **Interaction:** tap a card (`choose`).
  - The chosen card gets `.on` (brighter border and glow); the list gets `.chosen` (the others fade to 0 over .6 s and stop taking taps).
- **Then:**
  1. **Event** `shadow {door, shadow}`.
  2. `vanish(question, 400)`.
  3. The other cards are hidden with `display:none`, so the layout jumps.
  4. `say(SHADOW_LINES[door/key])`, default voice, 1 or 2 sentences (Appendix A.1).
  5. `tap(el, { delay: 1600 })`.
- **Returns** the shadow key.

### S15 · NOTICE: `beforeTelling()` (consent.js:23–26) and `notice()` (consent.js:52–82)

- **When:** only if `noticeDue()`, which means `me.ai.on` (the server has a model) **and** `!me.consent.current` (she has not answered this notice version for this provider). The cache is the one refreshed in S12.
- **Returns** `aiAllowed()`, which is `me.ai.on && me.consent.granted`.
- **Shown once:** after she answers (either way) the answer is "current", so the notice does not come back until the notice version (`AI_NOTICE.version` "ai-2026-12-09") or the provider changes.
- **On screen** (`screen('scroll', 'notice')`: scrollable, left-aligned, plain sans 14.5px weight 300). `p` = `me.ai.provider`, or `AI_NOTICE.unset` "[LLM_PROVIDER_NAME]" (a placeholder that must never ship).
  1. `div.meta` `AI_NOTICE.meta` "Before you tell me".
  2. `say(AI_NOTICE.title, 'voice small')`: "What you write next is read by an AI." (W860).
  3. `div.notice-body.fade`, three paragraphs:
     - `AI_NOTICE.what(p)`: "A model from `<p>` reads it. It writes the line that says your matter back to you, and the words in your reading that speak of it directly. It also helps choose which old tools to bring. Everything else here was written beforehand."
     - `AI_NOTICE.who` + `AI_NOTICE.minors`: "It is a model, not a person. Stillburn is for adults. Companion chatbots may not be suitable for some minors."
     - `AI_NOTICE.kept(p)`: "Stillburn passes your words on and keeps none of them. What `<p>` may keep, and for how long, is in the privacy notice."
  4. `div.fade.notice-rest`:
     - Two `button.tick`, each `role=checkbox` `aria-checked=false`, with a round box and text:
       - `AI_NOTICE.ai(p)`: "I agree to my words being sent to `<p>` to write those lines."
       - `AI_NOTICE.health`: "I understand that what I write may say something about my health or how I feel, and I agree to it being used for this alone."
     - Legal links (mono uppercase, open in a new tab): "Privacy notice" → `/privacy.html`, "Health data" → `/health-data.html`, "Terms" → `/terms.html`. In iOS: `<PUBLIC_SITE_URL>/…`.
     - A column of two buttons:
       - `button.btn` "Agree", disabled until both ticks are on.
       - `button.btn.quiet` "Keep my words here".
     - `p.notice-foot`: `AI_NOTICE.keepNote` + `AI_NOTICE.change`, "If you keep them here, nothing you write leaves this phone, and the lines you see are written ones. You can change this at any time under Privacy & help."
- **Timeline:** after the title, the body fades in; W500; the rest fades in.
- **Interaction:** tapping a tick toggles its `aria-checked` and `.on` (cinnabar dot). "Agree" sends true; "Keep my words here" sends false.
- **Then:**
  1. Both buttons are disabled.
  2. `POST /api/consent {version: me.ai.version, ai: yes, health: yes}`: both true, or both false.
  3. If that fails, it resolves false: her words stay local this time, the cache is unchanged, and the notice is due again next matter.
- **Branches into S16:** `ai = true` (the model path) or `ai = false` (the local-words path).
  - The local-words path also covers: the server has no model, `/api/me` failed with an HTTP error (cache null), or she declined.
  - On it, nothing she writes leaves the phone: no `/api/restate` and no `/api/reading`.
- **Events:** none.

### S16 · TELL: `tell(door, shadow, { ai })` (asking.js:88–112)

- **On screen** (`screen('top')`):
  1. `div.anchor`: the shadow's card label (serif italic 19px, pearl-dim), for example "One above you".
  2. `say(ASK.tell, 'voice small')`: "Tell me. However it comes out." (W1860).
  3. `textarea.tell`, appended visible:
     - `rows=4`, `maxlength=600`, `aria-label` "Tell it" *(literal)*, `autocapitalize=sentences`.
     - Full width, min-height 150, serif 23px/1.38, bottom hairline, cinnabar caret.
     - Pre-filled with the **starter** `STARTERS[door/shadow]` plus one space, for example "The one above me " (Appendix A.1).
  4. The note under it:
     - With `ai`: `div.note.plain` `ASK.tellNote`, "An AI model reads this, not a person. No names needed, and Stillburn keeps none of it." It is a disclosure, so it is not faint.
     - Without: `div.note` `ASK.tellNoteLocal`, "No names needed. It stays on this phone."
  5. `button.btn` `ASK.give` "Give it to me", disabled.
- **Timeline:** after the line, the textarea is focused with the caret at the end.
  - The focus comes from a timer, not a tap, so iOS Safari does not raise the keyboard; she taps the field.
  - In the app, set the focus after the line so the keyboard does come up.
- **Validation:** `words(s)` = the number of whitespace-separated tokens in the trimmed text. `need = words(starter) + 2`. On every input, the button is disabled while `words(value) < need`.
  - She may delete the starter; only the count matters.
  - `need` ranges from 4 to 10 (Appendix A.1).
  - The input listener is attached only after the line. If she types enough before the line ends, the button stays disabled until her next keystroke.
- **On "Give it to me":**
  1. `text = value.trim()`.
  2. **Event** `tell {words}`.
  3. `flagsCrisis(text)` → `{crisis: true, local: true}` → S19.
  4. `declineOf(text)` → `{decline: kind, local: true}` → S18. The kinds are `health`, `legal`, `pregnancy`, `bets`, `finding`, `harm`.
  5. Otherwise `{text}` → S17.
- **Port note:** `safety.js` and `bounds.js` are shared word and regex lists; port them exactly and reuse `server/test/safety.test.js`, `bounds.test.js` and `server/eval/cases` as test vectors.

### S17 · CONFIRM: `confirm({door, shadow, text, guardian, ai})` (asking.js:125–188)

**State:** `rejected = []`, `probe = null`, `attempt = 0`, `matter = null` (the server's matter id), `plan = PLAIN_PLAN = {route:'knot', act:null, occasion:false, occasionInDays:null}`, and `today = dayKey(civilOf(now))`, her civil night computed once.

**Each pass:**

1. `attempt++`.
2. **LISTEN** (S17a).
3. Apply the answer:
   1. `r.matter` sets the matter id.
   2. `r.crisis` → `{crisis: true}` → S19 (not local: the server already counted it).
   3. `r.decline` → `{decline}` → S18 (not local).
   4. `plan = planFrom(r) || plan` (asking.js:20–30). It needs `r.route` in knot, when or between.
      - `act` is kept only for `when` and only if it is one of speak, leave, mend, finish, begin; a `when` with no valid act becomes `knot`.
      - `occasionInDays` is kept only if `occasion === true` and it is an integer 0–30.
      - A prewritten answer that never reached the model (no consent, the matter's share used up, the cap reached, or the model call failed) has no route, so the earlier plan stays. A prewritten line that replaced a faulty model line does carry the model's plan.
4. If `r.needMore && r.probe` → **PROBE** (S17b), then the next pass.
5. Otherwise **IS-THIS** (S17c).

**S17a · LISTEN: `listening()` (asking.js:114–118), then the request (asking.js:136–143)**

- **On screen** (`screen()`, centred): `div.meta` `ASK.listening` "Listening" and an idle orb in a `div.orb-hit` (decorative, no role).
- **Request.** The default answer is `{ line: RESTATE_FALLBACK[shadow's block], source: ai ? 'template' : 'local' }`. With `ai` only, the phone sends:

  ```
  POST /api/restate {
    door, shadow, text,
    probe,      // null, or {question, answer}
    rejected,   // lines she called "Not quite"
    matter,     // null on the first pass, then the server's id
    today,      // her civil night, "YYYY-MM-DD"
  }
  ```

  Any error keeps the default.
- **Minimum time:** W(max(0, 1800 − elapsed)), so at least 1.8 s on screen, counted from the moment the screen is mounted.
- **No client timeout.** The server's model timeout is 15 s by default and its request timeout 30 s.
- **Server behaviour** (app.js:303–342; oracle.js:131–167):
  1. **Input bounds** (app.js:79, 305–318). `text` is trimmed and must be 2 to 800 characters; `probe.question` and `probe.answer` at most 160 each. Anything outside these, or an unknown door/shadow pair, is 400 `input`. A rejected line over 300 characters is silently dropped, and only the first 3 are kept. `today` is used only if it is within one day of the server's UTC date; otherwise the server's date is used.
  2. **Matter.** The `matter` id is reused if it belongs to her, otherwise a new one is made.
  3. **Crisis.** A crisis word in her text or her probe answer gives `{crisis: true, matter}`.
  4. **Decline.** A decline in either gives `{decline, matter}`.
  5. **Limits** (app.js:152–165). Every call that gets this far counts against 40 a day per person (UTC day; then 429 `limit`). Only one model job runs per person at a time (otherwise 429 `busy`). The phone treats both as an error, which means the prewritten line.
  6. **The model** is used only when all three hold: she agreed to the current notice, the matter has used fewer than 3 restatements (`MATTER_LIMITS`, app.js:38), and the server-wide daily cap on model calls is not reached. Otherwise the prewritten line comes back with `source:'template'` and no plan.
  7. **Probe.** At most one per matter, only on the first pass (no probe answered yet and nothing rejected). It must be a question of at most 14 words ending in "?" with exactly 3 options of at most 6 words each (oracle.js:290–299). Otherwise the server goes on to the line.
  8. **Line check.** The line must be 5 to 30 words and pass the fault checks. A line equal to one she already rejected also fails. A failed line is replaced by the prewritten one, keeping the model's plan, with `source:'template'`. So her next "Not quite" goes straight to YOUR-WAY.
  9. Shapes are in Appendix C.

**S17b · PROBE (asking.js:149–161)**

- **On screen** (`screen('top')`):
  - `say(r.probe.question, 'voice small')`: the model's question.
  - `div.stack.fade`: three `button.btn` with the model's options (each at most six words), then `button.btn.quiet` `ASK.none` "None of these".
- **Timeline:** the stack fades in after the question.
- **Interaction:** `choose`. The answer is the option's text, or the literal "None of these".
- **Then:** `probe = {question, answer}` and the next pass (LISTEN again). There are no events here.

**S17c · IS-THIS (asking.js:164–176)**

1. **Event** `restate {source, attempt}`.
2. **On screen** (`screen('top')`):
   - `div.meta` `ASK.isThis` "Is this the matter?"
   - `say(r.line, { cls: 'matter', stagger: 0 })`: the line in the serif roman style, all at once (W860).
   - `div.row.fade` with `button.btn` `ASK.yes` "This is it" and `button.btn.quiet` `ASK.no` "Not quite"; it fades in after the line.
3. **"This is it"** → SEALED (S17e) with `{attempt, edited: false}` → returns `{line, plan, matter}`.
4. **"Not quite":** `rejected.push(line)`. Then:
   - this is the second miss, **or** the line was not from the model (`template` or `local`) → **YOUR-WAY** (S17d);
   - otherwise → the next pass, a new LISTEN with the rejected lines sent.
   - So with prewritten lines, one "Not quite" goes straight to "say it your way".

**S17d · YOUR-WAY: `sayItYourWay(line)` (asking.js:190–201)**

- **On screen** (`screen('top')`):
  - `say(ASK.yourWay, 'voice small')`: "Then say it your way." (W860).
  - `textarea.tell`: `rows=3`, `maxlength=240`, `aria-label` "The matter" *(literal)*, pre-filled with the rejected line.
  - `button.btn` `ASK.yes` "This is it", **enabled from the start**.
- **Interaction:** no focus is set. After the line is done, every input disables the button while the trimmed text has fewer than 4 words. On click: trim, then collapse runs of whitespace to single spaces.
- **Then:** the local checks run on her own words.
  - `flagsCrisis` → `{crisis: true, local: true}` → S19.
  - `declineOf` → `{decline, local: true}` → S18.
  - Otherwise SEALED with `{attempt, edited: true}`. "Edited" is true even if she changed nothing.

**S17e · SEALED: `sealMatter(line, guardian, info)` (asking.js:204–219)**

1. **Event** `confirm {attempt, edited}`.
2. **On screen** (`screen()`, centred): `div.meta` "The matter" *(literal, asking.js:207)*, then `p.matter` with the line (appended visible), then a small `seal(bija)` (64 px).
3. W900 → `.stamped` plus `flare` r40 #C8372D (800 ms).
4. `say(ASK.sealed, 'voice small')`: "Then this is the matter." (W860). W700.
5. **Returns** `{line}`. `confirm` adds `{plan, matter}`.

From here, **the line is the lamp's name**. Her told text is kept only in memory, for `/api/reading`.

### S18 · DECLINED: `declined(kind)` via `turnAway` (asking.js:222–233; main.js:20–24)

- **Reached from:** TELL or YOUR-WAY (local), the server's restatement, or the reading (back half).
- **On screen** (`screen()`, centred):
  1. `div.meta` `DECLINE.meta` "Not this one".
  2. `say(DECLINE[kind] || DECLINE.health, 'voice small')`, the line for the kind (copy.js:202–213), 1 or 2 sentences:
     - health: "This one belongs to a doctor, and to the people beside you. The stars don't reach it."
     - legal: "This one belongs to a lawyer. The stars don't sit in courtrooms."
     - pregnancy: "This one belongs to a doctor, and to whoever stands beside you through it. The stars don't reach it."
     - bets: "The stars don't pick numbers, and I won't guess with what's yours."
     - finding: "The stars don't say where anyone is, or who. If someone is missing, the police can look; I can't."
     - harm: "I won't help bring harm to anyone, not even to someone who hurt you."
  3. W900.
  4. `say(DECLINE.after, 'voice small')`: "Nothing has been used up. Bring me something else that weighs on you." (W1860).
  5. `button.btn` `DECLINE.again` "Bring something else", appended visible after the line.
- **Interaction:** that button.
- **Then:** `{again: true}` → back to S12 and the doors.
- Nothing is cast, lit or sold, and no lamp is used. A lamp gifted at the paywall stays in the wallet.
- **Event:** `decline {where:'phone'}`, only when local.

### S19 · HELP: `crisis()` via the loop (help.js:26–32; main.js:102–105)

- **Reached from:** TELL or YOUR-WAY (local), the server's restatement, or the reading.
- **On screen** (`screen('top', 'help')`, left-aligned): `helpLines(el)` (help.js:15–23), then the back button.
  1. `h1` `CRISIS.title`: "You don't have to carry this alone tonight." (serif 31px).
  2. `p` `CRISIS.body`: "What you wrote sounds heavier than a lamp can hold. Please reach someone now. They are there all night."
  3. For each line of the country (Appendix A.5; the country comes from `countryOf()`, Appendix D.4):
     - an `a` styled as a bordered row (radius 12, padding 16×18), with the text and the service name in a mono span on the right;
     - `tel:` and `sms:` links stay in place; `https:` links open a new tab.
  4. If the country has an emergency number:
     - `p` `CRISIS.danger`, "If you are in danger right now:";
     - a row "Call `<n>`" (several numbers joined with " or ", for example "Call 112 or 999"), with the span `CRISIS.emergencyName` "Emergency", linked to `tel:<first number>`.
     - Otherwise `p` `CRISIS.dangerElsewhere`: "If you are in danger right now, call your local emergency number."
  5. `a.more` `CRISIS.everywhere`: "Lines in other countries" → `/crisis.html` (public page, new tab).
  6. `button.btn.quiet` `CRISIS.back`: "I'm safe. Take me back."
- **Interaction:** the back button → the loop → S12, the doors. The matter is dropped.
- **Event:** `crisis {where:'phone'}`, sent before the screen and only when local.

### S20 · PAYWALL: `lampFor()` (paywall.js:29–52). Only when no lamp is left.

- **Check:** `w = (await api.me().catch(() => null))?.wallet`.
  - No wallet (server unreachable) or `w.balance >= 1` → true → S21, with **no screen**.
  - The free lamp is the first one: `balance = 1 free + bought − refunded + given − used`.
- **On screen** (`screen()`, centred):
  1. `div.meta` `PAYWALL.meta`: "The next lamp".
  2. `say(PAYWALL.line, 'voice small')`, awaited before anything else is added: "Each matter has its own lamp and its own seven nights. This one needs a new lamp." (W1860).
  3. Then, all `.fade` and shown after W60:
     - `div.packs`: two `div.pack` cards from `VOW.packs` (equal width up to 150 px, hairline, radius 10):
       - "One lamp" / "One matter, seven nights"
       - "Three lamps" / "The next three matters"
       - No prices: in the app they come from the App Store.
     - `div.note`: with `w.gift` (the server's preview switch), `VOW.preview` "Purchases come with the app. In this preview, the next lamp is on the house."; otherwise `PAYWALL.previewOff` "Purchases come with the app."
     - `div.row`: `button.btn` `PAYWALL.light` "Light it" (**only when `w.gift`**) and `button.btn.quiet` `VOW.later` "Not now".
- **Loop:**
  1. `choose`, then **event** `paywall {choice}`.
  2. `later` → false → `{rested: true}` → SANCTUARY (S20a). The confirmed matter is **dropped**: she must tell it again (doc 11 §8).
  3. `gift`:
     1. Disable "Light it".
     2. `POST /api/lamp/gift`.
     3. If `wallet.balance >= 1` → true → S21.
     4. Otherwise re-enable it silently (no message) and loop.
- **Without the preview switch** only "Not now" exists. On the web that is a dead end for any new matter after the first lamp.
- **iOS:** this is where StoreKit 2 sells `stillburn.lamp.one` and `stillburn.lamp.three`:
  1. Purchase with `appAccountToken` from `/api/me`.
  2. Send the transaction's `jwsRepresentation` to `POST /api/iap/verify`.
  3. Go on once the wallet balance is at least 1.

#### S20a · SANCTUARY: `sanctuary()` (lamp.js:233–247)

- **On screen** (`screen()`, centred):
  - The corner "Privacy & help".
  - A small stamped seal of her guardian, with its role removed.
  - `say(VOW.rest, 'voice small')`: "Nothing is burning now. When something weighs on you, bring it to me." (W1860).
  - Then `button.btn.quiet` `VOW.bring`, "Bring something", appended visible.
- **Interaction:** that button → the loop → S12, the doors.

### S21 · The sealing night (main.js:41)

`sealed = civilOf(new Date())`, as `{y, m, d}`. It is computed **after** the paywall. The confirm step computed its `today` before it, so the two can differ across the 04:00 boundary (an edge case).

### S22 · PLAN: `planAhead({plan, guardian, sealed})` (asking.js:255–283)

- **On screen** (`screen()`, centred):
  1. `div.meta` `PLAN.meta`: "Here's what we'll do".
  2. `div.plan`: a left-aligned list, max-width 21em, gap 20. Each row is `div.plan-row` with a 46 px icon box (`aria-hidden`) and a `p` (serif 19.5px). The rows, in order:
     1. **Always.** Icon: a small fixed hexagram (lines 1,0,1,1,0,1, no moving line; 34 px). Text: `PLAN.lot`, "We'll cast your lot. It names what holds you."
     2. **Route `when`.** Icon: the stars glyph (a 64×64 SVG: a ring at .55 and three dots; asking.js:250–252). Text: `PLAN.when(act)`, "Then we'll ask the stars which night to `<ACT_VERBS[act]>`." The verbs: speak "say it", leave "go", mend "reach out", finish "finish it", begin "begin".
     3. **Route `between`.** Icon: the stars glyph. Text: `PLAN.between`, "Then we'll ask the stars what runs between your star and theirs."
     4. **When there is a mark** (`markFor(plan, sealed)` returns a day). Icon: a small stamped seal (42 px). Text: `PLAN.mark(day)`, "`<day>`, I'll draw you a mark to carry in." `day` comes from `markFor` (asking.js:238–248):
        - with `occasion` and `occasionInDays` 0: "For today"; 1: "For tomorrow"; 2–6: "For `<weekday of sealed + d>`"; anything else, including null or 7–30: "For the day you walk in";
        - without an occasion, if the route is `when`: "For the night you `<verb>`";
        - otherwise no mark row.
     5. **Always.** Icon: the lamp object SVG. Text: `PLAN.lamp`, "Then you'll break its hold, and I'll keep the lamp."
- **Timeline:** for each row, append it, W60, add `.on` (opacity and a 6 px rise over 1 s), then W1500. With 2 to 4 rows that is about 3.1 to 6.2 s.
- **Then:** **event** `plan {route, act || 'none', occasion}`, then `tap(el, { delay: 600 })`.
- **Model off, or local words:** the plan is the plain knot, so only rows 1 and 5 appear.

### S23 · THEIRS: `theirStar(chart.natal)` (asking.js:292–352), and the route downgrade (main.js:45–46)

- **Runs only when** `plan.route === 'between'`.
- **On screen** (`screen()`, centred):
  1. `say(BETWEEN.ask, 'voice small')`: "Do you know the night they were born?" (W860).
  2. The same date box as the birth night, with years from **the current year** down to 1920 (no age limit for them).
  3. `div.note.fade` `BETWEEN.note`: "Only to reckon their star. It's used once, then forgotten. It never leaves this phone."
  4. `div.row.fade`:
     - `button.btn` `BETWEEN.reckon` "Reckon their star", disabled until the date is valid;
     - `button.btn.quiet` `BETWEEN.dontKnow` "I don't".
- **Timeline:** all three fade in after the line.
- **Interaction:** `choose`, then **event** `between {given}`.
- **"I don't":**
  1. Vanish the box, note and row (300) and the line (400) together.
  2. `say(BETWEEN.unknown, 'voice small')`: "Then the lot will speak for both of you." (W860). W1200.
  3. Returns null. main.js:46 then **changes the plan's route to `knot`**; the "between" row promised on the plan screen is quietly dropped.
- **"Reckon their star":**
  1. `theirs = mansionOf(date)`.
  2. A big date "`<Mon> <d> <yyyy>`" (three-letter month) replaces the box.
  3. The date variable is nulled and the selects reset. **Their date is kept nowhere.**
  4. Vanish the note, row and line; W500.
  5. `dissolveToPoint` to the screen's centre (raw about 2.2 s), then `flare` r30.
  6. `say(BETWEEN.theirs(theirs), 'voice small')`: "Their star stands at The `<Mansion>`." (W860). W1400.
  7. Returns `betweenOf(natal, theirs)` = `{x, y}`, two night kinds (rules.js:410–412).
- **No API call;** only the kinds go on, inside the reading, which stays on the phone.

### S24 · Handoff to the sky and the reading (main.js:47–51; reading.js:19–43)

- **The call:**

  ```
  turnAndRead({
    chart,                       // {birth, natal, guardian}
    warm,                        // or {}
    door, shadow,
    text: told.text,             // her own words as she told them, not the edited line
    line: matter.line,           // the sealed line
    plan,                        // route, act, occasion, occasionInDays; route may have become 'knot'
    between,                     // {x, y} or null
    matter: matter.matter,       // the server's id, or null
    sealed,                      // {y, m, d}
    ai,                          // true / false
  })
  ```

- **What happens until the reading appears** (back half; details in reading.js):
  1. `skeleton()` computes the lot, block, night kind and loosening night from the rules.
  2. With `ai`, `POST /api/reading {door, shadow, grade, line, text, object: warm.object || null, still, matter}` is fired at once and runs during the sky.
  3. **The sky** (`turnSky`):
     1. Her star on a ring of 27: `TURN.born(natal)`, "The night you were born, the sky stood at `<Mansion>`."
     2. `TURN.prompt` "Turn the sky." She swipes the ring (hint `TURN.hint` "Swipe the ring"); **event** `turn`.
     3. The ring spins to tonight: `TURN.tonight(m)` "Tonight the sky stands at `<Mansion>`.", then `TURN.forYou(kind)` "For you, a(n) `<Kind>` night."
     4. The lot's six lines appear (W420 each), then W500 and the caption "Lot `<n>` · `<lot name>`" *(literal, reading.js:96)* over `TURN.cast` "Cast from the night, your star, and your words".
     5. W1400, then a tap (hint after W1200).
  4. **The race.** Only after the sky, the request is raced against **W(16000)**, so the model's real budget is the sky's duration plus 16 s.
  5. **The answer:**
     - `crisis` → S19.
     - `decline` → `turnAway` → S18.
     - null (late, a 402 because no lamp is left, or an error) → the reading is built on the phone with `chooseRemedy`, which prefers the remedy her warm-up object foretells (`OBJECT_REMEDY`: lamp → lamp, key → seal, thread → untie, paper → burn) if it fits the shadow.
     - Then **event** `reading {source: model|template|offline|local, grade, lot}`.
  6. **`showReading`** (`screen('scroll', 'reading')`). **The reading appears here; the front half ends.**
- **After the reading** (back half): clearing; the mark, if any; `firstLamp`, which calls `POST /api/lamp`, writes `local.lamp`, and on her very first lamp adds "You took the lamp before you knew why." if she took the lamp but the remedy is not the lamp; then `resting`, which never resolves.

### S25 · ERR: the boot error screen (main.js:109–113)

- **Shown when** anything throws out of `boot()`. Before the reading that is mainly the uncaught `api.me()` after the door (S3) or a programming error.
- **On screen:** `console.error`, then `screen()` with `p.voice.small`, "Something went quiet. Come back in a moment." *(literal, main.js:112)*.
- **Interaction:** none. There is no retry; only a reload helps.

---

## 4. Screens and transitions

| id | screen (function, file:line) | section classes | entered from | leaves to (condition) |
| :--- | :--- | :--- | :--- | :--- |
| SHELL | boot, main.js:60 | none | page load | GATE (no session or offline); NIGHTLY (local lamp); ARRIVAL (no chart); INVITE (chart, not invited); DOORS (otherwise) |
| GATE | `gate`, opening.js:18 | `screen` | SHELL | SHELL decisions (session made; skipped entirely when `?i=` works); ERR (`/api/me` fails right after) |
| NIGHTLY | `nightly`, lamp.js:80 (back half) | `night` (the lamp room) | SHELL | RESTING (same night, or after the night's ritual); DOORS (lamp closed: tied the night after with no screen, or returned → shop → "Bring something", or "Not now" → SANCTUARY) |
| RESTING | `resting`, lamp.js:53–68 (back half) | `screen` | NIGHTLY, and the first lamp after the reading | none: its promise never resolves, so only a reload (or, in the app, coming back to the foreground) leaves it; KEEP (corner) |
| ARRIVAL | `arrival`, opening.js:51 | `screen` | SHELL | BREATH (tap) |
| BREATH | `breath`, opening.js:68 | `screen` | ARRIVAL | TAKE (tap after the line) |
| TAKE | `take`, opening.js:124 | `screen` | BREATH | WARM (tap; `warm` saved) |
| WARM | `warmClose`, opening.js:170 | `screen` | TAKE | BIRTH (tap) |
| BIRTH | `birth`, opening.js:179 | `screen` | WARM | INVITE (automatic after the dissolve; `chart` saved, profile sent) |
| INVITE-WIPE | `inviteGuardian`, opening.js:246 | `plate-screen` | BIRTH, SHELL (not invited) | INVITE-EYES (haze 55% cleared) |
| INVITE-EYES | opening.js:255 | same section | INVITE-WIPE | INVITE-NAME (both eyes, automatic) |
| INVITE-NAME | opening.js:310 | same section | INVITE-EYES | INVITE-SEAL (tap) |
| INVITE-SEAL | opening.js:324 | same section | INVITE-NAME | DOORS (hold 900 ms, W1800; `invited` saved) |
| DOORS | `doors`, asking.js:33 | `screen` | INVITE-SEAL, SHELL, DECLINED, HELP, SANCTUARY, NIGHTLY | SHADOWS (door chosen, then W2160 on a hit or W4160 on a miss); KEEP (corner) |
| KEEP | `openKeeping`, keeping.js:23 (overlay `div.sheet`) | n/a | DOORS (also SANCTUARY and RESTING) | back to the same screen (Close, Esc); KEEP sub-views (notice, help, erase); SHELL → GATE (erased: reload) |
| SHADOWS | `shadows`, asking.js:61 | `top` | DOORS | NOTICE (`noticeDue`); TELL (otherwise); both after a tap |
| NOTICE | `notice`, consent.js:52 | `scroll notice` | SHADOWS | TELL with ai true (Agree saved) or false (Keep here, or the save failed) |
| TELL | `tell`, asking.js:88 | `top` | SHADOWS, NOTICE | HELP (local crisis); DECLINED (local decline); LISTEN |
| LISTEN | `listening`, asking.js:114 | `screen` | TELL, PROBE, IS-THIS | HELP (server crisis); DECLINED (server decline); PROBE (`needMore` with a probe); IS-THIS |
| PROBE | asking.js:150 | `top` | LISTEN | LISTEN (an option, or "None of these") |
| IS-THIS | asking.js:165 | `top` | LISTEN | SEALED ("This is it"); LISTEN ("Not quite", first miss, model line); YOUR-WAY ("Not quite", second miss or a prewritten line) |
| YOUR-WAY | `sayItYourWay`, asking.js:190 | `top` | IS-THIS | HELP (local crisis); DECLINED (local decline); SEALED |
| SEALED | `sealMatter`, asking.js:204 | `screen` | IS-THIS, YOUR-WAY | PAYWALL (balance < 1); PLAN (otherwise, or the wallet is unknown) |
| PAYWALL | `lampFor`, paywall.js:29 | `screen` | SEALED | PLAN (gift or purchase gives balance ≥ 1); SANCTUARY ("Not now") |
| SANCTUARY | `sanctuary`, lamp.js:233 | `screen` | PAYWALL, NIGHTLY (shop "Not now") | DOORS ("Bring something"); KEEP (corner) |
| PLAN | `planAhead`, asking.js:255 | `screen` | SEALED, PAYWALL | THEIRS (route `between`); TURN; both after a tap |
| THEIRS | `theirStar`, asking.js:292 | `screen` | PLAN | TURN (route stays `between`, or becomes `knot` on "I don't") |
| TURN | `turnSky`, reading.js:45 (handoff) | `screen` | PLAN, THEIRS | READING (`showReading`, reading.js:153); HELP (reading crisis); DECLINED (reading decline) |
| DECLINED | `declined`, asking.js:222 | `screen` | TELL, LISTEN, YOUR-WAY, TURN | DOORS ("Bring something else") |
| HELP | `crisis`, help.js:26 | `top help` | TELL, LISTEN, YOUR-WAY, TURN | DOORS ("I'm safe. Take me back.") |
| ERR | main.js:109 | `screen` | any uncaught error | none (reload) |

Every screen change goes through `screen()`: the old one fades out over W560, then the new one fades in over .55 s raw. The only overlay is KEEP.

---

## 5. Odd, buggy, or to decide (consolidated)

### 5.1 Timing

1. **Pace is tied to timeouts.** Reduced motion halves every `wait()`, which includes the reading's model timeout (16 s → 8 s) and the minimum Listening time. `?fast` cuts them to 1.92 s and 216 ms. In iOS, keep network timeouts independent of animation pace.
2. **CSS is never scaled.** Under `?fast`, elements are removed before their fade-outs run. `?fast` is a logic walk, not a visual one.
3. **Lines overlap what follows.** `say().done` resolves about 400 ms before the last sentence finishes sharpening, so the next element overlaps it. Copy the visible effect, not necessarily the arithmetic.
4. **`tap()` arms after a raw 350 ms**, before its hint shows (W2400). Fast tappers skip lines that are still arriving.

### 5.2 Robustness

1. **Boot treats any `/api/me` failure as "no session"** (main.js:65). Offline people see the invitation door, and a valid code then reads "That one doesn't open it."
2. **The second `api.me()` after the door is uncaught** (main.js:68).
   - A network blip there is a dead end (ERR, no retry).
   - An HTTP error, such as a cookie that did not stick, is not noticed at all: the run goes on fully local without a word (S3).
3. **The door's Enter key ignores the disabled button**, so a double submit is possible. Two concurrent first-time submits can each redeem a seat of the invitation.
4. **`api.profile` is sent once, fire-and-forget** (main.js:87). If it fails, the server never learns her mansion and guardian. On a new account made after the phone already has a chart (cookie lost, server erased), it is never sent.
5. **No client timeout on `/api/restate`.** LISTEN can sit for up to about 30 s (the server's request timeout).
6. **The paywall's gift failure is silent:** the button is just re-enabled. `choose()` adds new listeners on every loop pass, and `paywall` events repeat.
7. **`lampFor` lets her through whenever `/api/me` fails.** The reading then falls back on the phone (the 402 is swallowed) and `/api/lamp` fails, so the lamp lives only on the phone. In effect, a free lamp when offline. A policy decision for iOS.
8. **`resting()` never resolves.** The web only notices a new night after a reload. The app must re-run the boot decision when it comes to the foreground (scenePhase).
9. **Choices are not disabled after use** (`choose`, `clicked`). Mostly harmless, because the promise is settled.

### 5.3 Product edges (decide, don't copy blindly)

1. **18+ is checked by year only**, so a 17-year-old born late in (year − 18) gets in (doc 11 §8). Doc 14 discusses New York's age rules and Apple's Declared Age Range.
2. **"Not now" on the paywall drops the confirmed matter;** she must tell it again (doc 11 §8). Storing the confirmed line on the phone would fix it.
3. **The plan screen can promise things that don't happen.**
   - It promises "between" before asking for their birthday; "I don't" downgrades the plan without a word except "Then the lot will speak for both of you."
   - A `when` plan promises a mark "For the night you go" even if the stars later find no night. The mark is then given without a day (mark.js:21–35, back half).
4. **`?reset` keeps the server account** (2.7), so a reset walk is not a first-time walk: the paywall note appears, and a still-lit server lamp causes a 409.
5. **The arrival line's choices.**
   - It mixes the civil date (holidays) with the calendar weekday.
   - The solstice is December 21 (northern) and "gathering" includes US Thanksgiving.
   - The `arrive` event fires after the tap.
6. **`warm.ms`, `warm.first`, `warm.switched` and `chart.birth` are stored but never read.**

### 5.4 Accessibility gaps

- No keyboard, switch or VoiceOver path for:
  - tap-to-continue;
  - the breath (an AT click gives about 0 ms, i.e. `flash`);
  - the haze (no alternative at all);
  - the eyes (`role=button`, not focusable);
  - every hold, including the seal.
- `say()` lines and hints are announced before they are visible.
- In SwiftUI, give each of these an accessibility action, and post announcements as the lines appear.

### 5.5 Copy hygiene

- Several user-visible strings live outside copy.js (Appendix B), although copy.js says it holds "every line".
- The guardian name line and the seals use Devanagari (allowed; not Chinese). `GUARDIANS[*].iast` is unused.
- The old `ios/.../Resources/guardians.json` carries a zodiac-to-guardian mapping with the animals' English names. **Use copy.js `GUARDIANS` and rules.js `GUARDIAN_BY_BRANCH` instead**, and never surface the animal.

---

## 6. Port notes for SwiftUI (short)

- **Flow.** Model the front half as one async state machine mirroring `boot()` and `askAndRead()`. Each step is an `async` function that awaits the person (tap, choice, hold), exactly like the JS. Section 4 is the transition table.
- **Pacing.** One `Pace` service:
  - `wait(ms)` scaled by 1, 0.5 or 0.12 (debug `fast` flag; reduced motion only if wanted);
  - a `Say` view that splits sentences with the 1.4 regex and reveals them at `stagger` (opacity plus a 7 px blur, 1.2 s), exposing `done` after 60 + (k−1)·stagger + 800 ms;
  - `TapToContinue`, armed after 350 ms, with its hint after 2400 ms;
  - `HoldGesture` via `DragGesture(minimumDistance: 0)`, so progress can be tracked and reset;
  - screen transitions: fade out over 0.56 s, then fade in over 0.55 s.
- **The breath:** measure the real press duration with the same gesture.
- **The haze:** a Canvas mask erased by drag, with coverage checked on a 24×32 downsample.
- **The eyes:** nearest unopened target within 64 pt.
- **Dates:** wheel `Picker`s (birth: current year − 18 down to 1930; theirs: current year down to 1920). Validate the day per month.
- **Telling:** a `TextEditor` with the starter pre-filled, `@FocusState` after the line, a word-count gate, and a 600-character cap (240 for "say it your way").
- **Network.** `<API_BASE_URL>`, JSON, with explicit timeouts (restatement about 20 s, falling back to `RESTATE_FALLBACK`; reading: the sky's time plus 16 s, falling back to the local reading).
  - Auth: cookie storage, or a Bearer token from a small server addition (2.3).
  - Never send an `Origin` header.
- **The store:** one Codable document holding the fields in 2.6 only.
  - The birth date and the reading stay on the phone; only the mansion and guardian go to the server (`/api/profile`).
  - Her told words are never stored anywhere. They go to the server only with her consent, for `/api/restate` and `/api/reading`, and the server keeps none of them.
- **Help lines:** where.js says the app should use the App Store country. StoreKit's `Storefront.countryCode` is ISO alpha-3 (USA, GBR, CAN, AUS, IRL, NZL), so map it to the six keys and fall back to `other`.
- **Assets:** the plates and fonts are already in `ios/StillburnKit/Sources/StillburnKit/Resources/`. Eye coordinates are in Appendix A.2.

---

## Appendix A. Data tables (generated from `copy.js` and `rules.js` with node, so the strings are exact)

### A.1 Doors and shadows (rules.js `DOORS`, `DOOR_NAMES`, `SHADOWS`; copy.js `SHADOW_LINES`, `STARTERS`, `RESTATE_FALLBACK`)

| door (label) | shadow key | card label | block | cls | remedies | shadow line (`SHADOW_LINES[door/key]`) | starter (`STARTERS`, a space is appended) | min words to give | prewritten restatement (`RESTATE_FALLBACK[block]`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| work (Work) | above | One above you | hiddenHand | hand | burn, seal | A hand above you, heavier than it should be. | The one above me | 6 | The one above you is pressing on you, and you've been carrying it quietly. |
| work (Work) | beside | One beside you | twoTigers | hand | burn, untie | Two tigers, one bowl. | The one beside me | 6 | Someone beside you keeps taking what's yours, and it's wearing you down. |
| work (Work) | within | The one within | knotWithin | self | untie, callback | You have stood at the fork too long. | Something in me | 5 | You've been stuck between ways, and it's costing you more than you say. |
| work (Work) | season | No one. The season | crossedYear | season | seal, lamp | Nothing aimed at you. The year runs against your grain. | Lately, everything at work | 6 | Everything has run against you lately, and you've started to blame yourself. |
| love (Love) | wontchoose | One who won't choose | lingering | tie | untie, lamp | One foot in your doorway, one foot out. | They keep me | 5 | Someone keeps you waiting, half in and half out, and it's wearing you thin. |
| love (Love) | left | One who left | hollow | tie | sendoff, untie | Someone gone, and a door still open. | Since they left, | 5 | There's a silence where an answer should be, and you keep calling into it. |
| love (Love) | between | One between you | redMouth | hand | seal, burn | A third shadow at a table set for two. | There is someone between us | 7 | Someone has come between you, and you've been holding it in alone. |
| love (Love) | within | The one within | loneStar | self | untie, lamp | Part of you is still guarding the door. | When I love someone, I | 7 | You keep guarding your heart, even from the ones you let close. |
| family (Family) | tight | One who holds too tight | heavyHope | tie | untie, seal | Love with too tight a grip. | They hold on so tight that | 8 | Their love holds too tight, and you've stopped being able to breathe in it. |
| family (Family) | wonthear | One who won't hear | hollow | tie | burn, untie | Words going down a well. | No matter how I say it, | 8 | There's a silence where an answer should be, and you keep calling into it. |
| family (Family) | within | The one within | oldKnot | self | untie, sendoff | An old knot you are still holding. | In my family, I am the one who | 10 | You've carried an old family weight so long it feels like yours. |
| family (Family) | season | The season | crossedYear | season | seal, lamp | A crossed year under this roof. | Lately at home, | 5 | Everything has run against you lately, and you've started to blame yourself. |
| myself (Myself) | habit | An old habit | overstayed | self | sendoff, burn | An old companion who has overstayed. | I keep | 4 | Something you keep doing has stayed too long, and you're tired of it. |
| myself (Myself) | fear | A fear | startled | self | callback, lamp | Something startled you, and part of you has not come back. | I'm afraid that | 5 | A fear has been deciding things for you, and you want yourself back. |
| myself (Myself) | tired | A tired body | lowOil | season | lamp, callback | A lamp burning on very little oil. | My body | 4 | Your body has been running on almost nothing, and you keep saying later. |
| myself (Myself) | season | The season | lowTide | season | lamp, sendoff | The tide is out. It is not you. | Lately, nothing | 4 | Nothing has gone right lately, and you've started to think it's you. |

Note: `drinker` is never a shadow's own block; it replaces a `hand` block when the lot's grade is `drawn` (rules.js `blockFor`), so its prewritten restatement is never used by the asking.

### A.2 Guardians (copy.js `GUARDIANS`; picked by rules.js `chartOf`)

| key | name (h1) | deva (shown under the name, Devanagari) | bija (on the seal) | own (first words, last part) | eyes [x%, y%] left, right on the 896x1200 plate |
| :--- | :--- | :--- | :--- | :--- | :--- |
| acala | The Immovable | ॐ अचलनाथ | हां | I don't move. Whatever comes at you comes through me first. | [[47.2,38.3],[52.5,38.3]] |
| amitabha | Infinite Light | ॐ अमिताभ | ह्रीः | My light has no edge. You're inside it, even tonight. | [[47.1,33.9],[52.8,33.9]] |
| vairocana | The Great Sun | ॐ वैरोचन | वं | I'm the sun that doesn't set. Nothing that troubles you can hide from me. | [[47.6,36.3],[52.5,36.3]] |
| manjushri | The Bright Sword | ॐ मञ्जुश्री | धीः | My blade cuts what's tangled. We'll find the end of it. | [[47.6,36],[52.4,36]] |
| samantabhadra | The All-Good | ॐ समन्तभद्र | अं | I keep my vows slowly, and I keep them. So will you. | [[47.8,33.9],[52.2,33.9]] |
| mahasthamaprapta | Great Strength | ॐ महास्थामप्राप्त | सः | Lean on me. I have strength enough for two. | [[47.4,36.5],[52.6,36.5]] |
| akasagarbha | The Sky Vault | ॐ आकाशगर्भ | त्राः | I'm as wide as the sky, and I keep everything. Nothing you've given is lost. | [[47.6,36.3],[52.4,36.3]] |
| sahasrabhuja | Thousand Arms | ॐ सहस्रभुज | ह्रीः | A thousand hands, and one of them is on your shoulder right now. | [[47.4,36.3],[52.6,36.3]] |

`stand` (with `{block}`) is used only in the reading; `iast` is unused.

### A.3 The breath (copy.js `BREATH`, `breathOf(ms)` = first entry with `ms < max`)

| bucket | held for | line said after letting go | callback said by the guardian at the invite |
| :--- | :--- | :--- | :--- |
| flash | 0 ms <= held < 1000 ms | You let go fast. You're not used to taking time for yourself. | You didn't stay long on the light. You never stay long on yourself. |
| short | 1000 ms <= held < 3000 ms | Short. Your breath stops high in your chest. You've been bracing for days. | Your breath has been short for days. |
| even | 3000 ms <= held < 6000 ms | Even, but careful. Like someone holding a door shut. | You've been holding a door shut. |
| deep | 6000 ms <= held < 10000 ms | Deep. Whatever this is, it hasn't reached the bottom of you. | There's more in you than this. I've seen it. |
| long | 10000 ms <= held < infinity | You can hold on a long time. That's the trouble, isn't it? | You hold on a long time. I saw. |

When `warm.bucket` is missing, the invite uses `BREATH[1]` (short).

### A.4 The four objects (copy.js `OBJECTS`; order on screen: lamp, key, thread, paper, in a 2x2 grid)

| key | name (label and aria-label) | noun | line after taking it | remedy it foretells (rules.js `OBJECT_REMEDY`) |
| :--- | :--- | :--- | :--- | :--- |
| lamp | The lamp | the lamp | You're the one others come to in the dark. Nobody asks who keeps yours lit. | lamp |
| key | The key | the key | There's a room in you no one gets into. Not secrets. The parts you think are too much. | seal |
| thread | The red thread | the red thread | You hold things together. Lately you've been the only one holding. | untie |
| paper | The folded paper | the folded paper | You've been carrying words you never said. They're getting heavy. | burn |

### A.5 Help lines (copy.js `CRISIS.lines`, `CRISIS.emergency`)

| country | lines: [text shown, service (in a span), href] | emergency |
| :--- | :--- | :--- |
| US | `["Call or text 988","988 Lifeline","tel:988"]`<br>`["Text HOME to 741741","Crisis Text Line","sms:741741?&body=HOME"]` | 911 |
| GB | `["Call 116 123","Samaritans","tel:116123"]`<br>`["Text SHOUT to 85258","Shout","sms:85258?&body=SHOUT"]` | 999 |
| CA | `["Call or text 988","9-8-8","tel:988"]` | 911 |
| AU | `["Call 13 11 14","Lifeline","tel:131114"]`<br>`["Text 0477 13 11 14","Lifeline","sms:0477131114"]` | 000 |
| IE | `["Call 116 123","Samaritans","tel:116123"]`<br>`["Text TALK to 50808","Text About It","sms:50808?&body=TALK"]` | 112, 999 |
| NZ | `["Call or text 1737","1737","tel:1737"]` | 111 |
| other | `["Find a line where you are","Find A Helpline","https://findahelpline.com/"]` | (none: `CRISIS.dangerElsewhere`) |

## Appendix B. User-visible strings outside copy.js (front half)

| string | where | use |
| :--- | :--- | :--- |
| "Tap to go on" | ui.js:104 | default `tap()` hint |
| "Stillburn" | opening.js:23 | meta on the invitation door |
| "The light" | opening.js:73 | aria-label of the breath's orb |
| "Press and hold the light" | opening.js:76 | breath hint (after W5000) |
| "Take it" | opening.js:135 | button on the objects screen |
| "Month", "Day", "Year" | opening.js:188–191, asking.js:302–304 | placeholder options and aria-labels of the date selects |
| "January" … "December" | opening.js:14, asking.js:285 | month names (the big date on the birth night uses the full name; their star uses the first three letters) |
| "Haze" | opening.js:241 | aria-label of the haze canvas |
| "Eye" | opening.js:269 | aria-label of each eye target |
| "Tell it" | asking.js:93 | aria-label of the telling textarea |
| "None of these" | asking.js:159 | the probe answer value sent to the server (the button shows `ASK.none`, the same words) |
| "The matter" | asking.js:193, 207 | aria-label of the your-way textarea; meta on the sealed screen |
| "For today", "For tomorrow", "For `<Weekday>`", "For the day you walk in", "For the night you `<verb>`" | asking.js:238–248 (`DAY_NAMES` asking.js:235) | the mark's day on the plan screen, and later the mark's label |
| "Seal" | glyphs.js:25 | aria-label of every seal |
| "Lot `<n>`" | glyphs.js:44 | aria-label of a hexagram ("Lot 0" on the plan icon, hidden from AT by its aria-hidden box) |
| "Call `<n>[ or <n>]`" | help.js:20 | emergency row on the help page |
| "Something went quiet. Come back in a moment." | main.js:112 | ERR |
| door names "Work", "Love", "Family", "Myself"; shadow card labels; "The `<Mansion>`" | rules.js:237, 240–265; `MANSIONS` 10–14 and `mansionName` 26–30 | copy that lives in rules.js (shared with the server) |
| weekday names, the `h:mm AM` time, moon phase names | copy.js:64, 85; rules.js:461–462 | the arrival meta |

## Appendix C. API examples (captured 2026-12-10 from the real server, run locally: temporary DB, `PREVIEW_FREE_LAMPS=1`, a dummy model endpoint so every model job fell back, provider name set to a stand-in)

Ids, tokens and times are replaced with placeholders. Every POST needs `content-type: application/json`.

**Session.**
```
GET  /api/me                                   → 401 {"error":"auth"}
POST /api/session {"invite":"BAD1-CODE"}       → 403 {"error":"invite"}
POST /api/session {"invite":"xxxx xxxx"}       → 201 {"user":{"id":"<uuid>","since":<epoch ms>,"guardian":null,"mansion":null}}
     Set-Cookie: sb_session=<token>; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000
POST /api/session {"invite":"anything"} (with the cookie) → 200 {"user":{…same user…}}   (no seat used)
(too many from one IP)                         → 429 {"error":"busy"}
```

**The account** (model on, before consent, before any lamp):
```json
{"user":{"id":"<uuid>","since":<epoch ms>,"guardian":null,"mansion":null},
 "lamps":[],
 "model":true,
 "ai":{"on":true,"provider":"<LLM_PROVIDER_NAME>","version":"ai-2026-12-09"},
 "consent":null,
 "wallet":{"balance":1,"free":1,"bought":0,"refunded":0,"given":0,"used":0,
           "products":["stillburn.lamp.one","stillburn.lamp.three"],"purchases":false,"gift":true},
 "appAccountToken":"<uuid>"}
```
With no model configured: `"model":false` and `"ai":{"on":false,…}`; `provider` is the configured provider name, or null when none is set (app.js:132, 227). After a lamp is lit, `lamps` holds `{"id","sealedDay","door","shadow","block","remedy","lot","grade","loosenNight","status":"lit","night":1,"lastDay"}` and the wallet shows `"balance":0,"used":1`.

**Profile, consent, events.**
```
POST /api/profile {"mansion":23,"guardian":"mahasthamaprapta"}        → 200 {"ok":true}
POST /api/consent {"version":"ai-2026-01-01","ai":true,"health":true} → 409 {"error":"version"}
POST /api/consent {"version":"ai-2026-12-09","ai":true,"health":true} → 200
     {"consent":{"version":"ai-2026-12-09","provider":"<LLM_PROVIDER_NAME>","ai":true,"health":true,
                 "at":<epoch ms>,"current":true,"granted":true}}
POST /api/event {"name":"arrive","props":{"hour":23,"junk":"x"}}       → 200 {"ok":true}   (junk dropped)
POST /api/event {"name":"nonsense"}                                    → 400 {"error":"input"}
POST (no content-type)                                                 → 415 {"error":"json only"}
POST with Origin of another host                                       → 403 {"error":"origin"}
GET  /api/me with "Authorization: Bearer <token>" (no cookie)          → 200 (same account)
```

**Restatement.**
```
POST /api/restate {"door":"work","shadow":"above","text":"The one above me keeps taking credit for my work",
                   "probe":null,"rejected":[],"matter":null,"today":"2026-12-10"}
  no consent → 200 {"line":"The one above you is pressing on you, and you've been carrying it quietly.",
                    "needMore":false,"probe":null,"crisis":false,"source":"template","matter":"<uuid>"}
  consent, model unreachable → the same plus "reason":"network" (the phone ignores "reason")
  crisis words   → 200 {"crisis":true,"matter":"<uuid>"}
  decline words  → 200 {"decline":"health","matter":"<uuid>"}
  unknown shadow → 400 {"error":"input"}
  model, a line  → 200 {"line":"…","needMore":false,"probe":null,"crisis":false,
                        "route":"knot"|"when"|"between","act":null|"speak"|"leave"|"mend"|"finish"|"begin",
                        "occasion":bool,"occasionInDays":null|0..30,"source":"model","matter":"<uuid>"}   (from oracle.js:166)
  model, a probe → 200 {"line":null,"needMore":true,"probe":{"question":"…","options":["…","…","…"]},
                        "crisis":false,"route":…,"act":…,"occasion":…,"occasionInDays":…,"source":"model","matter":"<uuid>"}   (oracle.js:160)
  model, decline → 200 {"decline":"<kind>","source":"model","matter":"<uuid>"};  model crisis → {"crisis":true,"matter":"<uuid>"}
  limits         → 429 {"error":"limit"} (40 a day) or {"error":"busy"} (a job already running)
```

**The reading, the lamp, the gift** (handoff and back half, for completeness).
```
POST /api/reading {"door":"work","shadow":"above","grade":"even","line":"…","text":"…","object":"lamp","still":false,"matter":"<uuid>"}
  → 200 {"block":"hiddenHand","focus":null,"line":null,"emotion":"other","crisis":false,"source":"template",
         "remedy":"burn","foretold":false,"reason":"network","matter":"<uuid>"}
  with no lamp left → 402 {"error":"lamp"}
POST /api/lamp {"sealedDay":"2026-12-10","door":"work","shadow":"above","block":"hiddenHand","remedy":"burn",
                "lot":11,"grade":"even","loosenNight":5,"matter":"<uuid>"}
  → 201 {"id":"<uuid>","night":1}      (402 {"error":"lamp"} with no lamp; 409 {"error":"lit"} with one burning)
POST /api/lamp/gift {} (balance 0) → 200 {"given":true,"wallet":{"balance":1,…,"given":1,"used":1,…}}
POST /api/lamp/gift {} (balance 1) → 200 {"given":false,"wallet":{…}}
  (switch off → 404 {"error":"not found"})
```

## Appendix D. Rules the front half depends on

### D.1 The arrival line (copy.js:67–82): the first rule that matches

The holiday comes from the **civil** date (rules.js:474–480); `h` is the local hour; the weekday is the **calendar** weekday from `getDay()`.

| # | condition | line |
| :--- | :--- | :--- |
| 1 | civil 14 Feb | "Of all nights, tonight." |
| 2 | civil 24, 25 or 31 Dec, or US Thanksgiving (4th Thursday of November) | "Everyone is gathered somewhere tonight. You came here." |
| 3 | civil 21 Dec | "The longest night of the year. You chose it." |
| 4 | full moon (moon age within 1.0 day of 14.765) and (h ≥ 18 or h < 5) | "The moon is full. What's been hidden comes up when it's full." |
| 5 | Sunday and h ≥ 17 | "Sunday night. Tomorrow is already in the room." |
| 6 | h < 5 | "Past midnight." / "Past one." / "Past two." / "Past three." / "Past four." (by h) + " The house is quiet, and it's still loud in you." |
| 7 | h < 8 | "You came before the day could start on you." |
| 8 | h < 18, Monday–Friday | "You stepped away from something to come here." |
| 9 | h < 18, Saturday or Sunday | "A day with nothing asked of you, and this is where you came." |
| 10 | otherwise | "The day is over. It isn't over with you." |

**The moon** (rules.js:450–466):
- age = ((now − 2000-01-06 18:14 UTC) in days) mod 29.530588853.
- Phase name = `["New moon","Waxing crescent","First quarter","Waxing gibbous","Full moon","Waning gibbous","Last quarter","Waning crescent"][floor(age/29.530588853·8 + 0.5) mod 8]`.

### D.2 The guessed door (rules.js:483–495)

`c` is the civil date (the day starts at 04:00); `h` is the local hour; `w` is the civil weekday. The first rule that matches:

| # | condition | door |
| :--- | :--- | :--- |
| 1 | civil 14 Feb | love |
| 2 | a "gathering" day | family |
| 3 | civil Friday or Saturday, and h ≥ 22 or h < 4 | love |
| 4 | civil Sunday and h ≥ 17 | work |
| 5 | civil Monday–Friday | work |
| 6 | otherwise | myself |

Checked with node: Thu 23:30 → work; Fri 01:30 (civil Thursday) → work; Sat 01:30 (civil Friday) → love; Sat 14:00 → myself; Sun 18:00 → work; Sun 12:00 → myself; 14 Feb → love; 24 Dec 20:00 → family.

### D.3 The chart (rules.js:75–104), never shown as an animal

- **`lunarOf(c)`:** the date in the Chinese lunar calendar, read at 04:00 UTC (noon in Asia/Shanghai). A leap month counts as the month it repeats. The year is the Gregorian year the lunar year begins in.
- **`natal = mansionOf(birth)`** = (MONTH_OPENS[lunarMonth − 1] + lunarDay − 1) mod 27.
  - MONTH_OPENS = the indexes of [hall, stride, granary, net, three, ghost, bow, horn, root, heart, ladle, void] in MANSIONS = [cluster, net, beak, three, well, ghost, willow, star, bow, wings, chariot, horn, neck, root, chamber, heart, tail, basket, ladle, maiden, void, rooftop, hall, wall, stride, tether, granary].
  - Names render as "The " + the word capitalised.
- **`guardian`** = GUARDIAN_BY_BRANCH[(lunarYear − 4) mod 12], where the table is [sahasrabhuja, akasagarbha, akasagarbha, manjushri, samantabhadra, samantabhadra, mahasthamaprapta, vairocana, vairocana, acala, amitabha, amitabha]. Keep it as an index table; never name the branch in the UI.
- **Examples** (node): 1990-05-17 → natal 23 (The Wall), mahasthamaprapta · 1985-02-20 (lunar new year's day) → 22 (The Hall), akasagarbha · 2000-01-01 (lunar 1999-11-25) → 15 (The Heart), manjushri · 2008-12-31 → 24 (The Stride), sahasrabhuja · 1930-01-01 → 21 (The Rooftop), samantabhadra.
- **Swift `Calendar(identifier: .chinese)`:**
  - Set its time zone to Asia/Shanghai and read the civil date at 04:00 UTC, as the JS does (rules.js:70–82).
  - Its `.year` is the year within the 60-year cycle, not the Gregorian-related year. Cycle year 1 is the lunar year that began in 1984, so the index into `GUARDIAN_BY_BRANCH` is (cycleYear − 1) mod 12.
  - Its `.month` for a leap month is the month it repeats, matching the JS.
  - Test against these examples and `server/test/rules.test.js`.
- **`betweenOf(hers, theirs)`** = `{ x: kindOf(steps(hers, theirs)), y: kindOf(steps(theirs, hers)) }`, with `steps = (b − a) mod 27` and kindOf as in rules.js:108–118.

### D.4 Where she is, for the help lines (where.js:6–34)

`countryOf(zone = the device time zone, languages = navigator.languages)` returns the first rule that matches:

1. `ZONES[zone]`:
   - Europe/London, Europe/Belfast, GB, GB-Eire → GB
   - Europe/Dublin, Eire → IE
   - Pacific/Auckland, Pacific/Chatham, NZ, NZ-CHAT → NZ
   - Pacific/Honolulu → US
2. A zone starting with `Australia/` → AU.
3. The US pattern → US:
   ```
   ^(America\/(New_York|Chicago|Denver|Los_Angeles|Phoenix|Anchorage|Adak|Boise|Detroit|Juneau|Sitka|Yakutat|Nome|Metlakatla|Menominee|Indianapolis|Louisville|Indiana\/\w+|Kentucky\/\w+|North_Dakota\/\w+)|US\/\w+)$
   ```
4. The CA pattern → CA:
   ```
   ^(America\/(St_Johns|Halifax|Glace_Bay|Moncton|Goose_Bay|Toronto|Montreal|Nipigon|Thunder_Bay|Iqaluit|Pangnirtung|Atikokan|Winnipeg|Rainy_River|Resolute|Rankin_Inlet|Regina|Swift_Current|Edmonton|Cambridge_Bay|Yellowknife|Inuvik|Creston|Dawson_Creek|Fort_Nelson|Vancouver|Whitehorse|Dawson|Blanc-Sablon)|Canada\/\w+)$
   ```
5. Any other zone that is not "silent" → `other`. Silent means `^(|UTC|GMT|UCT|Universal|Zulu|Etc\/.*)$`.
6. For a silent zone, the first language tag whose region (after `-` or `_`) is US, GB, UK (→ GB), CA, AU, IE or NZ.
7. Otherwise `other`.

Test vectors: `server/test/where.test.js`. The iOS app should prefer the App Store storefront country (where.js:3), mapped to these six keys.
