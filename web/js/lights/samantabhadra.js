// The All-Good: the light opens in the lotus he holds up beside his face, from its heart out to the
// petal tips, alone. From the flower it walks down through him, the lotus seat and the white
// elephant, lighting the carved lines warmly from within, and reaches the gate last; soft motes
// leave the petals and drift up into the night, a few of them larger. Then it breathes once past
// the card and settles back to silver. His face stays dark; his pale robe and the elephant's broad
// body are brightened, never recoloured, so the lotus stays the one gold place.

import { WARM, clamp01, dot, ease, easeInOut, glow, scratch, wobble } from './paint.js';
import { linePoints, placePlate, plateOptions } from './seep.js';

export const ms = 7200;
export const point = false;
export const plate = true;

// The lotus flower in his raised hand (card fractions), and its radii (card widths, card heights).
const LOTUS = [0.641, 0.356];
const BLOOM = [0.068, 0.044];
// His face: an ellipse the light never enters (centre, radii as card fractions).
const FACE = [0.5, 0.35, 0.068, 0.07];
// His robe and lap, from the shoulders to the lotus seat (centre, radii as card fractions).
const ROBE = [0.5, 0.52, 0.24, 0.11];

const DELAY = 0.2; // draw-time the front sets out, once the lotus is open
const SPREAD = 0.46; // draw-time the front takes
const FADE_AT = 0.7; // moment of the whole appearing when it starts to settle
const SETTLE = 0.28;
// The front's centre drifts as it grows (shares of its radius): down and toward the middle of the
// card, so it goes down through the figure and the elephant before it climbs to the roof.
const DRIFT = [-0.22, 0.46];
const WIDE = 0.82; // the front is a little narrower than tall, so the pillars come last

// Only the carved ridges carry gold: the elephant's broad pale body, his robe and the lap stay
// silver, and the lines low on the card are held back. The halo escapes from the cuts nearest the
// lotus, never filling the arch.
plateOptions('samantabhadra', {
  cut: [0.47, 0.92],
  curve: 1.9,
  ridge: [0.1, 0.29],
  detail: 3,
  frame: 0.08,
  edge: 0.25,
  figure: [0.5, 0.55, 0.37, 0.45],
  below: [0.5, 0.72, 0.42],
  halo: { near: 0.6, wide: 0.4, wideR: 11, from: LOTUS, lean: 0.85, hollow: [0.15, 0.2, 0.85, 0.97], floor: 0.74, roofCap: 0.3, crown: 0.15, over: 0.12, rays: 0.7 },
});

// Seeded, so the same motes rise every time.
function rng(s) {
  let seed = s;
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let q = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q;
    return ((q ^ (q >>> 14)) >>> 0) / 4294967296;
  };
}

/** Take the face out of the engraving's light, once: soft at its edge, so no outline shows. */
function clearFace(p) {
  if (p.faceCleared) return;
  p.faceCleared = true;
  const c = { x: p.ox + p.W * FACE[0], y: p.oy + p.H * FACE[1] };
  const rx = p.W * FACE[2];
  const ry = p.H * FACE[3];
  for (const img of [p.lines, p.edge, p.near, p.far]) {
    const x = img.getContext('2d');
    x.save();
    x.globalCompositeOperation = 'destination-out';
    x.translate(c.x, c.y);
    x.scale(rx / ry, 1);
    const g = x.createRadialGradient(0, 0, 0, 0, 0, ry * 1.1);
    g.addColorStop(0, 'rgba(0,0,0,1)');
    g.addColorStop(0.6, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-ry * 1.4, -ry * 1.4, ry * 2.8, ry * 2.8);
    x.restore();
  }
  p.picks = null;
}

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  clearFace(engraving);
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const P = placePlate(engraving, rect);
  const buf = scratch(w, h, dpr);
  const o = at(LOTUS);
  const reach = rect.height * 0.78;
  const s = rect.width / 330; // sizes are tuned on a 330px card
  const put = (b, img, a) => {
    if (a <= 0.003) return;
    b.globalAlpha = Math.min(1, a);
    b.drawImage(img, P.x, P.y, P.w, P.h);
    if (a > 1) { b.globalAlpha = Math.min(1, a - 1); b.drawImage(img, P.x, P.y, P.w, P.h); }
  };

  // The lotus, made once: its lines in a deeper gold, within a soft ellipse around the flower.
  const flower = document.createElement('canvas');
  flower.width = engraving.pw;
  flower.height = engraving.ph;
  {
    const x = flower.getContext('2d');
    x.drawImage(engraving.lines, 0, 0);
    x.globalAlpha = 0.3;
    x.drawImage(engraving.near, 0, 0);
    x.globalAlpha = 1;
    x.globalCompositeOperation = 'source-in';
    x.fillStyle = 'rgb(255,200,128)';
    x.fillRect(0, 0, flower.width, flower.height);
    x.globalCompositeOperation = 'destination-in';
    const cx = engraving.ox + engraving.W * LOTUS[0];
    const cy = engraving.oy + engraving.H * LOTUS[1];
    const rx = engraving.W * BLOOM[0];
    const ry = engraving.H * BLOOM[1];
    x.translate(cx, cy);
    x.scale(rx / ry, 1);
    const g = x.createRadialGradient(0, 0, 0, 0, 0, ry * 1.3);
    g.addColorStop(0, 'rgba(0,0,0,1)');
    g.addColorStop(0.72, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-ry * 1.4, -ry * 1.4, ry * 2.8, ry * 2.8);
  }
  // The same lines in a pale warm light. His strokes are already pale: gold laid on them only
  // recolours them, so behind the front they are mostly brightened, warmly, and keep their silver.
  const warm = document.createElement('canvas');
  warm.width = engraving.pw;
  warm.height = engraving.ph;
  {
    const x = warm.getContext('2d');
    x.drawImage(engraving.lines, 0, 0);
    x.globalCompositeOperation = 'source-in';
    x.fillStyle = 'rgb(255,238,212)';
    x.fillRect(0, 0, warm.width, warm.height);
    // His robe and lap are the broadest pale strokes on the card, nearest the lotus: they keep less
    // of it, so the figure never becomes the brightest broad shape.
    const [cu, cv, ru, rv] = ROBE;
    x.globalCompositeOperation = 'destination-out';
    x.translate(engraving.ox + engraving.W * cu, engraving.oy + engraving.H * cv);
    x.scale((engraving.W * ru) / (engraving.H * rv), 1);
    const g = x.createRadialGradient(0, 0, 0, 0, 0, engraving.H * rv);
    g.addColorStop(0, 'rgba(0,0,0,0.6)');
    g.addColorStop(0.6, 'rgba(0,0,0,0.6)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-engraving.H * rv, -engraving.H * rv, engraving.H * rv * 2, engraving.H * rv * 2);
  }
  const lotusR = rect.height * BLOOM[1] * 1.3;
  const lotusK = (rect.width * BLOOM[0]) / (rect.height * BLOOM[1]);

  // The front's radius at draw-time t: sets out at once, steady through the middle, slow at the edge.
  const front = (t) => {
    const q = clamp01((t - DELAY) / SPREAD);
    return reach * (0.6 * q + 0.4 * easeInOut(q));
  };
  // A radial mask about `c`, stretched `k` times as wide as tall, over the whole screen.
  const oval = (b, c, k, stops) => {
    b.save();
    b.translate(c.x, c.y);
    b.scale(k, 1);
    const r0 = Math.max(0, stops[0][0]);
    const r1 = Math.max(r0 + 1, stops[stops.length - 1][0]);
    const g = b.createRadialGradient(0, 0, r0, 0, 0, r1);
    for (const [r, a] of stops) g.addColorStop(clamp01((r - r0) / (r1 - r0)), `rgba(0,0,0,${clamp01(a)})`);
    b.fillStyle = g;
    b.fillRect(-w / k - c.x, -h - c.y, (3 * w) / k, 3 * h);
    b.restore();
  };
  // The halo, made once: fullest about the roof, thinning steadily down the pillars and gone
  // before their feet, and held a little above the roof so it never hangs there as a lamp.
  const halo = document.createElement('canvas');
  halo.width = engraving.pw;
  halo.height = engraving.ph;
  {
    const x = halo.getContext('2d');
    x.drawImage(engraving.far, 0, 0);
    x.globalCompositeOperation = 'destination-in';
    const y = (v) => engraving.oy + engraving.H * v;
    const m = x.createLinearGradient(0, y(-0.12), 0, y(0.74));
    for (const [v, a] of [[-0.12, 0.6], [0.02, 0.85], [0.12, 1], [0.3, 0.62], [0.46, 0.3], [0.62, 0.09], [0.74, 0]]) {
      m.addColorStop((v + 0.12) / 0.86, `rgba(0,0,0,${a})`);
    }
    x.fillStyle = m;
    x.fillRect(0, 0, halo.width, halo.height);
  }
  // The front's mask for radius r, about its drifting centre.
  const shaped = (b, r, stops) => oval(b, { x: o.x + DRIFT[0] * r, y: o.y + DRIFT[1] * r }, WIDE, stops);

  // The motes: born on the lotus's own lines, rising slowly, a little sideways, never down.
  const rand = rng(11);
  const inLotus = (u, v) => (((u - LOTUS[0]) / BLOOM[0]) ** 2 + ((v - LOTUS[1]) / BLOOM[1]) ** 2 < 0.8) && v < LOTUS[1] + 0.01;
  const N = 16;
  const motes = linePoints(engraving, N, inLotus, rand).map(([u, v], i) => {
    const slot = (i * 7) % N;
    const p = at([u, v]);
    // Fanned out, not a column: each takes its own share of the arc from up-left to up-right,
    // leaning away from his face.
    const turn = -0.6 + (1.35 * (slot + rand())) / N;
    const dx = Math.sin(turn);
    const dy = -Math.cos(turn);
    let go = (110 + rand() * 170) * s;
    // Never off the screen: one that would leave it travels less.
    const pad = 24 * s;
    if (p.x + dx * go > w - pad) go = Math.max(0, (w - pad - p.x) / dx);
    if (p.x + dx * go < pad) go = Math.max(0, (p.x - pad) / -dx);
    if (p.y + dy * go < pad) go = Math.max(0, (p.y - pad) / -dy);
    return {
      x: p.x, y: p.y, dx, dy, go,
      // Born at their own moments, not in the order they fan out, so they never rise as a chain.
      born: 0.2 + (0.45 * (((i * 5 + 3) % N) + rand())) / N,
      // A few, a quarter of the arc apart, are a little larger.
      big: slot % 4 === 1,
      life: 0.5 + rand() * 0.2,
      r: (1.2 + rand() * 0.6) * s,
      sway: (rand() - 0.5) * 14 * s,
      seed: i * 1.91,
    };
  });

  return (ctx, t, _fade, now) => {
    const T = 0.1 + 0.9 * t;
    const lit = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / SETTLE)) : 1;
    if (lit <= 0.003) return;
    const q = clamp01((t - DELAY) / SPREAD);
    const g = 0.6 * q + 0.4 * easeInOut(q);
    const r = front(t);
    const soft = Math.max(24, reach * 0.18);
    const start = ease(clamp01((t - DELAY) / (SPREAD * 0.12)));
    // One breath as the front reaches the gate: the hold swells and the halo goes out past the card.
    const swell = Math.sin(Math.PI * clamp01((t - (DELAY + SPREAD * 0.7)) / (SPREAD * 0.7)));
    const out = ease(clamp01((t - (DELAY + SPREAD * 0.6)) / (SPREAD * 0.35)));
    const hold = 1 + 0.15 * swell;

    // Behind the front: the deep cuts hold a warm light, dimming toward the front's edge.
    if (start > 0) {
      const r1 = Math.max(0, r - soft * 1.2);
      const r0 = Math.min(r1, r * 0.3);
      buf.add(ctx, lit * start, (b) => { put(b, engraving.lines, 0.7 * hold); put(b, warm, 0.8 * hold); put(b, engraving.near, 0.02 * hold); },
        (b) => shaped(b, r, [[0, 1], [r0, 1], [r1, 0.55], [r, 0]]));
    }
    // The crest: where the light is passing through the grooves right now.
    if (g > 0 && g < 1) {
      const crest = 0.9 * start * (1 - ease(clamp01((g - 0.85) / 0.15)));
      buf.add(ctx, crest * lit, (b) => { put(b, engraving.edge, 1.15); put(b, warm, 0.7); put(b, engraving.near, 0.08); },
        (b) => shaped(b, r, [[r - soft * 1.6, 0], [r - soft * 0.45, 1], [r, 0]]));
    }
    // The halo: past the card's edge into the dark, once, as the front arrives at the gate.
    const early = 1 - easeInOut(clamp01((T - FADE_AT + 0.02) / 0.24));
    const far = 0.28 * 3.8 * out * (0.55 + 0.45 * swell) * early;
    put(ctx, halo, far * lit);

    // The lotus: opens from its heart to the petal tips, alone, then gives way to the rest.
    const on = ease(clamp01((t - 0.02) / 0.06));
    const open = easeInOut(clamp01((t - 0.025) / 0.2)); // the tips are reached at about page t 0.25
    const off = 1 - 0.1 * ease(clamp01((t - DELAY) / (SPREAD * 0.8)));
    buf.add(ctx, on * off * lit, (b) => put(b, flower, 1.6), open >= 1 ? null
      : (b) => oval(b, o, lotusK, [[0, 1], [lotusR * 0.7 * open, 1], [lotusR * (0.7 * open + 0.3), 0]]));

    // The motes: born bright out of a petal, then a quiet glimmer as they rise and go out.
    for (const m of motes) {
      const age = (t - m.born) / m.life;
      if (age <= 0 || age >= 1) continue;
      const lift = 1 - (1 - age) ** 1.6; // still rising as it goes out: none stall at one height
      const x = m.x + m.dx * m.go * lift + m.sway * Math.sin(age * 3.1);
      const y = m.y + m.dy * m.go * lift;
      const k = wobble(now + m.seed * 900, m.seed);
      const flare = 1 - ease(clamp01(age / 0.15));
      const a = clamp01(age / 0.05) * (1 - easeInOut(clamp01((age - 0.45) / 0.55))) * (0.5 + 0.3 * k + 0.4 * flare) * lit;
      if (m.big) {
        // It grows once clear of the petals, so it never blooms over the lotus itself.
        glow(ctx, x, y, (4 + (6 + 6 * k) * ease(clamp01(age / 0.3))) * s, WARM, 0.4 * a);
        dot(ctx, x, y, 1.6 * s, `rgb(${WARM})`, 0.9 * a);
      } else {
        glow(ctx, x, y, (5 + 4 * flare) * s, WARM, 0.55 * a);
        dot(ctx, x, y, m.r, `rgb(${WARM})`, 0.9 * a);
      }
    }
  };
}
