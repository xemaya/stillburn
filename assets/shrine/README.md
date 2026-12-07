# Sanctuary objects

The incense burner and the seal that stand under the Guardian. Generated images
(gpt-image-2.5, 7 Dec 2026); the prompts are in `prompts.json`.

| Raw | Used as |
|---|---|
| `raw/censer-1.jpg` | `censer.png` — bronze tripod burner with its stick, cut out |
| `raw/censer-2.jpg` | not used — low gilt bowl, kept as the alternative |
| `raw/seal-1.jpg` | `seal.png` — cinnabar seal with a carved cloud rim |
| `raw/seal-2.jpg` | not used — plain rim, kept as the alternative |

Rebuild the bundled files:

    python3 -I assets/shrine/process_shrine.py assets/shrine/raw ios/StillburnKit/Sources/StillburnKit/Resources/Sanctuary
