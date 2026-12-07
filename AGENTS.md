# AGENTS.md — Stillburn Context & Hard Guardrails

Read this file first before modifying UI, copy, shaders, or data for **Stillburn**.
Scope and product decisions live in [`docs/v1-core-framework.md`](./docs/v1-core-framework.md); when anything conflicts, that file wins.

## 1. Core Identity
- **Product**: Stillburn — an iOS app for the **US & Tier-1 English market, ages 20–35**.
- **Who it is for, and how it is framed**: young people in the US and Europe with mild, everyday anxiety. They do not know East Asian calendar ideas (a "natal year", earthly branches, lodges), but they do know roughly what a **zodiac sign** and a **guardian** are. To them Stillburn is exactly that — a sign, a Guardian and a daily reading — with an older, more mysterious Eastern flavour. Every screen and every line of copy starts from "your sign", "your Guardian", "today's reading". The calendar math is a hidden engine that makes each day different; **never ask the user to learn or decode it**. The mystique comes from material and imagery, not from unfamiliar terms.
- **One line**: one path each evening — read today's sky, burn what clings, then keep your vow before your Guardian.
- **Concept**: birth date -> zodiac year -> one of **8 Natal Guardians**, with three screens: **I · Compass** (see), **II · Ward** (clear), **III · Sanctuary** (keep). *Clear Before You Call* = Ward before vow. Compass and Ward are why people pay; Sanctuary is why they return.
- **v1 runs fully on-device**: no server, no account, no LLM. Speech recognition is on-device only; audio is never stored or uploaded. The only external dependency is subscriptions (RevenueCat).
- **Tone**: Sober, restrained, literary, non-judgmental mirror.
  - **NEVER** use New Age "toxic positivity" (*"the universe loves you unconditionally"*, *"high vibrations"*, *"manifest abundance"*).
  - **NEVER** use preachy dogma or fortune-cookie clichés.
  - **NEVER** say *diagnosis* in user-facing copy; say *mirror*, *reflection*, or *reading*.
  - **NEVER** predict. A Compass reading says how to stand in the day, not what will happen.
- **Do not claim "Four Pillars"** anywhere. Only the zodiac year, the day's earthly branch, and the lodge of the day are computed — all deterministic calendar math, on-device.
- **Origin**: the 8 Guardians come from the East Asian birth-year guardian tradition. Acknowledge this in Terms, About, and the store description only — never foreground it in onboarding or in the three screens.

## 2. Hard Visual & Language Rules
1. **Strictly English + Subtle Sanskrit (`Devanagari` + `IAST`) Only in User-Facing UI**:
   - **Zero Chinese characters (`[一-鿿]`)** anywhere in the UI, seals, buttons, or canvas drawings.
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
- **Navigation**: a hairline index of three roman numerals (`I` `II` `III`) at the bottom. The evening path runs I -> II -> III through a single italic text link on each screen, but any screen can be opened directly. Never force the order.
- **I · Compass**: an astrolabe larger than the viewport — pan with one finger, pinch to zoom, double-tap to recentre. The natal branch is fixed at the top; the day's branch moves; the line between them shows the relation (a clash is a cinnabar line through the centre). Below it: the relation's name, a two-sentence reading, and the lodge of the day.
- **II · Ward**: one Xuan paper talisman. Tap to write a few words (keyboard, not voice); the prompt comes from the day's relation. Press-and-hold burns it from the bottom up; releasing pauses the burn, it never un-burns. Nothing written on a Ward is stored.
- **III · Sanctuary** is exactly two gestures:
  1. **Wipe Settled Dust**: direct finger drag across the dusty shrine card. Dust depth reflects time since the last ritual. Never show it as a number.
  2. **Hold to Keep the Vow**: one cinnabar ring at the bottom; press-and-hold shows the user's current vow as an anchor while they speak; what they say tonight is transcribed live beneath it and acoustic ripples follow the voice; releasing stamps the Guardian's Bīja seal. The vow is the same every night, but the words spoken around it may carry new insight. Never check whether the vow was recited verbatim, and never let tonight's words alter the vow.
- **Incense is a consequence, not a gesture**: smoke rises from the censer after the seal lands. No tapping the censer, no stick count.
- **Flip** is navigation, not ritual: the card rotates `180°` to its typographic back (`Natal Meta` -> `Bīja Medallion` -> `Title + Epithet` -> `2-Sentence Mirror` -> `Heart Mantra + Current Vow`).
- **Making a vow** (first time, or when replacing): hold the ring and speak -> on-device transcription -> the user reads and may edit the text -> a second hold seals it. Never seal a transcript the user has not seen. Picking a suggested vow or typing is always available.
- **Voice is optional.** Ask for microphone and speech permission only at the first vow, after the paywall. If denied, everything still works: vows are picked or typed, nightly words may be typed or left unsaid, and the ripples follow hold duration.
- **Tonight's words**: keep only the most recent night's transcript, overwritten the next night, shown on the card back beneath the vow. v1 does not respond to it; in v2 an LLM will.
- **One vow at a time.** Store only the current vow. Replacing it is a deliberate, confirmed act on the card back, and the old vow is gone. **Never build a history, log, or archive of vows or of nightly words.**
- The evening ends on the Sanctuary. There is no next screen.

## 4. Safety
- A support entry (`988` / `741741`) is always reachable from Settings.
- v1 checks spoken or written text (vows, nightly words, and Ward text) against an on-device keyword list; on a match, ritual mechanics pause and the app switches to a calm Raw Xuan Paper (`#F3EFE6`) grounding breath view with the helpline information.
- When an LLM is introduced (v2), its responses must carry `"is_crisis": boolean` and trigger the same view.

## 5. Scope
- **v1**: Reveal (once), Paywall, the three screens (Compass, Ward, Sanctuary), and a Settings sheet. Nothing else.
- **v2 (not started)**: an LLM that responds to the user's nightly words and personalizes mirrors and readings. Do not build UI for it in v1.
- `ios/` is the app: all logic and UI live in the `StillburnKit` Swift package (buildable and testable with `ios/test.sh`, no Xcode needed); the Xcode app target is a thin shell. Read `ios/README.md` before touching it.
- `prototype/` is a clickable web prototype of the overall layout. Its copy is placeholder and it is not the base for the iOS app; `prototype/legacy/` is an older sketch that does not run.
