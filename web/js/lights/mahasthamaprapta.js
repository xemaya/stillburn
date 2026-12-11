// Great Strength: the light gathers first in the lotus bud he holds up, slowly, as if drawn in, then
// runs down the long stem to his hand; from the hand it walks out through the whole engraving at an
// even pace, the deep cuts turning gold and staying gold, breathes once past the card into the dark,
// and settles back to silver. Quiet, gathering power: nothing flashes. While it holds, the bud, still
// the brightest place on him, lets a few slow motes rise off its own petals into the night. No point
// at the brow, and his pale face and robes are never lit: only the lines around them carry the gold.

import { clamp01, dot, ease, easeInOut, glow, scratch, wobble } from './paint.js';
import { placePlate, plateOptions, seep } from './seep.js';

export const ms = 7200;
export const point = false;
export const plate = true;

// The lotus bud (card fractions): its middle, and the radii (card widths, heights) it kindles within.
const BUD = [0.694, 0.388];
const BUD_R = [0.05, 0.058];
// The stem, from the bud's foot down its curve to where his fingers hold it.
const STEM = [
  [0.685, 0.412], [0.675, 0.423], [0.658, 0.435], [0.639, 0.447], [0.621, 0.456],
  [0.603, 0.467], [0.592, 0.477], [0.583, 0.488], [0.585, 0.505],
];
// The hand: the front sets out from here.
const HAND = [0.586, 0.508];
// His face (the validator's own ellipse is smaller): the engraving's light is cut out of it.
const FACE = [0.5, 0.385, 0.075, 0.075];
// The pale chest and the fingers: they must not out-glow the bud.
const CHEST = [0.5, 0.49, 0.1, 0.07];
const HAND_ZONE = [0.585, 0.505, 0.04, 0.035];
// The broad pale sleeves and upper robe across him keep a little less, so they stay silver.
const SLEEVES = [0.5, 0.56, 0.2, 0.06];

const DELAY = 0.2;
const SPREAD = 0.5;
const FADE_AT = 0.66;
const MOTES = 5;
const MOTE_GOLD = '255,206,128';

plateOptions('mahasthamaprapta', {
  cut: [0.45, 0.9],
  curve: 1.8,
  ridge: [0.05, 0.2],
  detail: 3,
  figure: [0.5, 0.56, 0.38, 0.44],
  // His broad pale robes and crossed legs low on the card must not turn into a cream mass.
  below: [0.4, 0.8, 0.55],
  // The halo escapes from the roof and the upper arch on the bud's side and dies down the pillars, so
  // it never traces the card's box.
  halo: { near: 0.4, wide: 0.6, wideR: 11, from: [0.66, 0.33], lean: 1, hollow: [0.16, 0.2, 0.84, 0.97], floor: 0.52, roofCap: 0.3, crown: 0.3, over: 0.35, rays: 0.5 },
});

/** Take `amount` of the plate's light out of a soft ellipse (card fractions [cu, cv, ru, rv]). */
function spare(engraving, [cu, cv, ru, rv], amount = 1) {
  const { ox, oy, W, H } = engraving;
  for (const c of [engraving.lines, engraving.edge, engraving.near, engraving.far]) {
    const x = c.getContext('2d');
    const sx = c.width / engraving.pw;
    const cx = (ox + W * cu) * sx;
    const cy = (oy + H * cv) * sx;
    x.save();
    x.translate(cx, cy);
    x.scale(1, (H * rv) / (W * ru));
    const r = W * ru * sx;
    const g = x.createRadialGradient(0, 0, 0, 0, 0, r);
    g.addColorStop(0, `rgba(0,0,0,${amount})`);
    g.addColorStop(0.6, `rgba(0,0,0,${0.95 * amount})`);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.globalCompositeOperation = 'destination-out';
    x.fillStyle = g;
    x.fillRect(-r, -r, 2 * r, 2 * r);
    x.restore();
  }
}

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  // Once per plate: the face keeps none of the light, the pale chest and the hand only some of it.
  if (!engraving.spared) {
    engraving.spared = true;
    spare(engraving, FACE);
    spare(engraving, CHEST, 0.4);
    spare(engraving, SLEEVES, 0.3);
    spare(engraving, HAND_ZONE, 0.2);
  }
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const base = seep({
    rect, w, h, dpr, plate: engraving,
    origin: at(HAND),
    reach: rect.height * 0.82,
    delay: DELAY,
    spread: SPREAD,
    stretch: 1.15,
    leak: 2,
    breath: 0.25,
    hold: { lines: 0.58, near: 0.07, falloff: 0.6 },
    crest: { near: 0.04, soft: 0.26 },
    swell: [0.72, 0.7],
  });

  // The bud and the stem, made once on the plate's own grid: their lines in a deeper gold.
  const pu = ([u, v]) => ({ x: engraving.ox + engraving.W * u, y: engraving.oy + engraving.H * v });
  const tint = (mask, bloom, color) => {
    const c = document.createElement('canvas');
    c.width = engraving.pw;
    c.height = engraving.ph;
    const x = c.getContext('2d');
    x.drawImage(engraving.lines, 0, 0);
    x.globalAlpha = bloom;
    x.drawImage(engraving.near, 0, 0);
    x.globalAlpha = 1;
    x.globalCompositeOperation = 'source-in';
    x.fillStyle = `rgb(${color})`;
    x.fillRect(0, 0, c.width, c.height);
    x.globalCompositeOperation = 'destination-in';
    mask(x);
    return c;
  };
  const b0 = pu(BUD);
  const brx = engraving.W * BUD_R[0];
  const bry = engraving.H * BUD_R[1];
  const bud = tint((x) => {
    x.save();
    x.translate(b0.x, b0.y);
    x.scale(1, bry / brx);
    const g = x.createRadialGradient(0, 0, 0, 0, 0, brx);
    g.addColorStop(0, 'rgba(0,0,0,1)');
    g.addColorStop(0.7, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-brx, -brx, 2 * brx, 2 * brx);
    x.restore();
  }, 0.58, '255,170,80');
  const sw = engraving.W * 0.022; // the stem's half-width of light, plate px
  const stem = tint((x) => {
    // Soft across: wider strokes fainter, added up.
    x.globalCompositeOperation = 'source-over';
    const m = document.createElement('canvas');
    m.width = engraving.pw;
    m.height = engraving.ph;
    const y = m.getContext('2d');
    y.lineCap = 'round';
    y.lineJoin = 'round';
    y.strokeStyle = '#000';
    y.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 4; i++) {
      y.globalAlpha = 0.25;
      y.lineWidth = sw * 2 * (1.6 - 0.35 * i);
      y.beginPath();
      STEM.forEach((p, j) => { const q = pu(p); if (j) y.lineTo(q.x, q.y); else y.moveTo(q.x, q.y); });
      y.stroke();
    }
    // Thinner toward the hand, so the stem hands its light on rather than piling it on the fingers.
    const e = pu(STEM[STEM.length - 1]);
    const fr = engraving.W * 0.05;
    const g = y.createRadialGradient(e.x, e.y, 0, e.x, e.y, fr);
    g.addColorStop(0, 'rgba(0,0,0,0.4)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    y.globalAlpha = 1;
    y.globalCompositeOperation = 'destination-out';
    y.fillStyle = g;
    y.fillRect(e.x - fr, e.y - fr, 2 * fr, 2 * fr);
    x.globalCompositeOperation = 'destination-in';
    x.drawImage(m, 0, 0);
  }, 0.1, '255,190,112');

  // The stem on screen, measured along its length, for the run down it (on a little past the hand,
  // so the stem's soft end is uncovered last, not first).
  const pts = [...STEM, [0.588, 0.535]].map(at);
  const lens = [0];
  for (let i = 1; i < pts.length; i++) lens.push(lens[i - 1] + Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y));
  const total = lens[lens.length - 1];
  const pointAt = (s) => {
    let i = 1;
    while (i < pts.length - 1 && lens[i] < s) i++;
    const k = clamp01((s - lens[i - 1]) / (lens[i] - lens[i - 1] || 1));
    return { x: pts[i - 1].x + (pts[i].x - pts[i - 1].x) * k, y: pts[i - 1].y + (pts[i].y - pts[i - 1].y) * k, i };
  };
  // What lies ahead of the run is cut away: the stem from s on, a soft stretch at the head.
  const ahead = (b, s, a) => {
    if (s >= total) return;
    const p = pointAt(Math.max(0, s));
    b.globalAlpha = a;
    b.beginPath();
    b.moveTo(p.x, p.y);
    for (let i = p.i; i < pts.length; i++) b.lineTo(pts[i].x, pts[i].y);
    b.stroke();
  };
  const P = placePlate(engraving, rect);
  const buf = scratch(w, h, dpr);

  // A few motes, each born on a lit line of the bud's petals; the same ones every time.
  let seed = 11;
  const rand = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let q = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q;
    return ((q ^ (q >>> 14)) >>> 0) / 4294967296;
  };
  const petals = [];
  {
    const x0 = Math.max(0, Math.floor(b0.x - brx));
    const y0 = Math.max(0, Math.floor(b0.y - bry));
    const bw = Math.ceil(2 * brx);
    const bh = Math.ceil(2 * bry);
    const a = bud.getContext('2d').getImageData(x0, y0, bw, bh).data;
    for (let k = 0; k < bw * bh; k++) if (a[k * 4 + 3] > 120) petals.push({ x: x0 + (k % bw), y: y0 + Math.floor(k / bw) });
  }
  const s = rect.width / 330; // sizes are tuned on a 330px card
  const motes = [];
  for (let i = 0, tries = 0; motes.length < MOTES && petals.length && tries < 200; tries++) {
    const p = petals[Math.floor(rand() * petals.length)];
    const x = P.x + p.x * P.s;
    const y = P.y + p.y * P.s;
    // Born apart from each other, never two on the same petal.
    if (motes.some((m) => Math.hypot(m.x - x, m.y - y) < 10)) continue;
    // Up and away from his face, into the open dark; they never fall.
    const th = -Math.PI / 2 + 0.35 + (rand() - 0.5) * 0.45;
    let go = (32 + rand() * 30) * s;
    const ex = x + Math.cos(th) * go;
    const ey = y + Math.sin(th) * go;
    if (ey < 24 * s) go *= Math.max(0, (y - 24 * s) / Math.max(1, y - ey));
    if (ex > w - 24 * s) go *= Math.max(0, (w - 24 * s - x) / Math.max(1, ex - x));
    // Nor over the lintel's bracket up to the right: one that would end there travels less.
    for (let k = 0; k < 20; k++) {
      const eu = (x + Math.cos(th) * go - rect.left) / rect.width;
      const ev = (y + Math.sin(th) * go - rect.top) / rect.height;
      if (eu <= 0.74 || ev >= 0.3) break;
      go *= 0.9;
    }
    // One after another (each lives 0.2): at most two in the air at once.
    motes.push({ x, y, dx: Math.cos(th), dy: Math.sin(th), go, born: 0.26 + 0.1 * i + rand() * 0.01, r: (1 + rand() * 0.5) * s, seed: i * 2.11 });
    i++;
  }
  const head = rect.width * 0.05;
  const cutW = rect.width * 0.1;

  return (ctx, t, fade, now) => {
    const T = 0.1 + 0.9 * t;
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / 0.3)) : 1;
    // The bud gathers its light, and keeps gathering: it is the brightest, goldest place on him to
    // the end. The stem gives some of its light on to the rest of him once the front is out.
    const gather = ease(clamp01(t / 0.11)) * (1 + 0.15 * easeInOut(clamp01((t - DELAY) / (SPREAD * 0.6))));
    const give = 1 - 0.3 * ease(clamp01((t - DELAY) / (SPREAD * 0.8)));
    const lit = settle;
    if (gather * lit > 0.003) {
      const a = gather * lit;
      ctx.globalAlpha = Math.min(1, a);
      ctx.drawImage(bud, P.x, P.y, P.w, P.h);
      if (a > 1) { ctx.globalAlpha = Math.min(1, a - 1); ctx.drawImage(bud, P.x, P.y, P.w, P.h); }
    }
    // The run down the stem: from the bud's foot to the hand.
    const run = easeInOut(clamp01((t - 0.07) / 0.11));
    if (run > 0 && lit > 0.003) {
      const s = run * (total + head);
      buf.add(ctx, 0.9 * give * lit, (b) => {
        b.globalAlpha = 1;
        b.drawImage(stem, P.x, P.y, P.w, P.h);
      }, s >= total + head ? null : (b) => {
        b.globalCompositeOperation = 'destination-out';
        b.lineCap = 'butt';
        b.lineJoin = 'round';
        b.lineWidth = cutW;
        b.strokeStyle = '#000';
        ahead(b, s, 1);
        ahead(b, s - head * 0.33, 0.35);
        ahead(b, s - head * 0.66, 0.35);
        ahead(b, s - head, 0.35);
      });
    }
    // The rest of him: the hold gains strength as the front goes out, steadily, never in a rush.
    const build = 0.5 + 0.5 * easeInOut(clamp01((t - DELAY) / SPREAD));
    base(ctx, t, settle * build, now);
    // The motes drift up off the bud, slowly, one after another; none outlives the gold.
    for (const m of motes) {
      const age = (t - m.born) / 0.2;
      if (age <= 0 || age >= 1) continue;
      const out = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT - 0.03) / 0.27)) : 1;
      if (out <= 0.003) continue;
      const lift = ease(clamp01(age));
      const x = m.x + m.dx * m.go * lift;
      const y = m.y + m.dy * m.go * lift;
      const k = wobble(now + m.seed * 700, m.seed);
      // Each one kindles on its petal, rises, and thins out into the night on its own.
      const a = clamp01(age / 0.1) * (1 - easeInOut(clamp01((age - 0.35) / 0.65))) * out * (0.6 + 0.4 * k);
      glow(ctx, x, y, 8 * s, MOTE_GOLD, 0.45 * a);
      dot(ctx, x, y, m.r, "rgb(255,222,165)", 0.6 * a);
    }
  };
}
