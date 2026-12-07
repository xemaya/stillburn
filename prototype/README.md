# Stillburn Interactive Sanctuary Prototype

This folder contains the modular, zero-CJK (strictly English + subtle Sanskrit) interactive Sanctuary prototype:

- `styles.css` — Night Urushi (`#0B0C0E`), Raden mother-of-pearl (`#C9E7E2`), Raw Xuan (`#F3EFE6`), and Matte Cinnabar (`#C8372D`) styling + 180-degree 3D card flip transitions.
- `app.js` — Complete self-mounting Sanctuary state machine, 8-Guardian woodcut renderer (with automatic detection of `../assets/guardians/<key>.jpg`), direct finger-wipe dust mask, censer sandalwood smoke simulation, and hold-to-whisper voice vow sealing.

## Quick Run
Create a minimal `index.html` in this folder (linking Google Fonts `Cormorant Garamond`, `Inter`, `JetBrains Mono`, `Noto Serif Devanagari`, `./styles.css`, and `./app.js`) and serve locally via `python3 -m http.server 8000`. `app.js` automatically mounts the full Sanctuary DOM if `#appShell` is not yet present.
