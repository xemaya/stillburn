# AGENTS.md — Stillburn Context & Hard Guardrails

Read this file first before modifying UI, copy, shaders, or backend prompts for **Stillburn**.

## 1. Core Identity & Market Positioning
- **Product**: Stillburn (iOS mobile app, published via Singapore developer entity for the **US / Western market, ages 20–35**).
- **Concept**: Psychological grounding and daily intention anchoring built upon Eastern natal metaphysics (Solar birth date/time → Four Pillars & 8 Traditional Zodiac Guardian Bodhisattvas).
- **Tone**: Sober, restrained, literary, non-judgmental psychological mirror.
  - **NEVER** use New Age "toxic positivity" (*"the universe loves you unconditionally"*, *"high vibrations"*, *"manifest abundance"*).
  - **NEVER** use preachy religious dogma or fortune-cookie clichés.

## 2. Hard Visual & Language Rules
1. **Strictly English + Subtle Sanskrit (`Devanagari` + `IAST`) Only in User-Facing UI**:
   - **Zero Chinese characters (`[\u4e00-\u9fff]`)** anywhere in the UI, chop seals, buttons, or canvas drawings.
   - Seals and medallions use authentic Buddhist Sanskrit **Bīja seed syllables** (`ह्रीः`, `त्राः`, `धीः`, `अं`, `सः`, `वं`, `हं`).
2. **Material Palette (Urushi Lacquer, Raden, Xuan Paper & Matte Cinnabar)**:
   - **Night Urushi Base**: `#0B0C0E` to `#111215` (deep polished black lacquer sheen, not flat gray SaaS dark mode).
   - **Mother-of-Pearl / Raden (`螺钿`)**: `#C9E7E2`, `#DDD1EB`, `#EAE6DD` subtle anisotropic specular highlights on hairlines, medallions, and astrolabe tracks.
   - **Raw Xuan Paper (`生宣`)**: `#F3EFE6` / `#EBE5D8` with Pine Soot Ink `#18191C` (used for Ward parchment & Crisis circuit-breaker screen).
   - **Matte Cinnabar (`哑光朱砂`)**: `#C8372D` / `#B32821` mineral pigment, zero neon glow.
   - **Burned Ember & Ash**: `#D96B27` ember rim fading to `#2A2A2E` ash.
   - **EXPLICIT REJECTION**: Never introduce Victorian/steampunk brass gears, clockwork compasses, gold SaaS gradients, or anime/3D fantasy avatars.
3. **Typography**:
   - Display & Titles: `Cormorant Garamond` (Regular & Italic)
   - Sanskrit Devanagari: `Noto Serif Devanagari`
   - Body Copy: `Inter` (Light 300 / Regular 400)
   - Astronomical / Meta Readouts: `JetBrains Mono` (Uppercase, wide tracking)

## 3. Guardian Sanctuary Interaction Paradigm (Buttonless Direct Gestures)
- **No developer tuning HUD/sliders** in production or user prototypes.
- **Minimalist Text Density**: No percentage counters (`CLARITY 68%`), no countdown timers (`14:53`), and no rectangular action button bars (`[Wipe Dust] [Light Incense] [Make Vow]`).
- **Four Core Interactions**:
  1. **Wipe Settled Dust**: Direct finger drag/rub across the dusty woodblock shrine card (`destination-out` mask erase + pearl motes + silk brush audio).
  2. **Offer Sandalwood Incense**: Direct tap/upward flick on the censer at the foot of the shrine (`0 → 1 → 3` sticks) with fluid rising smoke that parts around finger movement/tilt.
  3. **Hold-to-Whisper Vow**: Single tactile `ॐ` cinnabar ring at the bottom; press-and-hold activates speech recognition + acoustic ripples; releasing stamps the Guardian's Sanskrit Bīja seal and sends ember sparks into the censer smoke.
  4. **180° Reversible Lore Card**: Corner flip icon rotates the shrine card `180°` in 3D space to reveal the 5-layer typographic backplate (`Natal Meta` → `Bīja Medallion` → `Title + Epithet` → `2-Sentence Psychological Mirror` → `Heart Mantra + Conditional Sealed Vow`).

## 4. Mandatory Crisis Circuit Breaker (`is_crisis`)
- Backend LLM responses must enforce strict JSON schema output including `"is_crisis": boolean`.
- Whenever acute distress, self-harm, or suicidal ideation is detected (`"is_crisis": true`), **all metaphysical projection and ritual mechanics halt immediately**, switching to an unadorned Raw Xuan Paper (`#F3EFE6`) grounding breath view with direct **US 988 Suicide & Crisis Lifeline** (`tel:988`) and **Crisis Text Line** (`HOME` to `741741`) links.
