# Stillburn — Product Architecture & UI Specification

Scope and product decisions live in [`v1-core-framework.md`](./v1-core-framework.md). This file holds the detailed UI specs for v1, and the LLM contract parked for v2.

## 1. Product Overview
- **Brand**: `Stillburn` — quiet endurance paired with burning inner intent.
- **v1 — three screens, fully on-device** (layout in `prototype/`):
  - *I · Compass*: beyond-viewport Urushi & Raden astrolabe — an outer ring of the 28 lodges and an inner ring of the 12 branches, pannable and zoomable. The natal branch sits fixed at the top, the day's branch moves, and the vector between them shows one of six relations (Return, Clash, Accord, Tailwind, Undertow, Still Air). A reading panel below carries the relation's name, two sentences, and the lodge of the day.
  - *II · Ward*: fibrous Xuan paper talisman with the Guardian's Bīja in a cinnabar seal; the user writes a few words and holds to burn it upward from the bottom edge (ember line, char band, sparks cooling to ash).
  - *III · Sanctuary*: the Natal Guardian card — wipe the dust, hold and speak to keep the one vow.
- **v2 (not started)**: *LLM response to the user's nightly words*, and *LLM-personalized mirrors and readings* (contract in §3; to be extended for nightly responses).

## 2. Reversible Shrine Card — 5-Layer Backplate Typography Spec
On `#0D0E12` Night Urushi lacquer, the 180° card backplate enforces a strict 5-step optical hierarchy:

1. **L1 · Top Natal Meta**: `JetBrains Mono` `9.5px`, uppercase, `letter-spacing: 0.18em`, `#C9E7E2` at `55%` opacity (e.g., `NATAL GUARDIAN · OX & TIGER`) + `28x28px` text-free flip button.
2. **L2 · Raden Bīja Medallion**: `64x64px` hairline circle (`#C9E7E2` at `30%` opacity), centered `Noto Serif Devanagari` `28px` (`#F3EFE6` at `92%` opacity), `24px` vertical breathing space above and below.
3. **L3 · Archetype Name & Poetic Epithet**:
   - Name: `Cormorant Garamond` `28px` Regular (`#F3EFE6` `100%`)
   - Epithet: `Cormorant Garamond` `15px` Italic (`#C9E7E2` `72%`), metaphorical & non-dogmatic.
4. **L4 · Mirror**: `Inter` Light (`300`) `13px`, `line-height: 1.78`, `#F3EFE6` at `72%` opacity, max-width `276px`.
   - **Hard cap**: Strictly **2 sentences (32–40 words)**.
   - Sentence 1 names the *shadow defense / cognitive friction*; Sentence 2 names the *grounded shift*.
5. **L5 · Heart Mantra & Current Vow**:
   - `1px` top hairline (`#F3EFE6` at `8%` opacity).
   - Micro-label `HEART MANTRA` (`JetBrains Mono` `8.5px`, `32%` opacity) + lowercase IAST mantra (`Cormorant Garamond Italic` `14.5px`, `<= 28` chars single-line).
   - `SEALED VOW` block (`#C8372D` label + the user's current vow) appears **only** once a vow exists. Long-press on it starts the confirmed replace-vow flow. There is only ever one vow; no history.
   - Beneath it, `LAST SPOKEN` (same micro-label style) + the most recent night's transcribed words (`Inter` Light `12px`, `60%` opacity, max 3 lines, truncated). Overwritten each night.

## 3. Backend LLM Strict JSON Contract (v2 — not used in v1)
```json
{
  "system_instruction": "You are the Stillburn reflection engine. Reflect the user's stated bottleneck or intention against their Natal Guardian. Strip all toxic positivity, spiritual bypass, and preachy platitudes. Output strictly valid JSON.",
  "response_schema": {
    "reflection": {
      "elemental_root": "string",
      "mirror": "string (2 concise sentences max)"
    },
    "intention_vow": {
      "condensed_affirmation": "string (first-person active commitment, <= 16 words)",
      "patron_key": "sahasrabhuja | akasagarbha | manjushri | samantabhadra | mahasthamaprapta | vairocana | acala | amitabha"
    },
    "is_crisis": false
  }
}
```
