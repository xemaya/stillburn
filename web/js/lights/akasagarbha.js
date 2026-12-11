// Womb of Space: the light wakes in the round halo behind his head and seeps out through the whole
// engraving; wherever it passes, stars rise out of the cut lines themselves and drift off into the
// night, a few of them large and glinting. Then the gold settles back to silver and the stars go out,
// the farthest last. No point at the brow, and nothing laid out around the card's box: every star is
// born on a line of the engraving.

import { WARM, bandMask, clamp01, dot, ease, easeInOut, glow, ray, scratch, wobble } from './paint.js';
import { linePoints, placePlate, plateOptions, seep } from './seep.js';

export const ms = 7000;
export const point = false;
export const plate = true;

// The round halo behind his head (card fractions; its radii in card heights). It wakes first, as a ring.
const HALO = [0.5, 0.29];
const RING = [0.09, 0.135];
// The face stays clear of stars.
const FACE = [0.5, 0.36, 0.1, 0.09];

const DELAY = 0.1;
const SPREAD = 0.5;
const FADE_AT = 0.64;

plateOptions('akasagarbha', {
  cut: [0.45, 0.9],
  curve: 1.8,
  ridge: [0.04, 0.18],
  detail: 3,
  figure: [0.5, 0.5, 0.36, 0.45],
  // His broad pale robes must not turn into one warm mass: they are held back low on the card.
  below: [0.55, 0.85, 0.45],
  // The halo stays near the head and the roof and dies down the pillars, so it never traces a box.
  halo: { near: 0.5, wide: 0.5, wideR: 11, from: HALO, lean: 0.8, hollow: [0.14, 0.2, 0.86, 0.97], floor: 0.6, roofCap: 0.3, crown: 0.3, over: 0.35, rays: 0.5 },
});

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const o = at(HALO);
  const reach = rect.height * 0.85;
  const base = seep({
    rect, w, h, dpr, plate: engraving,
    origin: o,
    reach,
    delay: DELAY,
    spread: SPREAD,
    stretch: 1,
    leak: 1.2,
    fadeAt: FADE_AT,
    settle: 0.3,
    hold: { lines: 0.36, near: 0.07, falloff: 0.65 },
    crest: { near: 0.2, soft: 0.22 },
    swell: [0.7, 0.7],
  });

  // The stars: each on a line of the engraving, away from the face; the same sky every time.
  let seed = 7;
  const rand = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let q = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q;
    return ((q ^ (q >>> 14)) >>> 0) / 4294967296;
  };
  // The roof's dense lines would send up a plume of them: only a few start there.
  const free = (u, v) => ((u - FACE[0]) / FACE[2]) ** 2 + ((v - FACE[1]) / FACE[3]) ** 2 > 1 && v < 0.96
    && (v > 0.17 || rand() < 0.12);
  const s = rect.width / 330; // sizes are tuned on a 330px card
  // They rise away from the middle of the figure and upward, like sparks into a night sky: never down.
  const mid = at([0.5, 0.58]);
  const pad = 24 * s;
  const glints = [];
  const stars = linePoints(engraving, 170, free, rand).map(([u, v], i) => {
    const p = at([u, v]);
    let ux = p.x - mid.x;
    let uy = p.y - mid.y;
    const m = Math.hypot(ux, uy) || 1;
    ux /= m;
    uy = Math.min(uy / m - 0.55, -0.3);
    const roof = v <= 0.17;
    const turn = (rand() - 0.5) * (roof ? 2.2 : 0.7);
    const c = Math.cos(turn);
    const sn = Math.sin(turn);
    const n = Math.hypot(ux, uy) || 1;
    const dx = (ux * c - uy * sn) / n;
    const dy = Math.min((ux * sn + uy * c) / n, 0);
    // The big glints stand apart from each other, high on the card.
    const big = glints.length < 12 && v < 0.6 && glints.every((g) => Math.hypot(g.x - p.x, g.y - p.y) > 70 * s);
    if (big) glints.push(p);
    const far = big || rand() < 0.4;
    let go = (far ? 110 + rand() * 150 : 16 + rand() * 50) * s * (v > 0.7 ? 0.4 : 1) * (roof ? 0.5 : 1);
    // Never off the screen: a star that would leave it travels less.
    const ex = p.x + dx * go;
    const ey = p.y + dy * go;
    if (ex < pad) go *= Math.max(0, (p.x - pad) / Math.max(1, p.x - ex));
    if (ex > w - pad) go *= Math.max(0, (w - pad - p.x) / Math.max(1, ex - p.x));
    if (ey < pad) go *= Math.max(0, (p.y - pad) / Math.max(1, p.y - ey));
    return {
      x: p.x, y: p.y, d: Math.hypot(p.x - o.x, p.y - o.y),
      ux: dx, uy: dy, go, big,
      r: (0.7 + rand() * 0.9) * s,
      seed: i * 1.37,
      late: rand() * 0.08,
    };
  });
  // The ring wakes on its own before the light leaves it.
  const P = placePlate(engraving, rect);
  const buf = scratch(w, h, dpr);
  const ri = RING[0] * rect.height;
  const ro = RING[1] * rect.height;
  const rs = 0.02 * rect.height;
  // The front's radius at draw-time t (as in seep()).
  const front = (t) => {
    const q = clamp01((t - DELAY) / SPREAD);
    return reach * (0.6 * q + 0.4 * easeInOut(q));
  };
  // Draw-time at which the front reaches distance d.
  const reachedAt = (d) => {
    let lo = 0;
    let hi = 1;
    for (let i = 0; i < 14; i++) {
      const m = (lo + hi) / 2;
      if (front(m) >= d) hi = m; else lo = m;
    }
    return hi;
  };
  for (const st of stars) st.born = reachedAt(st.d) + st.late;

  return (ctx, t, fade, now) => {
    const T = 0.1 + 0.9 * t;
    const wake = easeInOut(clamp01((t - 0.02) / 0.12)) * (1 - 0.6 * ease(clamp01((t - DELAY) / (SPREAD * 0.6))));
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / 0.3)) : 1;
    if (wake * settle > 0.003) {
      buf.add(ctx, 0.75 * wake * settle, (b) => {
        b.globalAlpha = 1;
        b.drawImage(engraving.lines, P.x, P.y, P.w, P.h);
        b.globalAlpha = 0.25;
        b.drawImage(engraving.near, P.x, P.y, P.w, P.h);
      }, (b) => bandMask(b, o, [[ri - rs, 0], [ri, 1], [ro, 1], [ro + rs, 0]], w, h));
    }
    base(ctx, t, fade, now);
    // The stars go out after the gold has begun to settle, the ones that went farthest last.
    for (const st of stars) {
      const age = (t - st.born) / 0.9; // share of the rest of the appearing
      if (age <= 0) continue;
      const out = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT - 0.04 * (st.go / (200 * s))) / (1 - FADE_AT - 0.06))) : 1;
      if (out <= 0.003) continue;
      const lift = ease(clamp01(age / 0.7));
      const x = st.x + st.ux * st.go * lift;
      const y = st.y + st.uy * st.go * lift;
      // Born bright out of the line, then a quiet twinkle of its own.
      const flare = 1 - ease(clamp01(age / 0.12));
      const k = wobble(now + st.seed * 900, st.seed);
      const a = clamp01(age / 0.04) * out * (0.45 + 0.55 * k + 0.6 * flare);
      if (st.big) {
        glow(ctx, x, y, (12 + 8 * k) * s, WARM, 0.38 * a);
        const len = (9 + 12 * k + 12 * flare) * s;
        for (let j = 0; j < 4; j++) ray(ctx, x, y, (j * Math.PI) / 2, len, 0.55 * s, 0.6 * a);
        dot(ctx, x, y, 1.1 * s, `rgb(${WARM})`, a);
      } else {
        glow(ctx, x, y, (4 + 4 * flare) * s, WARM, 0.45 * a);
        dot(ctx, x, y, st.r, `rgb(${WARM})`, 0.85 * a);
      }
    }
  };
}
