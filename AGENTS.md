# AGENTS.md — Stillburn Context & Hard Guardrails

Read this file first before modifying UI, copy, shaders, or data for **Stillburn**.
Scope and product decisions live in [`docs/v1-core-framework.md`](./docs/v1-core-framework.md); when anything conflicts, that file wins.

## 1. Core Identity
- **Product**: Stillburn — an iOS app for the **US & Tier-1 English market, ages 20–35**.
- **Who it is for, and how it is framed**: young people in the US and Europe with mild, everyday anxiety. They do not know East Asian calendar ideas (a "natal year", earthly branches, lodges), but they do know roughly what a **zodiac sign** and a **guardian** are. To them Stillburn is exactly that — a sign, a Guardian and a daily reading — with an older, more mysterious Eastern flavour. Every screen and every line of copy starts from "your sign", "your Guardian", "today's reading". **The sign is a mansion of the moon, never a zodiac animal**: an animal is never drawn, named or implied, because this reader would have to look it up. The calendar math is a hidden engine that makes each day different; **never ask the user to learn or decode it**. The mystique comes from material and imagery, not from unfamiliar terms.
- **One line**: one path each evening — read today's sky, burn what clings, then keep your vow before your Guardian.
- **Concept**: the birth date gives two things. Its lunar date gives the **sign**: one of the **27 mansions of the moon**, as the Sukuyō-kyō counts them (the star book of esoteric Buddhism that Kūkai carried from Chang'an in 806, the same tradition the Guardians come from). Its year gives one of **8 Natal Guardians** (the year's animal is only the key to the Guardian and is never shown). The book has three leaves: **Compass** (see, and clear: the Ward is an act opened from it), **Sanctuary** (keep) and **Keeper** (whose book it is). *Clear Before You Call* = Ward before vow. Compass and Ward are why people pay; Sanctuary is why they return.
- **v1 runs fully on-device**: no server, no LLM. The only account is Sign in with Apple, used as the key that opens the book: the app keeps the opaque user identifier and an optional first name on the device and sends nothing anywhere (decided 7 Dec 2026). Speech recognition is on-device only; audio is never stored or uploaded. The only external dependency is subscriptions (RevenueCat).
- **Tone**: Sober, restrained, literary, non-judgmental mirror.
  - **NEVER** use New Age "toxic positivity" (*"the universe loves you unconditionally"*, *"high vibrations"*, *"manifest abundance"*).
  - **NEVER** use preachy dogma or fortune-cookie clichés.
  - **NEVER** say *diagnosis* in user-facing copy; say *mirror*, *reflection*, or *reading*.
  - **NEVER** predict. A Compass reading says how to stand in the day, not what will happen.
- **Do not claim "Four Pillars"** anywhere. Only three things are computed: the zodiac year (for the Guardian), the mansion of the birth date, and the mansion of the day — all deterministic calendar math, on-device (`Core/Mansions.swift`).
- **Origin**: the 8 Guardians come from the East Asian birth-year guardian tradition. Acknowledge this in Terms, About, and the store description only — never foreground it in onboarding or in the three screens.

## 2. Hard Visual & Language Rules
1. **Strictly English + Subtle Sanskrit (`Devanagari` + `IAST`) Only in User-Facing UI**:
   - **Zero Chinese characters (`[一-鿿]`)** anywhere in the UI, seals, buttons, or canvas drawings.
   - The star chart's ring carries each mansion's **Sanskrit mark** (the opening of its nakṣatra name, from `Core/Mansions.swift`), never its Chinese character. `ios/check-screens.py` fails on any Chinese character anywhere in the package, comments included.
   - Seals and medallions use Sanskrit **Bīja seed syllables** (`ह्रीः`, `त्राः`, `धीः`, `अं`, `सः`, `वं`, `हां`). Take them from `data/guardians.json`; never retype them by hand.
2. **Material Palette**:
   - v1 uses three materials: **Night Urushi** `#0B0C0E`–`#111215` (deep polished black lacquer, not flat gray SaaS dark mode), **Raw Xuan Paper** `#F3EFE6` / `#EBE5D8` with Pine Soot Ink `#18191C`, and **Matte Cinnabar** `#C8372D` / `#B32821` (mineral pigment, zero neon glow).
   - **Mother-of-Pearl / Raden** `#C9E7E2`, `#DDD1EB`, `#EAE6DD`: hairlines, medallion highlights, and the Compass tracks and flecks.
   - **Burned Ember & Ash** `#D96B27` fading to `#2A2A2E`: only where something burns — the Ward's burn line, and the moment a vow is sealed.
   - **EXPLICIT REJECTION**: Never introduce steampunk brass gears, clockwork compasses, gold SaaS gradients, or anime/3D fantasy avatars.
3. **Typography**:
   - Display & Titles: `Cormorant Garamond` (Regular & Italic)
   - Sanskrit Devanagari: `Noto Serif Devanagari`
   - Body Copy: `Inter` (Light 300 / Regular 400)
   - Meta Readouts: `JetBrains Mono` (Uppercase, wide tracking)

## 3. Interaction Paradigm (v1)
- **No developer tuning HUD/sliders** in production or user prototypes.
- **Minimalist Text Density**: No percentage counters, no streak numbers, no countdown timers, and no rectangular action button bars.
- **Navigation**: the app is a book. It lies closed until the keeper signs in, then opens to one page at a time (the right-hand page of the spread). Its three leaves — Compass, Sanctuary, Keeper — are turned by dragging or tapping the edge of the page, or by the turn buttons: a gilt ring with an arrow in each lower corner, plain to see. Pages carry no tab bar, page name, number or date. The evening path runs Compass -> (the Ward, if something needs burning) -> Sanctuary, and the turn buttons are the only way from leaf to leaf: no page repeats them with a link of its own. An act that is not a page (the Ward) opens over its page and closes back to it. Any page can be turned to. Never force the order.
- **Every page goes through `docs/design/screen-checker.md`** before it is done: why someone turns to it, what each line of copy and each control gives them, nothing said twice, nothing to decode, nothing faint, nothing dead under a finger, nothing that jumps. `ios/check-screens.py` enforces the mechanical part and runs with the tests.
- **Compass** — why someone turns to this page: to see who they are in the old sky, and what kind of day it is for them. The page holds exactly that: the star chart (the turning stars, and round them the 27 mansions of the moon, each with its own stars and its Sanskrit mark), their own mansion at the top under a cinnabar mark, a pearl on the rim where the moon is tonight with an arc running to it from their own, and under the chart two faces chosen by the chart's own key: **Your sign** (the mansion's name, where it is in the sky a Western reader knows, and a short portrait: the gift, then the thing to watch) and **Tonight** (the day's name and two sentences: where the moon is from theirs, then how to stand in it). "Your sign" is shown first only on the first visit; after that the page opens on "Tonight". The copy never names an animal, never uses an almanac word, and never predicts. At the foot, one line opens the Ward: "Burn what weighs on you".
- **The Ward** is an act, not a page — why someone opens it: something from the day will not leave them, and they want it out of their head. It opens over the Compass and closes back to it ("Close", then "Done" once a paper is burned). It holds exactly that: one Xuan paper sheet under the Guardian's stamp, one question that follows from the day's reading, and one quiet line beneath the sheet that says only what the next touch does. Touch to write a few words (keyboard, not voice); press-and-hold burns the sheet from the bottom up; releasing pauses the burn, it never un-burns, and a tap on a part-burned sheet makes the ember glow. Nothing written on a Ward is stored, and the line says so before anything is written. Burned through: "It is set down." and "Another paper".
- **Keeper** (the last leaf) — why someone turns to this page: to see whose book this is and what it knows of them, to correct the one thing it was told, or to close or erase it. It is the book's colophon: the sign's own stars in a medallion, the keeper's name, the sign's one-line essence, three rows (Born, which can be touched to correct the date; Sign; Guardian), one line saying where the stars come from, "Close the book" and "Erase everything" (confirmed first).
- **Sanctuary** — why someone turns to this page: to be with their Guardian for a moment, read the one sentence they promised themselves, and close the day. The page holds exactly that: the Guardian's plate, the vow, one quiet line (where things stand, or what the seal will do next) and the seal. Every word on it must say one thing, once.
  1. **Hold to Keep the Vow** is the one nightly gesture: one cinnabar ring at the bottom; press-and-hold shows the user's current vow as an anchor while they speak; what they say tonight is transcribed live beneath it and acoustic ripples follow the voice; releasing stamps the Guardian's Bīja seal. The vow is the same every night, but the words spoken around it may carry new insight. Never check whether the vow was recited verbatim, and never let tonight's words alter the vow.
  2. **Dust is a mark of absence, not a nightly chore.** The card is clean on every ordinary night. Only after three or more days without a visit does dust settle, a little deeper each day; it is an uneven veil, never a grey sheet, and the Guardian always shows through. A few passes of the hand lift it. Never show it as a number, and never make it feel like a reproach. The one heavy layer of dust is the first unveiling in onboarding.
  3. **The seal works once a night.** Kept, it sits askew inside a closed gilt ring until the ritual day turns at 04:00; pressed then, it gives under the finger and the incense is tended, nothing more.
- **Incense is a consequence, not a gesture**: a slow thread of smoke rises from the censer at each side of the card after the seal lands. No tapping the censer, no stick count.
- **Flip** is navigation, not ritual, and it turns only the card: the back introduces the Guardian (`Bīja Medallion` -> `Name + Epithet` -> `2-Sentence Mirror` -> `Heart Mantra`) and nothing else. The censers, the vow and the seal stay exactly where they are. The vow is the user's; it lives under the card, never on it.
- **The vow can be reworded** at any time by touching it: the sheet opens with the current words. Rewording does not undo tonight's keeping. Emptied on purpose, the vow is let go and the page returns to choosing one.
- **Making a vow** (first time, or when replacing): hold the ring and speak -> on-device transcription -> the user reads and may edit the text -> a second hold seals it. Never seal a transcript the user has not seen. Picking a suggested vow or typing is always available.
- **Voice is optional.** Ask for microphone and speech permission only at the first vow, after the paywall. If denied, everything still works: vows are picked or typed, nightly words are simply left unsaid, and the ripples follow hold duration.
- **Tonight's words**: spoken while holding the seal, shown live as they are heard, then let go. Only the most recent night's transcript is kept on the device, overwritten the next night; v1 neither shows it again nor responds to it; in v2 an LLM will.
- **One vow at a time.** Store only the current vow. Replacing it is a deliberate, confirmed act on the card back, and the old vow is gone. **Never build a history, log, or archive of vows or of nightly words.**
- The evening ends on the Sanctuary. There is no next screen.

## 4. Safety
- A support entry (`988` / `741741`) is always reachable from Settings.
- v1 checks spoken or written text (vows, nightly words, and Ward text) against an on-device keyword list; on a match, ritual mechanics pause and the app switches to a calm Raw Xuan Paper (`#F3EFE6`) grounding breath view with the helpline information.
- When an LLM is introduced (v2), its responses must carry `"is_crisis": boolean` and trigger the same view.

## 5. Scope
- **v1**: Reveal (once), Paywall, the book's three leaves (Compass with the Ward, Sanctuary, Keeper), and a Settings sheet. Nothing else.
- **v2 (not started)**: an LLM that responds to the user's nightly words and personalizes mirrors and readings. Do not build UI for it in v1.
- `ios/` is the app: all logic and UI live in the `StillburnKit` Swift package (buildable and testable with `ios/test.sh`, no Xcode needed); the Xcode app target is a thin shell. Read `ios/README.md` before touching it.
- `prototype/` is a clickable web prototype of the overall layout. Its copy is placeholder and it is not the base for the iOS app; `prototype/legacy/` is an older sketch that does not run.
