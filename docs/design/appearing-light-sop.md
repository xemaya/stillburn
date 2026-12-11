# Appearing light: SOP

How a Guardian's light is made for its first appearing ("现身"), and how it is checked before
the owner sees it. Every rule here comes from something the owner rejected or approved; the
reasons are given so the next light does not have to learn them again.

The two approved lights are the reference: **The Bright Sword** (`manjushri`) and **The Sky
Vault** (`akasagarbha`). When in doubt, do what they do.

## What the owner has ruled

| Ruled | Why |
|---|---|
| The light comes **out of the card's own engraving**: its cut lines turn gold from inside, then settle back to silver. | The light must belong to the Guardian. Effects laid on top of the card (a diagonal "sword slash", light painted around it) read as cheap. |
| It starts at **the Guardian's own attribute** on the card: the sword, the halo, the flames. | That is what makes each one that Guardian's light and no one else's. |
| **No point of light at the brow** (`export const point = false`). | The brow point was the old, generic opening. |
| The card has **no ground**: `img/plates/<key>.png` is the engraving on a transparent ground. | A black card under a backlight is a **lightbox**. Nothing may ever draw a rectangle around the card: no box shadow, no glow clipped to the box, no stars laid out along it. |
| Gold sits **in the cuts**, never as a wash over the art. | Broad pale shapes (pillars, robes, a lion) turning cream read as a sepia filter, not light. |
| The **face stays readable** and is never lit up. | The appearing shows the Guardian; it does not hide them. |
| Anything extra (stars, sparks) is **born on a line of the engraving** and moves out into the night. | The old star field was laid around the card's box and left a square hole. |
| It ends **clean**: silver card, nothing left over. | The appearing hands over to the card. |

## The parts

- `web/img/plates/<key>.png`: the card, transparent. Made from the app's plate with
  `web/lab/plate-alpha.py` (see its header). All eight exist.
- `web/js/lights/seep.js`: the engine.
  - `plateOptions(key, {...})` sets how the engraving becomes light (made once per card).
  - `seep({...})` animates the front, the hold, the halo and the settle.
  - `linePoints(plate, n, keep, rand)` gives places on the lit lines, for anything born from them.
- `web/js/lights/<key>.js`: one Guardian's light. It exports `ms` (6000–7600), `point = false`,
  `plate = true`, and a default `light({ rect, w, h, dpr, plate })` that returns
  `draw(ctx, t, fade, now)`.
- `web/lab/light.html?g=<key>&t=<0..1>`: one frozen moment, exactly as the app draws it.
  `&mod=/lab/<file>.js` draws a module under trial in its place.
- `web/lab/shoot.mjs <key> <outdir> [t ...]`: renders moments to PNG (and a sheet when there are
  12 or fewer).
- `web/lab/check_light.py`: the validator (below).

## Steps

1. **Read the card.** Open `ios/StillburnKit/Sources/StillburnKit/Resources/Plates/<key>.jpg`
   (896 × 1200).
   - Find the attribute the light starts from. Write its position as card fractions:
     `u = x / 896`, `v = y / 1200`.
   - Note what must stay dark (the face) and where the broad pale shapes are.
2. **Write the module**, starting from the nearer of the two references.
   - Use `manjushri.js` for a light that starts in an object (a blade, a lotus). Its `source`
     is a capsule from `from` to `to`.
   - Use `akasagarbha.js` for one that starts in a ring (a halo, an aureole) and sends
     something out into the night.
   - Keep everything in the module's own file. If `seep.js` needs a new option, add it with a
     default that leaves the other lights unchanged.
   - Seed any randomness (see `akasagarbha.js`). The same light must play every time.
3. **Look at it.** Render about eight moments and read every frame:
   `node web/lab/shoot.mjs <key> /tmp/<key> 0.14 0.24 0.34 0.46 0.56 0.68 0.8 0.95`
4. **Validate** until it passes: `python3 -I web/lab/check_light.py <key> --out /tmp/check-<key>`.
   - Read both sheets it writes. `<key>-light.png` is the light alone, four times brighter.
     `<key>-darks.png` is the frames with the darks stretched, where any box shows.
   - A pass is necessary, not sufficient.
5. **Eye review** by someone who did not make it, against the rubric below. Score 1–10; under 7
   goes back to step 2 with the reviewer's list.
6. **Owner.** Render a real-time video and send it:
   - 65–71 moments with `shoot.mjs`;
   - `ffmpeg -framerate 10 -i f%03d.png -vf "minterpolate=fps=30" -pix_fmt yuv420p out.mp4`.

   Only the owner approves. Record it in the table at the end.

## Validator

`python3 -I web/lab/check_light.py <key> [--mod /lab/trial.js] [--out DIR] [--keep]`

It renders 26 moments twice, once with the light and once with the card alone at the same moment
of its fade. The difference is the light itself. Exit status is 1 if anything FAILs.

| Check | Fails when |
|---|---|
| `static.*` | `point` isn't false or `plate` isn't true; `ms` is outside 6000–7600; painted layers are used; there's a bare `Math.random()`; the source has Chinese characters; or the card PNG has a ground. |
| `box.edge` | There is a step in the light right at the card's box edge, on the night side, sharper than the light's own slope beside it. |
| `box.band` | There is a straight row or column of light beside the card (a kink in its median profile). |
| `brow` | The mean light within 8 px of the brow goes above 14. |
| `face.light` / `face.dark` | The light over the face averages above 20, or the face gets brighter than 80 (or than the card's own pale face plus 10). |
| `hot` | More than 0.15% of the card's area clips to white. |
| `end` | Anything is left at the end. |
| `grooves` | The median light on the lines at the peak is below 2: it doesn't live in the cuts. |
| `panel` | The median light in the dark inside the arch at the peak is above 1.5: a lit panel. |
| `wash` | At the peak, the light on the broad pale shapes is above 6, or above 0.55 of the light on the fine lines: a sepia wash. It does not look at the moments when the front crosses them. A local check for those was tried, but the approved Manjushri measures highest of all eight there (12.5, at its lion), so the eye review covers them. |
| `bench` | The CPU cost per frame in the headless renderer has a median above 9 ms or a p90 above 15 ms. That renderer draws in software and runs about ten times slower than desktop Chrome. |
| `halo`, `pop` | WARN only: no light escapes past the art, or the total light jumps between steps. |

`python3 -I web/lab/check_light.py selftest` runs it on the approved lights, which must pass, and
on two rejected lights kept as fixtures, which must fail:
- `web/lab/fixtures/boxed-stars.js`: the old star field laid around the box, with a brow point;
- `web/lab/fixtures/washed.js`: a wash over the art.

Run the self-test after changing any threshold. If an approved light ever fails, fix the
threshold, not the approved light, and say so.

## Eye-review rubric

Score each item, then give the overall score 1–10 (7 is the bar):

1. **Belongs to the card.** At every moment the light reads as coming out of the engraving. Look
   at the darks-stretched sheet: there must be no box, no straight edge, no panel inside the arch.
2. **The attribute leads.** The first thing lit is the Guardian's own attribute, alone, before the
   rest, and visibly kindling on screen: it shows by about t 0.14 while the card is still a ghost,
   and is still gathering at about 0.25 (not finished before anything shows, nor late after the card
   has faded in). It must not be
   a point at the brow, and not a white hot spot. Nothing it sends out may outshine it while it is
   still gathering. A white glint is fine later, as The Sky Vault's stars are, but not from a spark
   born before the source has its strength.
3. **Gold in the grooves.** Fine lines carry it. Broad pale shapes stay silver at **every** moment,
   above all while the front crosses them (the validator only measures the peak, and cannot tell a
   wash from the approved front by numbers: check by eye). The source stays the brightest, goldest
   place through the peak.
4. **The face.** Readable at every moment, never lit.
5. **The walk.** One continuous front moving out from the source, not patches lighting at random.
6. **The breath.** The halo hugs the art (arch, figure), never the box, and breathes once. It is
   even on both sides unless it leans toward the source on purpose. The far bloom follows the
   card's own brightness, so a paler pillar on one side makes it look lit from that side. Measure
   mirrored points outside the art, and mirror-average the bloom if they differ by more than about
   1.1 times.
7. **What it sends out** (if anything): born on the lines, and you can see it leave them; going out
   and up, never falling like dust; not clumped; not cut off at the screen edge. Sparse and quiet,
   as in The Sky Vault. A fan of beams behind the gate reads as a stock sunburst laid on top, and
   specks of 1–2 px read as dust: neither passes.
8. **The end.** It settles calmly to the silver card, with nothing left over.

## Status

| Guardian | Key | Starts from | Status |
|---|---|---|---|
| The Bright Sword | `manjushri` | the blade, tip to hilt | approved 2026-12-09 |
| The Sky Vault | `akasagarbha` | the round halo behind the head; stars rise from the lines | approved 2026-12-09 |
| The Immovable | `acala` | the flame aureole, climbing from its lowest flames; embers rise from the flames | approved 2026-12-09 |
| Infinite Light | `amitabha` | the lotus in his joined hands; slow, even reach, nothing sent out | approved 2026-12-09 |
| The Great Sun | `vairocana` | the sun disk, centre out along its rays; nothing sent out (no open dark beside the rays) | approved 2026-12-09 |
| The All-Good | `samantabhadra` | the lotus in his raised hand; motes rise from its petals | approved 2026-12-09 |
| Great Strength | `mahasthamaprapta` | the lotus bud, then down its stem to the hand; a few motes | approved 2026-12-09 |
| Thousand Arms | `sahasrabhuja` | the joined palms, out along the sleeves, then arm by arm around the ring | approved 2026-12-09 |

What the six taught, now in the rubric above: every first version (all scored 5–6) let the source
lose its lead by the peak, washed the broad pale shapes as the front crossed them, and sent out
specks that read as dust. Two retimes then lit the source only after the card had faded in.
