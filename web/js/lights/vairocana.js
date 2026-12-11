// The Great Sun: the light rises in the great sun-disk behind him, from its centre out along its
// engraved rays like a sunrise, and climbs through the disk's carved ring and the flame halo to the
// rays above his crown. From the disk it seeps through the figure and the gate, breathes once past
// the art into the dark, and settles back to silver. Nothing is sent out: on this card there is no
// open night beside the rays for anything to leave into, and the disk itself is the sun. No point at
// the brow; the dark face is held out of the light throughout, and the pale hair and sleeves in front
// of the disk take only what the front brings them.

import { WARM, clamp01, dot, ease, easeInOut, glow, scratch } from './paint.js';
import { placePlate, plateOptions, seep } from './seep.js';

export const ms = 7200;
export const point = false;
export const plate = true;

// The sun-disk behind his upper body (card fractions): its centre, behind the joined hands; in card
// heights, where its engraved rays begin beside the figure, where they meet the carved ring, and where
// the ring ends.
const SUN = [0.5, 0.533];
const DISK = [0.118, 0.172, 0.228];
// The flame halo behind his head, whose rays reach up into the dark of the arch: their centre, and the
// band it fills (card heights) out to the rays' engraved tips.
const HEAD = [0.5, 0.32];
const CROWN = [0.06, 0.168];
// The flame finial on top of the halo: it is dense, and would be the hottest place of all.
const FINIAL = [0.5, 0.245, 0.04];
// The small stars engraved in the dark beside him (card fractions, and how large each is cut).
const STARS = [[0.223, 0.274, 0.8], [0.772, 0.265, 0.8], [0.192, 0.383, 1.3], [0.237, 0.378, 0.6], [0.745, 0.368, 0.7]];
// The face (centre; half-width in card widths, half-height in card heights): it stays dark.
const FACE = [0.5, 0.378, 0.064, 0.058];
// The figure in front of the disk, its hair and sleeves included (card fractions): its lines wait
// for the front, not the sunrise.
const FIGURE = [
  [0.5, 0.232], [0.41, 0.272], [0.4, 0.35], [0.39, 0.42], [0.345, 0.46], [0.315, 0.5], [0.295, 0.56],
  [0.285, 0.62], [0.25, 0.66], [0.22, 0.74], [0.78, 0.74], [0.75, 0.66], [0.715, 0.62], [0.705, 0.56],
  [0.685, 0.5], [0.655, 0.46], [0.61, 0.42], [0.6, 0.35], [0.59, 0.272],
];

// How densely cut a place must be to count as a broad pale shape (the disk's rays, ring and flames are
// cut far more sparsely than the hair, sleeves, robe and gate), and how much of the front it takes.
const DENSE = [0.065, 0.1];
const PALE = 0.7;

const RISE = [0.015, 0.29]; // draw-time over which the sunrise climbs the disk and the halo
const DELAY = 0.2;
const SPREAD = 0.42;
const FADE_AT = 0.68;
const SETTLE = 0.28;

// The engraving's light: a lowish cut so the disk's faint rays carry some gold; only carved ridges do
// (the broad pale robe and the crossed legs stay silver), the pale lower body and lotus held back,
// and a halo that escapes nearest the head and dies down the pillars, so it never traces a box.
plateOptions('vairocana', {
  cut: [0.35, 0.9],
  curve: 1.6,
  ridge: [0.05, 0.22],
  detail: 3,
  figure: [0.5, 0.52, 0.36, 0.45],
  below: [0.56, 0.8, 0.55],
  halo: { near: 0.45, wide: 0.55, wideR: 11, from: HEAD, lean: 0.5, hollow: [0.15, 0.22, 0.85, 0.97], floor: 0.4, roofCap: 0.2, crown: 0.2, over: 0.35, rays: 0 },
});

const canvas = (w, h) => {
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(w));
  c.height = Math.max(1, Math.round(h));
  return [c, c.getContext('2d')];
};

// A radial ramp of alpha stops [[radius, alpha], ...] about (cx, cy), over the whole canvas.
function radial(x, w, h, cx, cy, stops) {
  const r0 = Math.max(0, stops[0][0]);
  const r1 = Math.max(r0 + 1, stops[stops.length - 1][0]);
  const g = x.createRadialGradient(cx, cy, r0, cx, cy, r1);
  for (const [r, a] of stops) g.addColorStop(clamp01((r - r0) / (r1 - r0)), `rgba(0,0,0,${clamp01(a)})`);
  x.fillStyle = g;
  x.fillRect(0, 0, w, h);
}

/** What this light takes from the engraving, made once per plate. */
function build(p) {
  const { W, H, pw, ph, ox, oy } = p;
  const X = (u) => ox + W * u;
  const Y = (v) => oy + H * v;

  // The face cut out of every layer the seep draws, so the front passes it by.
  const fr = W * FACE[2];
  const fk = (H * FACE[3]) / fr;
  const faceless = (img) => {
    const [c, x] = canvas(pw, ph);
    x.drawImage(img, 0, 0);
    x.globalCompositeOperation = 'destination-out';
    x.translate(X(FACE[0]), Y(FACE[1]));
    x.scale(1, fk);
    const g = x.createRadialGradient(0, 0, fr, 0, 0, fr * 1.45);
    g.addColorStop(0, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-fr * 2, -fr * 2, fr * 4, fr * 4);
    return c;
  };
  // The broad pale shapes (hair, sleeves, robe, gate) are where the cuts lie densest: there the front
  // brings only part of its light, so they stay silver.
  const pale = paleness(p);
  const dim = (img, a) => {
    const x = img.getContext('2d');
    x.setTransform(1, 0, 0, 1, 0, 0);
    x.globalCompositeOperation = 'destination-out';
    x.globalAlpha = a;
    x.imageSmoothingEnabled = true;
    x.drawImage(pale, 0, 0, pw, ph);
    return img;
  };
  // The bloom is made from the art, and the art is paler on its left: drawn as itself and its mirror,
  // half each, so the light never seems to come from one side.
  const mirrored = (img) => {
    const [c, x] = canvas(pw, ph);
    x.globalCompositeOperation = 'lighter';
    x.globalAlpha = 0.5;
    x.drawImage(img, 0, 0);
    x.translate(2 * X(0.5), 0);
    x.scale(-1, 1);
    x.drawImage(img, 0, 0);
    return c;
  };
  const plain = {
    ...p,
    lines: dim(faceless(p.lines), PALE),
    edge: dim(faceless(p.edge), Math.min(1, PALE + 0.2)),
    near: dim(faceless(p.near), PALE),
    far: dim(mirrored(faceless(p.far)), PALE),
  };

  // The figure as a soft-edged shape: drawn small, then enlarged, so its edge blurs on its own and no
  // rim of gold traces the silhouette.
  const f = 14;
  const [fig, fx] = canvas(pw / f, ph / f);
  fx.fillStyle = '#000';
  fx.beginPath();
  FIGURE.forEach(([u, v], i) => (i ? fx.lineTo(X(u) / f, Y(v) / f) : fx.moveTo(X(u) / f, Y(v) / f)));
  fx.closePath();
  fx.fill();

  // Where the sun lives: the disk's rays (its carved ring held lower), the flame halo held lower still
  // (it is denser), the rays above the crown; never the figure in front of them.
  const [zone, zx] = canvas(pw, ph);
  zx.globalCompositeOperation = 'lighter';
  radial(zx, pw, ph, X(SUN[0]), Y(SUN[1]), [
    [(DISK[0] - 0.015) * H, 0], [DISK[0] * H, 1], [(DISK[1] - 0.005) * H, 1], [(DISK[1] + 0.01) * H, 0.5],
    [(DISK[2] - 0.01) * H, 0.5], [(DISK[2] + 0.008) * H, 0],
  ]);
  radial(zx, pw, ph, X(HEAD[0]), Y(HEAD[1]), [[CROWN[0] * H, 0], [(CROWN[0] + 0.02) * H, 0.6], [(CROWN[1] - 0.012) * H, 0.6], [CROWN[1] * H, 0]]);
  zx.globalCompositeOperation = 'destination-out';
  radial(zx, pw, ph, X(FINIAL[0]), Y(FINIAL[1]), [[0, 0.6], [FINIAL[2] * H * 0.5, 0.6], [FINIAL[2] * H, 0]]);
  zx.imageSmoothingEnabled = true;
  zx.drawImage(fig, 0, 0, pw, ph);
  // Low down the disk goes behind his sleeves and lap: the sunrise stops above them.
  const lap = zx.createLinearGradient(0, Y(0.55), 0, Y(0.63));
  lap.addColorStop(0, 'rgba(0,0,0,0)');
  lap.addColorStop(1, 'rgba(0,0,0,1)');
  zx.fillStyle = lap;
  zx.fillRect(0, 0, pw, ph);

  // The sun's own cut lines (the fine rays are faint cuts: taken three times over), with no bloom of
  // their own, in a deeper gold so they saturate rather than clip.
  const [sun, ux] = canvas(pw, ph);
  ux.globalCompositeOperation = 'lighter';
  for (let i = 0; i < 3; i++) ux.drawImage(p.lines, 0, 0);
  ux.globalCompositeOperation = 'source-in';
  ux.fillStyle = 'rgb(255,186,98)';
  ux.fillRect(0, 0, pw, ph);
  ux.globalCompositeOperation = 'destination-in';
  ux.drawImage(zone, 0, 0);
  return { plain, sun };
}

/** How densely the engraving is cut, as a soft mask of the broad pale shapes: 8 x 8 plate px a cell. */
function paleness(p) {
  // Halve three times (each halving averages 2 x 2).
  let src = p.lines;
  let w = p.pw;
  let h = p.ph;
  for (let i = 0; i < 3; i++) {
    w = Math.ceil(w / 2);
    h = Math.ceil(h / 2);
    const [c, x] = canvas(w, h);
    x.imageSmoothingEnabled = true;
    x.imageSmoothingQuality = 'high';
    x.drawImage(src, 0, 0, w, h);
    src = c;
  }
  const x = src.getContext('2d', { willReadFrequently: true });
  const d = x.getImageData(0, 0, w, h);
  const [a0, a1] = DENSE;
  for (let k = 0; k < w * h; k++) {
    const t = clamp01((d.data[k * 4 + 3] / 255 - a0) / (a1 - a0));
    d.data[k * 4] = 0;
    d.data[k * 4 + 1] = 0;
    d.data[k * 4 + 2] = 0;
    d.data[k * 4 + 3] = Math.round(255 * t * t * (3 - 2 * t));
  }
  x.putImageData(d, 0, 0);
  return src;
}

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  if (!engraving.sunlight) engraving.sunlight = build(engraving);
  const { plain, sun } = engraving.sunlight;
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const H = rect.height;
  const so = at(SUN);
  const base = seep({
    rect, w, h, dpr, plate: plain,
    origin: so,
    reach: H * 0.78,
    delay: DELAY,
    spread: SPREAD,
    stretch: 1,
    leak: 1.15,
    breath: 0.3,
    fadeAt: FADE_AT,
    settle: SETTLE,
    hold: { lines: 0.5, near: 0.06, falloff: 0.6 },
    crest: { near: 0.12, soft: 0.22 },
    swell: [0.7, 0.7],
  });
  const P = placePlate(engraving, rect);
  const s = rect.width / 330; // sizes are tuned on a 330px card

  // The engraved stars catch the light as the front reaches them.
  const front = (t) => {
    const q = clamp01((t - DELAY) / SPREAD);
    return H * 0.78 * (0.6 * q + 0.4 * easeInOut(q));
  };
  const stars = STARS.map(([u, v, size]) => {
    const p = at([u, v]);
    const d = Math.hypot(p.x - so.x, p.y - so.y);
    let lo = 0;
    let hi = 1;
    for (let i = 0; i < 14; i++) {
      const m = (lo + hi) / 2;
      if (front(m) >= d) hi = m; else lo = m;
    }
    return { ...p, size, born: hi };
  });

  const buf = scratch(w, h, dpr);
  const put = (b, img, a) => {
    if (a <= 0.003) return;
    b.globalAlpha = Math.min(1, a);
    b.drawImage(img, P.x, P.y, P.w, P.h);
  };

  return (ctx, t, fade, now) => {
    const T = 0.1 + 0.9 * t;
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / SETTLE)) : 1;

    // The sunrise: from the disk's centre outward along its rays, then up through the flame halo to
    // the rays above the crown, its leading edge the brightest.
    const q = clamp01((t - RISE[0]) / (RISE[1] - RISE[0]));
    const rise = 0.6 * q + 0.4 * ease(q);
    const on = ease(clamp01((t - RISE[0]) / 0.04));
    const keep = 1 - 0.15 * ease(clamp01((t - 0.42) / 0.26));
    const a = 0.95 * on * keep * settle;
    if (a > 0.003) {
      if (q >= 1) put(ctx, sun, a);
      else {
        // Slow across the disk itself (about half the rise), then on up to the ray tips above the crown;
        // it starts with the rays' inner ends already catching, so the first light is on the disk.
        const r0 = DISK[0] + 0.03;
        const rf = H * (r0 + (0.4 - r0) * Math.pow(rise, 1.5));
        const soft = H * 0.05;
        buf.add(ctx, a, (b) => put(b, sun, 1), (b) => radial(b, w, h, so.x, so.y, [[0, 0.6 + 0.4 * q], [rf - soft, 1], [rf, 0]]));
      }
    }

    // The seep through the figure and the gate.
    base(ctx, t, fade, now);

    // Each star brightens once as the light reaches it, then keeps a quiet glow until the settle.
    for (const st of stars) {
      const age = (t - st.born) / 0.3;
      if (age <= 0 || settle <= 0.003) continue;
      const flare = Math.sin(Math.PI * clamp01(age / 0.9));
      const k = ease(clamp01(age / 0.08)) * (0.4 + 0.6 * flare) * settle;
      const z = st.size * s;
      glow(ctx, st.x, st.y, (3 + 4 * flare) * z, WARM, 0.3 * k);
      dot(ctx, st.x, st.y, 0.8 * z, `rgb(${WARM})`, 0.6 * k);
    }
  };
}
