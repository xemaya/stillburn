# Stillburn — Product Architecture & UI Specification

## 1. Product Overview & Evolution
- **Brand**: `Stillburn` — quiet endurance paired with burning inner intent.
- **Commercial Positioning**: High-margin iOS subscription app (Singapore developer entity, US 20–35 primary audience). See [`docs/business-and-gtm-plan.md`](./business-and-gtm-plan.md) for full positioning, audience segmentation, RevenueCat pricing, unit economics, and TikTok acquisition strategy.
- **Primary Focus**: **Guardian Bodhisattva Sanctuary** (natal patron shrine, daily tactile devotion, and spoken vow anchoring).
- **Secondary Modules (Under Evaluation)**:
  - *Screen I · Celestial Compass*: Beyond-viewport infinite-canvas Urushi & Raden astrolabe (28 Lunar Mansions + natal clash vectors, pannable/zoomable).
  - *Screen II · Ward & Clear*: Fibrous Xuan paper talisman with hold-to-burn upward carbonization shader (`W=3` ash conservation).

## 2. Reversible Shrine Card — 5-Layer Backplate Typography Spec
On `#0D0E12` Night Urushi lacquer, the 180° card backplate enforces a strict 5-step optical hierarchy:

1. **L1 · Top Natal Meta**: `JetBrains Mono` `9.5px`, uppercase, `letter-spacing: 0.18em`, `#C9E7E2` at `55%` opacity (e.g., `NATAL GUARDIAN · OX & TIGER`) + `28x28px` text-free flip button.
2. **L2 · Raden Bīja Medallion**: `64x64px` hairline circle (`#C9E7E2` at `30%` opacity), centered `Noto Serif Devanagari` `28px` (`#F3EFE6` at `92%` opacity), `24px` vertical breathing space above and below.
3. **L3 · Archetype Name & Poetic Epithet**:
   - Name: `Cormorant Garamond` `28px` Regular (`#F3EFE6` `100%`)
   - Epithet: `Cormorant Garamond` `15px` Italic (`#C9E7E2` `72%`), metaphorical & non-dogmatic.
4. **L4 · Psychological Mirror**: `Inter` Light (`300`) `13px`, `line-height: 1.78`, `#F3EFE6` at `72%` opacity, max-width `276px`.
   - **Hard cap**: Strictly **2 sentences (32–40 words)**.
   - Sentence 1 names the *shadow defense / cognitive friction*; Sentence 2 names the *grounded shift*.
5. **L5 · Heart Mantra & Conditional Sealed Vow**:
   - `1px` top hairline (`#F3EFE6` at `8%` opacity).
   - Micro-label `HEART MANTRA` (`JetBrains Mono` `8.5px`, `32%` opacity) + lowercase IAST mantra (`Cormorant Garamond Italic` `14.5px`, `<= 28` chars single-line).
   - `SEALED VOW` block (`#C8372D` label + user's spoken vow) appears **only** after the user records a vow.

## 3. Backend LLM Strict JSON Contract
```json
{
  "system_instruction": "You are the Stillburn psychological and natal reflection engine. Analyze the user's stated bottleneck or intention against their natal friction coordinates. Strip all toxic positivity, spiritual bypass, and preachy platitudes. Output strictly valid JSON.",
  "response_schema": {
    "friction_diagnosis": {
      "elemental_root": "string",
      "psychological_mirror": "string (2 concise sentences max)"
    },
    "intention_vow": {
      "condensed_affirmation": "string (first-person active commitment, <= 16 words)",
      "patron_key": "sahasrabhuja | akasagarbha | manjushri | samantabhadra | mahasthamaprapta | vairocana | acala | amitabha"
    },
    "is_crisis": false
  }
}
```
