// A negative control for the validator (lab/check_light.py): the engraving's light as one warm wash
// over the art and the dark between its lines (a near bloom far too strong). Must FAIL the wash check.
// Run: python3 -I lab/check_light.py manjushri --mod /lab/fixtures/washed.js
import { seep } from '/js/lights/seep.js';

export const ms = 6400;
export const point = false;
export const plate = true;

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  return seep({
    rect, w, h, dpr, plate: engraving,
    origin: { x: rect.left + rect.width * 0.5, y: rect.top + rect.height * 0.4 },
    reach: rect.height * 0.9, delay: 0.05, spread: 0.45, leak: 1, fadeAt: 0.66,
    hold: { lines: 0.6, near: 1, falloff: 0 },
  });
}
