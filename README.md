# Stillburn

**Stillburn** is an iOS psychological grounding and daily ritual app built for the **US & Tier-1 Western market (ages 20–35)** under a Singapore Apple Developer entity. It pairs a deterministic birth-year tradition (birth date -> zodiac year -> **8 Natal Guardians**) with museum-grade dark lacquer craft and one evening path across three screens: a Compass that reads today's sky against your birth year, a paper Ward you burn, and a Sanctuary where you keep your vow.

**Status**: product framework settled; layout prototype in `prototype/`; iOS app under way in `ios/` — core and the Sanctuary screen are built, Compass and Ward are placeholders. v1 runs fully on-device (no server, no account, no LLM).

## Repository Contents (Multi-Agent Ready)

- [`docs/v1-core-framework.md`](./docs/v1-core-framework.md) — **Start here.** v1 scope, confirmed decisions, the daily loop, and the v2 roadmap (in Chinese). Wins over every other document.
- [`AGENTS.md`](./AGENTS.md) — Hard design, copy, language (strictly English + subtle Sanskrit, zero Chinese in UI), material palette, and safety guardrails for AI coding & design agents.
- [`docs/business-and-gtm-plan.md`](./docs/business-and-gtm-plan.md) — Commercial positioning (*"Clear Before You Call"*), US 20–35 audience segmentation, RevenueCat pricing & unit economics (`First 10-Minute Conversion`), and TikTok/Reels user acquisition playbook.
- [`docs/product-and-ui-spec.md`](./docs/product-and-ui-spec.md) — The three screens in brief, the 5-layer card backplate typographic spec, and the LLM JSON contract parked for v2.
- [`data/guardians.json`](./data/guardians.json) — Canonical structured dataset for all **8 Natal Guardians** (`Sahasrabhuja`, `Ākāśagarbha`, `Mañjuśrī`, `Samantabhadra`, `Mahāsthāmaprāpta`, `Vairocana`, `Acala`, `Amitābha`), including Zodiac mappings, Devanagari & IAST Sanskrit, Bīja seed syllables, finalized 2-sentence psychological mirrors, heart mantras, and woodblock art prompts. The file itself lives in `ios/StillburnKit/Sources/StillburnKit/Resources/`; `data/guardians.json` is a symlink to it.
- [`ios/`](./ios/) — The iOS app: a thin Xcode app target over the `StillburnKit` Swift package (core logic, design system, onboarding, Sanctuary). See its README for layout, commands, and what is not yet verified.
- [`prototype/`](./prototype/) — Clickable web prototype of the overall layout: reveal flow, paywall, and the three screens (Compass, Ward, Sanctuary). See its README to run it. `prototype/legacy/` is the earlier sketch and does not run.
- [`assets/guardians/`](./assets/guardians/) — The 8 Guardian woodblock plates (symlinks to the copies bundled in the iOS package) and a table of which is which.
