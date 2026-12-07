# Stillburn

**Stillburn** is an iOS psychological grounding and intention-setting app designed for Western young adults (ages 20–35), bridging Eastern natal metaphysics with tactile, non-preachy daily rituals.

## Repository Structure (Agent-Ready)

- `AGENTS.md` — Strict design, tone, language, and interaction rules for coding & design agents.
- `docs/product-and-ui-spec.md` — Retrieved core product architecture, material color tokens, 5-layer reversible card typography spec, and `is_crisis` circuit-breaker JSON contract.
- `data/guardians.json` — Canonical structured dataset for all **8 Natal Guardian Archetypes** (Zodiac mapping, Devanagari & IAST Sanskrit, Bīja seed syllables, finalized 2-sentence psychological mirrors, heart mantras, and woodblock art prompts).
- `prototype/index.html` — Self-contained interactive Sanctuary UI prototype featuring the 180° 3D reversible shrine card, direct finger-wipe dust clearing, direct censer tap incense offering, and hold-to-whisper voice vow sealing (auto-loads `../assets/guardians/<key>.jpg` with procedural woodcut fallback).
- `assets/guardians/` — Target directory for the 8 high-contrast `#0B0C0E` classical woodblock relief `.jpg` artworks (`sahasrabhuja.jpg`, `akasagarbha.jpg`, `manjushri.jpg`, `samantabhadra.jpg`, `mahasthamaprapta.jpg`, `vairocana.jpg`, `acala.jpg`, `amitabha.jpg`).
