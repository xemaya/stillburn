// Light that comes out of the engraving itself: the card's own lines are lit from within, a front
// at a time, and a soft bloom of them leaks past the card's edge into the dark.

import { bandMask, clamp01, ease, easeInOut, scratch } from './paint.js';

const PAD = 0.45; // bloom room around the card, as a share of its width
const GOLD = [255, 200, 120];
const cache = new Map();
const specs = new Map();

/** A guardian's own build options for its plate (see build); call at module load, before loading. */
export function plateOptions(key, opts) {
  specs.set(key, opts);
}

/** The plate's lines as gold light, plus a near bloom and a far one; made once per guardian. */
export function loadPlateLight(key, opts = specs.get(key)) {
  if (!cache.has(key)) {
    cache.set(key, new Promise((resolve) => {
      const img = new Image();
      img.onload = () => { try { resolve(build(img, opts)); } catch (e) { console.warn(e); resolve(null); } };
      img.onerror = () => resolve(null);
      img.src = `/assets/plates/${key}.jpg`;
    }));
  }
  return cache.get(key);
}

const smooth = (a, b, x) => { const t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t); };

/**
 * Options (all optional; u, v are card fractions):
 *   cut      [from, to]  luma range over which a line can become light
 *   curve    power on that ramp, so fine hatching stays silver
 *   ridge    [from, to]  how far a pixel must stand above its surroundings (luma minus a blur of it,
 *            `detail` plate px wide) to carry light: only thin carved ridges do, never broad light
 *            surfaces. detail 0 leaves it out (the bare luma ramp).
 *   frame    how much light the lines outside the figure (frame, pillars) keep
 *   edge     the same for the travelling front, which crosses the frame more brightly
 *   figure   [cu, cv, ru, rv] the ellipse that carries the light
 *   below    [v0, v1, amount] the lines lose `amount` of their light from v0 down to v1 (a big light
 *            shape low on the card must not out-glow the source)
 *   halo     the far bloom: { near, wide, wideR } mix of a tight blur and a wide one (radius wideR);
 *            from [u, v] and lean: it is strongest nearest `from`, keeping 1 - lean at the farthest;
 *            hollow [u0, v0, u1, v1] an opening (an arch) it must not fill; floor v below which none;
 *            roofCap what is kept straight above the card; crown what the topmost lines feed it;
 *            over what it keeps on top of dense engraving (it is light in the dark, not a wash on the
 *            art); rays 0..1 how unevenly it escapes around `from`, as if through particular cuts
 */
function build(img, {
  cut = [0.45, 0.85], curve = 1.6, ridge = [0.03, 0.2], detail = 3, frame = 0.1, edge = 0.4,
  figure = [0.5, 0.5, 0.36, 0.44], below = null, halo = {},
} = {}) {
  const {
    near: hn = 0.55, wide: hw = 0.45, wideR = 15, from = null, lean = 0, hollow = null, floor = null, roofCap = 0.55, crown = 0.5,
    over = 1, rays = 0,
  } = halo;
  const W = 448;
  const H = Math.round((W * img.naturalHeight) / img.naturalWidth);
  const pw = Math.round(W * (1 + 2 * PAD));
  const ph = Math.round(H + W * 2 * PAD);
  const ox = Math.round(W * PAD);
  const oy = Math.round(W * PAD);
  const c = document.createElement('canvas');
  c.width = pw;
  c.height = ph;
  const x = c.getContext('2d', { willReadFrequently: true });
  x.drawImage(img, ox, oy, W, H);
  const px = x.getImageData(0, 0, pw, ph).data;
  const n = pw * ph;
  const L = new Float32Array(n);
  for (let k = 0; k < n; k++) L[k] = (px[k * 4] * 0.3 + px[k * 4 + 1] * 0.59 + px[k * 4 + 2] * 0.11) / 255;
  const soft = detail > 0 ? blur({ a: L.slice(), w: pw, h: ph }, detail).a : null;
  const aLine = new Float32Array(n); // the lines that hold the light
  const aEdge = new Float32Array(n); // the lines as the front passes them
  const aFar = new Float32Array(n); // what feeds the bloom that leaks out: the frame feeds it too
  const [c0, c1] = cut;
  const [r0, r1] = ridge;
  for (let k = 0; k < n; k++) {
    const l = L[k];
    const m = clamp01((l - c0) / (c1 - c0));
    if (m <= 0) continue;
    const u = ((k % pw) - ox) / W;
    const v = (Math.floor(k / pw) - oy) / H;
    let a = Math.pow(m, curve);
    // Far bloom keeps the plain ramp (it is blurred away anyway); the lines take only the ridges.
    const af = a;
    if (soft) a *= smooth(r0, r1, l - soft[k]);
    const e = ((u - figure[0]) / figure[2]) ** 2 + ((v - figure[1]) / figure[3]) ** 2;
    const out = e < 1 ? 0 : clamp01((e - 1) * 1.6); // 0 in the figure, 1 well outside it
    // The very top (a roof's finial) must not become a hot spot of its own.
    const top = 0.5 + 0.5 * clamp01(v / 0.08);
    const low = below ? 1 - below[2] * smooth(below[0], below[1], v) : 1;
    aLine[k] = a * (1 - out * (1 - frame)) * top * low;
    aEdge[k] = a * (1 - out * (1 - edge)) * top * low;
    aFar[k] = af * (1 - out * 0.4) * (crown + (1 - crown) * clamp01(v / 0.12));
  }
  const lines = paint(aLine, pw, ph, GOLD);
  const edgeLines = paint(aEdge, pw, ph, GOLD);
  // Near bloom: the lines' own warmth, a few plate px wide.
  const near = up(paint(normalize(blur(down(aLine, pw, ph, 2), 2), 0.6), Math.ceil(pw / 2), Math.ceil(ph / 2), GOLD), pw, ph);
  // Far bloom: a soft halo (two widths mixed), normalized so it really reaches the dark.
  const f = 4;
  const fw = Math.ceil(pw / f);
  const fh = Math.ceil(ph / f);
  const small = down(aFar, pw, ph, f);
  const dense = over < 1 ? blur(down(L, pw, ph, f), 3).a : null; // how much engraving lies here
  const b1 = blur({ a: small.a.slice(), w: fw, h: fh }, 5);
  const b2 = blur({ a: small.a, w: fw, h: fh }, wideR);
  const mix = new Float32Array(fw * fh);
  for (let k = 0; k < mix.length; k++) mix[k] = hn * b1.a[k] + hw * b2.a[k];
  // The card has no ground of its own (the dark between its lines is the night itself), so the
  // halo is not cut to the card's box: it lies around the lines. But it must not fill an opening
  // (the dark inside an arch would glow as one panel), nor the figure, where it would fog the face.
  let top = 0;
  const reachFrom = from ? Math.hypot(Math.max(from[0], 1 - from[0]) + 0.15, Math.max(from[1], 1 - from[1]) + 0.1) : 1;
  for (let k = 0; k < mix.length; k++) {
    const u = ((k % fw) * f + f / 2 - ox) / W;
    const v = ((Math.floor(k / fw) * f + f / 2) - oy) / H;
    const e = Math.sqrt(((u - figure[0]) / figure[2]) ** 2 + ((v - figure[1]) / figure[3]) ** 2);
    let keep = 1 - 0.8 * (1 - ease(clamp01((e - 0.8) / 0.4)));
    if (hollow) {
      const [u0, v0, u1, v1] = hollow;
      const s = 0.035;
      const inside = smooth(u0 - s, u0 + s, u) * smooth(u1 + s, u1 - s, u) * smooth(v0 - s, v0 + s, v) * smooth(v1 + s, v1 - s, v);
      keep *= 1 - inside;
    }
    // Above the roof the bloom would pile up into a lamp hanging over the card: hold it to the sides'.
    // (eased in over the roof's own top band, so no line marks where the hold begins).
    const cap = roofCap + (1 - roofCap) * clamp01(Math.abs(u - 0.5) / 0.35);
    keep *= 1 - (1 - cap) * smooth(0.1, -0.02, v);
    // Light escapes nearest its source; the far side and the foot keep less of it.
    if (from && lean) keep *= 1 - lean * clamp01(Math.hypot(u - from[0], (v - from[1]) * 0.9) / reachFrom);
    if (floor != null) keep *= smooth(floor + 0.05, floor - 0.04, v);
    mix[k] *= keep;
    if (mix[k] > top) top = mix[k];
  }
  // Normalized first; what follows only takes light away (it must not lift the rest to make up).
  for (let k = 0; k < mix.length; k++) {
    if (top > 0) mix[k] /= top;
    if (dense) mix[k] *= 1 - (1 - over) * smooth(0.1, 0.4, dense[k]);
    if (from && rays) {
      const u = ((k % fw) * f + f / 2 - ox) / W;
      const v = ((Math.floor(k / fw) * f + f / 2) - oy) / H;
      const th = Math.atan2(v - from[1], u - from[0]);
      mix[k] *= 1 - rays * (0.5 - 0.3 * Math.sin(3 * th + 0.7) - 0.2 * Math.sin(7 * th + 2.1));
    }
  }
  const far = up(paint(mix, fw, fh, [255, 190, 110]), pw, ph);
  return { lines, edge: edgeLines, near, far, W, H, pw, ph, ox, oy };
}

/** Average f x f blocks. */
function down(a, w, h, f) {
  const sw = Math.ceil(w / f);
  const sh = Math.ceil(h / f);
  const o = new Float32Array(sw * sh);
  for (let y = 0; y < h; y++) {
    const row = Math.floor(y / f) * sw;
    for (let x = 0; x < w; x++) o[row + Math.floor(x / f)] += a[y * w + x];
  }
  const s = 1 / (f * f);
  for (let k = 0; k < o.length; k++) o[k] *= s;
  return { a: o, w: sw, h: sh };
}

/** Three box passes each way: close to a gaussian of sigma about r. Zero past the edges. */
function blur(img, r) {
  const { a, w, h } = img;
  const t = new Float32Array(Math.max(w, h));
  const pass = (len, count, at) => {
    const s = 1 / (2 * r + 1);
    for (let j = 0; j < count; j++) {
      for (let i = 0; i < len; i++) t[i] = a[at(j, i)];
      let sum = 0;
      for (let i = 0; i <= r && i < len; i++) sum += t[i];
      for (let i = 0; i < len; i++) {
        a[at(j, i)] = sum * s;
        if (i + r + 1 < len) sum += t[i + r + 1];
        if (i - r >= 0) sum -= t[i - r];
      }
    }
  };
  for (let p = 0; p < 3; p++) {
    pass(w, h, (j, i) => j * w + i);
    pass(h, w, (j, i) => i * w + j);
  }
  return img;
}

function normalize(img, top) {
  let m = 0;
  for (let k = 0; k < img.a.length; k++) if (img.a[k] > m) m = img.a[k];
  if (m > 0) for (let k = 0; k < img.a.length; k++) img.a[k] *= top / m;
  return img;
}

/** Alpha in [0..1] as `rgb` light on nothing. */
function paint(a, w, h, [r, g, b]) {
  if (a.a) ({ a, w, h } = a);
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const x = c.getContext('2d');
  const d = x.createImageData(w, h);
  const px = d.data;
  for (let k = 0; k < w * h; k++) {
    const i = k * 4;
    px[i] = r;
    px[i + 1] = g;
    px[i + 2] = b;
    px[i + 3] = Math.round(255 * clamp01(a[k]));
  }
  x.putImageData(d, 0, 0);
  return c;
}

function up(s, w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const x = c.getContext('2d');
  x.imageSmoothingEnabled = true;
  x.imageSmoothingQuality = 'high';
  x.drawImage(s, 0, 0, w, h);
  return c;
}

/** Where the padded plate canvases go on screen for a card at `rect`. */
/**
 * Up to `n` places on the engraving's lit lines, as card fractions [u, v], drawn at random and
 * weighted by how strongly each line carries light. `keep(u, v)` may refuse a place; `rand` makes
 * the draw repeatable.
 */
export function linePoints(plate, n, keep = () => true, rand = Math.random) {
  if (!plate.picks) {
    const x = plate.lines.getContext('2d');
    const a = x ? x.getImageData(0, 0, plate.pw, plate.ph).data : [];
    const picks = [];
    for (let k = 3; k < a.length; k += 4 * 3) if (a[k] > 90) picks.push((k - 3) / 4);
    plate.picks = picks;
  }
  const out = [];
  const { picks, pw, ox, oy, W, H } = plate;
  for (let tries = 0; out.length < n && tries < n * 40 && picks.length; tries++) {
    const k = picks[Math.floor(rand() * picks.length)];
    const u = ((k % pw) - ox) / W;
    const v = (Math.floor(k / pw) - oy) / H;
    if (keep(u, v)) out.push([u, v]);
  }
  return out;
}

export function placePlate(p, rect) {
  const s = rect.width / p.W;
  return { x: rect.left - p.ox * s, y: rect.top - p.oy * s, w: p.pw * s, h: p.ph * s, s };
}

/**
 * A seep: a source in the engraving ignites, then from `origin` a front of light walks out through
 * the lines (the crest brightest); behind it the lines hold a warm light; when it reaches the edge
 * the light breathes once out past the card into the dark; then it all settles back.
 *   origin   where the front starts (px)               reach   how far the front goes (px)
 *   delay    draw-time before the front sets out        spread  draw-time the front takes
 *   stretch  the front starts this many times taller than wide, and rounds out as it goes
 *   leak     gain of the bloom past the card's edge     breath  how much the hold swells at the edge
 *   fadeAt   moment of the whole appearing (0..1) when the light starts to settle (paintAppear: 0.62)
 *   settle   how long (of the whole appearing) settling takes; default the rest of it
 *   source   { from, to, width, alpha, color }: card fractions of a part that ignites first (a blade,
 *            a jewel), lit from `from` to `to` over `run` of draw-time; it gives way once the front
 *            has left it, keeping `keep` of its light, over `yield` of the front's draw-time.
 *            `color` "r,g,b" a deeper tint so it saturates rather than clips.
 *   hold     { lines, near, falloff }: the warm light left behind the front; with falloff it dims
 *            toward the front's edge by that share, so the source stays the brightest place
 *   crest    { near, soft }: the passing front's bloom, and its width as a share of reach
 *   swell    [start, length] of the breath, in shares of spread after delay
 */
export function seep({
  rect, w, h, dpr, plate, origin, reach, delay = 0, spread = 0.5, stretch = 1, leak = 1, breath = 0.3,
  fadeAt = null, settle = null, source = null, glow = 1, hold: held = {}, crest: cr = {}, swell: sw = [0.85, 0.55],
}) {
  const { lines: hl = 0.42, near: hnr = 0.14, falloff = 0 } = held;
  const { near: cn = 0.35, soft: cs = 0.16 } = cr;
  const P = placePlate(plate, rect);
  const buf = scratch(w, h, dpr);
  const ign = source ? Math.max(0.06, source.run ?? 0.12) : 0;
  // A radial mask squashed into an ellipse k times taller than wide, about `c`.
  const shaped = (b, c, k, stops) => {
    b.save();
    b.translate(c.x, c.y);
    b.scale(1, k);
    b.translate(-c.x, -c.y);
    bandMask(b, c, stops, w, h / k + Math.abs(c.y) * 2);
    b.restore();
  };
  const draw = (b, img, a) => {
    if (a <= 0.003) return;
    b.globalAlpha = Math.min(1, a);
    b.drawImage(img, P.x, P.y, P.w, P.h);
    if (a > 1) { b.globalAlpha = Math.min(1, a - 1); b.drawImage(img, P.x, P.y, P.w, P.h); }
  };
  // The source, made once: its lines in a deeper gold, only within a soft capsule along its axis.
  let src = null;
  if (source) {
    const at = ([u, v]) => ({ x: plate.ox + plate.W * u, y: plate.oy + plate.H * v });
    const a = at(source.from);
    const z = at(source.to);
    const len = Math.hypot(z.x - a.x, z.y - a.y);
    const half = (plate.W * (source.width ?? 0.04)) / 2;
    const c = document.createElement('canvas');
    c.width = plate.pw;
    c.height = plate.ph;
    const x = c.getContext('2d');
    x.drawImage(plate.lines, 0, 0);
    x.globalAlpha = source.near ?? 0.08;
    x.drawImage(plate.near, 0, 0);
    x.globalAlpha = 1;
    x.globalCompositeOperation = 'source-in';
    x.fillStyle = `rgb(${source.color ?? '255,185,100'})`;
    x.fillRect(0, 0, c.width, c.height);
    // Cut to the capsule: across the axis soft at the sides, along it soft past both ends.
    x.globalCompositeOperation = 'destination-in';
    x.translate(a.x, a.y);
    x.rotate(Math.atan2(z.y - a.y, z.x - a.x));
    const across = x.createLinearGradient(0, -half * 1.6, 0, half * 1.6);
    across.addColorStop(0, 'rgba(0,0,0,0)');
    across.addColorStop(0.4, 'rgba(0,0,0,1)');
    across.addColorStop(0.6, 'rgba(0,0,0,1)');
    across.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = across;
    x.fillRect(-half * 2, -half * 1.6, len + half * 4, half * 3.2);
    x.clearRect(-half * 2, -half * 4, len + half * 4, half * 2.4);
    x.clearRect(-half * 2, half * 1.6, len + half * 4, half * 2.4);
    const along = x.createLinearGradient(-half, 0, len + half, 0);
    along.addColorStop(0, 'rgba(0,0,0,0)');
    along.addColorStop(half / (len + 2 * half), 'rgba(0,0,0,1)');
    along.addColorStop((len + half) / (len + 2 * half), 'rgba(0,0,0,1)');
    along.addColorStop(1, 'rgba(0,0,0,0)');
    x.globalCompositeOperation = 'destination-in';
    x.fillStyle = along;
    x.fillRect(-half * 2, -half * 2, len + half * 4, half * 4);
    src = {
      img: c,
      a: { x: P.x + a.x * P.s, y: P.y + a.y * P.s },
      z: { x: P.x + z.x * P.s, y: P.y + z.y * P.s },
    };
  }
  return (ctx, t, fade) => {
    if (fadeAt != null) {
      // paintAppear draws over the last 90% of the appearing; settle from our own moment instead.
      const T = 0.1 + 0.9 * t;
      fade = T > fadeAt ? 1 - easeInOut(clamp01((T - fadeAt) / (settle ?? 1 - fadeAt))) : 1;
    }
    const lit = fade * glow;
    // It walks: sets out from the source at once, steady through the middle, slowing at the edge.
    const q = clamp01((t - delay) / spread);
    const g = 0.6 * q + 0.4 * easeInOut(q);
    const k = 1 + (stretch - 1) * (1 - ease(clamp01((t - delay) / (spread * 0.6))));
    const soft = Math.max(24, reach * cs);
    const r = reach * g;
    const start = ease(clamp01((t - delay) / (spread * 0.12)));
    // One breath as the front reaches the edge: the hold swells and the bloom goes out past the card.
    const swell = Math.sin(Math.PI * clamp01((t - (delay + spread * sw[0])) / (spread * sw[1])));
    const out = ease(clamp01((t - (delay + spread * 0.6)) / (spread * 0.35)));
    // Behind the front: the deep cuts hold a warm light, mostly as their near bloom.
    const hold = 1 + breath * swell;
    if (start > 0) {
      const r1 = Math.max(0, r - soft * 1.2);
      const r0 = Math.min(r1, r * 0.3);
      buf.add(ctx, lit * start, (b) => { draw(b, plate.lines, hl * hold); draw(b, plate.near, hnr * hold); },
        (b) => shaped(b, origin, k, [[0, 1], [r0, 1], [r1, 1 - falloff], [r, 0]]));
    }
    // The crest: where the light is passing through the grooves right now.
    if (g > 0 && g < 1) {
      const crest = 0.95 * start * (1 - ease(clamp01((g - 0.85) / 0.15)));
      buf.add(ctx, crest * lit, (b) => { draw(b, plate.edge, 1); draw(b, plate.near, cn); },
        (b) => shaped(b, origin, k, [[r - soft * 1.6, 0], [r - soft * 0.45, 1], [r, 0]]));
    }
    // The leak: the far bloom, past the card's edge into the dark (its inside was cut back in build).
    const T = 0.1 + 0.9 * t;
    const early = fadeAt != null ? 1 - easeInOut(clamp01((T - fadeAt + 0.02) / 0.24)) : 1;
    const far = 0.28 * leak * out * (0.55 + 0.45 * swell) * early;
    if (far > 0.003) draw(ctx, plate.far, far * lit);
    // The source: lit along its axis first, then it gives way to the rest once the front has left it.
    if (src) {
      const on = ease(clamp01(t / ign));
      const off = 1 - (1 - (source.keep ?? 0.3)) * ease(clamp01((t - delay) / (spread * (source.yield ?? 0.45))));
      const run = ease(clamp01(t / (ign * 1.4)));
      const head = run * 1.3; // the lit part runs from `from` to `to`, a soft quarter ahead of it
      buf.add(ctx, (source.alpha ?? 0.25) * on * off * lit, (b) => draw(b, src.img, 1), head >= 1.3 ? null : (b) => {
        const m = b.createLinearGradient(src.a.x, src.a.y, src.z.x, src.z.y);
        m.addColorStop(0, 'rgba(0,0,0,1)');
        m.addColorStop(clamp01(head - 0.3), 'rgba(0,0,0,1)');
        m.addColorStop(Math.max(0.001, Math.min(1, head)), 'rgba(0,0,0,0)');
        b.fillStyle = m;
        b.fillRect(0, 0, w, h);
      });
    }
  };
}
