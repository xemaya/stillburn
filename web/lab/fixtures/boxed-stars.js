// A negative control for the validator (lab/check_light.py): the rejected Akasagarbha light, painted
// layers laid out around the card box, with a point at the brow. Must FAIL. Run:
//   python3 -I lab/check_light.py akasagarbha --mod /lab/fixtures/boxed-stars.js

// Womb of Space: the empty dark around the card fills with stars, nearest the brow first, until it is
// a clear night sky. Then space keeps breathing out from the brow, each star twinkles on its own, and
// at the end the sky folds back into the dark behind the guardian.

import { WARM, bandMask, wipeMask, clamp01, ease, easeInOut, glow, ray, ringMask, scratch, wobble } from '/js/lights/paint.js';
import { drawLayer, placeLayer } from '/lab/fixtures/layers.js';

export const ms = 7000;

// The big four-point stars, in layer px: [layer, x, y]. They get their own glint, each on its own phase.
const STARS = [
  [0, 519, 192], [0, 255, 227], [0, 735, 263], [0, 192, 423], [0, 848, 537],
  [0, 160, 840], [0, 853, 903], [0, 348, 1140], [0, 600, 1170],
  [1, 680, 255], [1, 160, 497], [1, 858, 820], [1, 287, 1112],
];

const FEATHER = 140; // the front: a visible edge, not a dissolve
const RIPPLE = 8; // ms per px of a breath of space going out from the brow

export default function light({ o, reach, rect, w, h, dpr, layers }) {
  const p = placeLayer(rect);
  const [a, b2] = layers;
  const buf = scratch(w, h, dpr);
  const R = 0.6 * reach; // where the painted stars end
  const stars = STARS.map(([l, x, y], i) => {
    const q = p.at(x, y);
    return { dx: q.x - o.x, dy: q.y - o.y, d: Math.hypot(q.x - o.x, q.y - o.y), seed: i * 1.7, l };
  });
  // Below the card the painting runs out; the other sky, lowered, carries the night to the bottom edge.
  const low = { ...p, y: p.y + 300 * p.s };
  const lowFrom = { x: 0, y: h };
  const lowTo = { x: 0, y: rect.bottom + 90 };
  const lowLen = Math.max(1, h - lowTo.y);
  // When the first breath leaves the brow: once the front is well past the card.
  const born = 0.34 * ms;
  return (ctx, t, fade, now) => {
    if (!a) return;
    const grow = easeInOut(clamp01((t - 0.05) / 0.45));
    // Going out: the far stars first, the gold dust by the card last.
    const out = fade < 1 ? 0.4 + 0.6 * ease(fade) : 1;
    const r = R * grow * out + FEATHER * (1 - grow);
    const inner = Math.max(0, r - FEATHER);
    const reveal = (d) => clamp01((r - d) / FEATHER);
    // The halo never leads the card's own fade-up.
    const gate = ease(clamp01((t - 0.08) / 0.3));
    const alpha = gate * Math.pow(fade, 0.8);
    if (alpha <= 0.003) return;
    // A slow dolly out from the brow: the night keeps opening.
    const sc = 1 + 0.02 * t;
    const revealMask = (b) => bandMask(b, o, [[0, 1], [inner, 1], [r, 0]], w, h);

    // The sky itself, steady, so the gold aura never pumps.
    buf.add(ctx, alpha, (b) => drawLayer(b, a, p, 0.95, sc, o), revealMask);

    // The other sky only where space is moving: the front as it is born (stars flare as it passes),
    // then a slow breath going out from the brow again and again.
    let rr;
    let ra = 0;
    let rw = 70;
    if (b2) {
      if (grow < 1) {
        rr = r - 60;
        ra = 0.5 * (1 - grow * grow);
      }
      if (now > born) {
        const br = ((now - born) / RIPPLE) % R;
        const ba = 0.55 * clamp01((now - born) / 400) * clamp01((R - br) / 120);
        if (ba > ra) { rr = br; ra = ba; rw = 110; }
      }
      if (rr !== undefined && ra > 0.01) {
        buf.add(ctx, ra * alpha, (b) => drawLayer(b, b2, p, 1, sc, o), (b) => {
          ringMask(b, o, rr, rw, w, h);
          revealMask(b);
        });
      }
    }

    const ringAt = (d) => (rr === undefined ? 0 : clamp01(1 - Math.abs(d - rr) / rw) * clamp01(ra / 0.4));

    // The gold dust tight around the card, twice: it wraps all four sides, as in the painting.
    buf.add(ctx, 0.3 * alpha, (b) => drawLayer(b, a, p, 1, sc, o), (b) => bandMask(b, o, [[0, 1], [200, 1], [320, 0]], w, h));

    if (b2 && lowLen > 40) {
      buf.add(ctx, 0.3 * alpha * grow, (b) => drawLayer(b, b2, low, 1, sc, o), (b) => {
        wipeMask(b, lowFrom, lowTo, lowLen * 0.35, lowLen * 0.65, w, h);
        bandMask(b, o, [[0, 1], [inner * 1.25, 1], [r * 1.25, 0]], w, h);
      });
    }

    // Each big star twinkles on its own; the other sky's only while a breath passes over it.
    const s = p.s;
    for (const st of stars) {
      let v = reveal(st.d * sc);
      if (st.l) v *= ringAt(st.d * sc);
      if (v <= 0) continue;
      const k = wobble(now, st.seed);
      const x = o.x + st.dx * sc;
      const y = o.y + st.dy * sc;
      const g = alpha * v;
      glow(ctx, x, y, 14 * s * (0.5 + k), WARM, 0.35 * g * k);
      const len = (10 + 14 * k) * s;
      const ra = 0.55 * g * k * k;
      for (let j = 0; j < 4; j++) ray(ctx, x, y, (j * Math.PI) / 2, len, 0.6, ra);
    }
  };
}
