# Stillburn Layout Prototype

A clickable web prototype of the overall layout: the reveal flow, the paywall, and the three screens of the app. It exists to judge structure and tone, not to be ported — the iOS app will be built separately.

## Run

```bash
python3 -m http.server 8765 --directory ..
```

Then open `http://localhost:8765/prototype/`. It must be served from the repository root because it reads `../data/guardians.json`.

On a desktop-width window a reviewer rail (in Chinese) sits to the left of the phone: jump to any step, move the simulated date, or let a night pass. The rail is not part of the app UI. Append `#1`, `#2`, `#3`, `#birth`, `#question`, `#reveal` or `#paywall` to the URL to open a step directly.

## What is in it

| Step | What it shows |
| :--- | :--- |
| Birth → One question → Reveal | Date, one question, wipe the dust to reveal the Guardian, turn the card to read the mirror |
| Paywall | The three screens as the offer; yearly and weekly plans |
| I · Compass | Astrolabe of 28 lodges and 12 branches, the day read against the natal year, pan / pinch / double-tap |
| II · Ward | Xuan paper talisman: name it, hold to burn from the bottom up |
| III · Sanctuary | Wipe the dust, make or keep the one vow, card back with mirror, mantra, vow and last spoken words |

## What is real and what is not

- **Real**: zodiac year by Lunar New Year (1980–2010 only), the day's earthly branch, the relation between the two (clash, accord, and so on), state kept in `localStorage`.
- **Not verified**: the lodge of the day. Its weekday lock is right, but which of the four possible phases is correct has not been checked against an almanac.
- **Placeholder**: every line of copy in `js/content.js`, the procedural woodcut that stands in for the eight plates, and the paywall (any tap enters the app).
- **Voice**: uses the browser's speech recognition where it exists, which is not on-device. Where it fails, pick a suggested vow or write one.
- **Not built**: settings, the support / grounding view, notifications.

`legacy/` holds the earlier single-screen sketch. It does not run.
