// The Bright Sword: light catches in the grooves of the blade in his hand, running from the tip down
// to the hilt; from the blade it walks out through the whole engraving, the deepest cuts turning
// gold, breathes once past the card into the dark, and settles back to silver. No point at the brow:
// the sword is where it begins, and even the sword never becomes a point of light of its own.

import { plateOptions, seep } from './seep.js';

export const ms = 6400;
export const point = false;
export const plate = true;

// The blade on the card (fractions of the card): tip, and where it meets the guard.
const TIP = [0.397, 0.235];
const HILT = [0.39, 0.49];
// The front sets out from the middle of the blade.
const MID = [0.394, 0.38];

// The engraving's light: only its carved ridges carry gold (the broad light shapes of the pillars,
// the robe and the lion stay silver), the lion's big shapes low on the card held back, and a halo
// that escapes from the cuts nearest the sword, never filling the arch or lying under the plinth.
plateOptions('manjushri', {
  cut: [0.45, 0.9],
  curve: 1.8,
  ridge: [0.02, 0.14],
  detail: 3,
  figure: [0.5, 0.56, 0.4, 0.45],
  below: [0.62, 0.82, 0.4],
  halo: { near: 0.72, wide: 0.28, wideR: 11, from: MID, lean: 0.5, hollow: [0.14, 0.18, 0.86, 0.97], floor: 0.95, roofCap: 0.3, crown: 0.3, over: 0.35, rays: 0.7 },
});

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  return seep({
    rect, w, h, dpr, plate: engraving,
    origin: at(MID),
    reach: rect.height * 0.8,
    delay: 0.12,
    spread: 0.42,
    stretch: 1.3,
    leak: 2,
    breath: 0.3,
    fadeAt: 0.58,
    settle: 0.24,
    hold: { lines: 0.52, near: 0.07, falloff: 0.65 },
    crest: { near: 0.2, soft: 0.24 },
    swell: [0.7, 0.7],
    source: { from: TIP, to: HILT, width: 0.07, run: 0.09, alpha: 0.85, color: '255,194,122', keep: 0.6, yield: 0.8 },
  });
}
