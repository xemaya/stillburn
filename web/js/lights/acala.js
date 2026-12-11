// The Immovable: the fire of the great aureole behind him takes hold first, climbing its flame
// tongues from their roots to the crown; from that ring of fire the light seeps both ways at once,
// in through the figure and out through the rock and the gate, the deepest cuts turning gold. Embers
// are born on the flame lines and rise slowly into the night, going out as they climb. Then it all
// settles back to silver. The sword is not where it begins, and the face stays dark.

import { bandMask, clamp01, dot, ease, easeInOut, glow, scratch } from './paint.js';
import { linePoints, placePlate, plateOptions } from './seep.js';

export const ms = 7000;
export const point = false;
export const plate = true;

// The flame tongues of the aureole on the card, as soft ellipses [u, v, ru, rv] (card fractions):
// the crown over his head, then down each side, the left reaching lowest.
const FLAMES = [
  [0.5, 0.225, 0.13, 0.062],
  [0.365, 0.29, 0.05, 0.085],
  [0.625, 0.29, 0.05, 0.08],
  [0.352, 0.41, 0.038, 0.06],
  [0.655, 0.36, 0.04, 0.06],
  [0.27, 0.52, 0.06, 0.13],
  [0.728, 0.42, 0.052, 0.075],
];
// What lies inside the fire but is not fire: the head and face, and the sword (Manjushri's).
const HEAD = [0.5, 0.385, 0.085, 0.1];
const SWORD = [[0.403, 0.32], [0.401, 0.6], 0.026];
// The lap [u, v, ru, rv] and the sash (from, to, half width) are broad pale cloth.
const LAP = [0.5, 0.705, 0.27, 0.07];
const SASH = [[0.6, 0.43], [0.51, 0.63], 0.05];
// The middle of the aureole, and how much taller than wide its ring is.
const MID = [0.5, 0.42];
const TALL = 1.35;
// Where the ring of fire lies, as radii from MID (in card widths, the height divided by TALL).
const RING = [0.15, 0.27];
// The fire takes hold at the roots of the flames on both sides and climbs round the ring to the
// crown: by angle about MID from straight up, each side reaching its lowest root (in card px).
const ROOTS = [118, 145].map((d) => (d * Math.PI) / 180); // right, left
const ROOT = 0.68; // the same climb by height alone, where the angle cannot be drawn
const TOP = 0.14;

const KINDLE = 0.15; // draw-time the fire takes to climb its flames
const DELAY = 0.13;
const SPREAD = 0.44;
const INWARD = 0.55; // the front reaches his middle in this share of the time it takes to reach the gate
const FADE_AT = 0.64;
const SETTLE = 0.3;

const smooth = (a, b, x) => { const q = clamp01((x - a) / (b - a)); return q * q * (3 - 2 * q); };

/** How far round the ring [u, v] lies, 0 at the crown and 1 at its side's lowest root. */
function round(u, v) {
  const dx = (u - MID[0]) * 896;
  const dy = (v - MID[1]) * 1200;
  return clamp01(Math.atan2(Math.abs(dx), -dy) / ROOTS[dx < 0 ? 1 : 0]);
}

/** How much of the aureole's fire lies at [u, v]: 1 in a flame, 0 off it, the head and sword cut out. */
function fire(u, v) {
  let f = 0;
  for (const [cu, cv, ru, rv] of FLAMES) {
    const e = Math.sqrt(((u - cu) / ru) ** 2 + ((v - cv) / rv) ** 2);
    f = Math.max(f, smooth(1.05, 0.6, e));
  }
  if (f <= 0) return 0;
  const hd = Math.sqrt(((u - HEAD[0]) / HEAD[2]) ** 2 + ((v - HEAD[1]) / HEAD[3]) ** 2);
  f *= smooth(0.85, 1.15, hd);
  const [[su, sv], [eu, ev], sw] = SWORD;
  const q = clamp01(((u - su) * (eu - su) + (v - sv) * (ev - sv)) / ((eu - su) ** 2 + (ev - sv) ** 2));
  const ds = Math.hypot(u - (su + q * (eu - su)), (v - (sv + q * (ev - sv))) * 1.34);
  return f * smooth(sw * 0.75, sw * 1.3, ds);
}

// Only the carved ridges carry gold; the lap and the rock, broad and pale, are held back low on the
// card; the far bloom escapes from the fire's side of the card and never fills the arch.
plateOptions('acala', {
  cut: [0.45, 0.9],
  curve: 1.8,
  ridge: [0.04, 0.18],
  detail: 3,
  figure: [0.5, 0.5, 0.38, 0.45],
  below: [0.56, 0.86, 0.55],
  halo: { near: 0.55, wide: 0.45, wideR: 11, from: [0.5, 0.3], lean: 0.8, hollow: [0.14, 0.2, 0.86, 0.97], floor: 0.66, roofCap: 0.1, crown: 0.15, over: 0.35, rays: 0.3 },
});

/** The fire's own lines, in a deeper gold, made once per plate: the lines and their near bloom. */
function fireOf(engraving) {
  if (engraving.acalaFire) return engraving.acalaFire;
  const { pw, ph, ox, oy, W, H } = engraving;
  const c = document.createElement('canvas');
  c.width = pw;
  c.height = ph;
  const x = c.getContext('2d', { willReadFrequently: true });
  x.drawImage(engraving.lines, 0, 0);
  x.globalAlpha = 0.5;
  x.drawImage(engraving.near, 0, 0);
  x.globalAlpha = 1;
  const d = x.getImageData(0, 0, pw, ph);
  const px = d.data;
  for (let y = 0; y < ph; y++) {
    const v = (y - oy) / H;
    if (v < 0.1 || v > 0.72) { for (let i = y * pw * 4; i < (y + 1) * pw * 4; i += 4) px[i + 3] = 0; continue; }
    for (let k = 0; k < pw; k++) {
      const i = (y * pw + k) * 4;
      if (!px[i + 3]) continue;
      const f = fire((k - ox) / W, v);
      px[i] = 255;
      px[i + 1] = 188;
      px[i + 2] = 108;
      px[i + 3] = Math.round(px[i + 3] * f);
    }
  }
  x.putImageData(d, 0, 0);
  engraving.acalaFire = c;
  return c;
}

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const P = placePlate(engraving, rect);
  const flames = fireOf(engraving);
  const kindleBuf = scratch(w, h, dpr);
  const holdBuf = scratch(w, h, dpr);
  const crestBuf = scratch(w, h, dpr);
  const C = at(MID);
  const s = rect.width / 330; // sizes are tuned on a 330px card
  const R0 = RING[0] * rect.width;
  const R1 = RING[1] * rect.width;
  const RM = (R0 + R1) / 2;
  // How far out the front goes: to the farthest corner of the card, in the ring's own measure.
  const reach = Math.max(...[[0, 0], [1, 0], [0, 1], [1, 1]].map(([u, v]) => {
    const p = at([u, v]);
    return Math.hypot(p.x - C.x, (p.y - C.y) / TALL);
  })) + 20 * s;
  const soft = Math.max(22 * s, reach * 0.17);
  const inDist = RM + soft * 1.4; // the inward front goes past the middle, so nothing is left unlit
  const outDist = reach - RM;
  // The face: the same oval the reviewer sees, a little wider; nothing of the light falls in it.
  const face = { x: C.x, y: at([0, 0.39]).y, rx: 0.085 * rect.width, ry: 0.095 * rect.height };
  // The broad pale cloth (the lap, and the sash across him) keeps little of what passes it: gold
  // belongs in the cuts, not washed over cloth.
  const lap = { x: C.x, y: at([0, LAP[1]]).y, rx: LAP[2] * rect.width, ry: LAP[3] * rect.height, cut: 0.75 };
  const sa = at(SASH[0]);
  const sz = at(SASH[1]);
  const sash = { a: sa, len: Math.hypot(sz.x - sa.x, sz.y - sa.y), th: Math.atan2(sz.y - sa.y, sz.x - sa.x), half: SASH[2] * rect.width, cut: 0.6 };
  const ba = at(SWORD[0]);
  const bz = at(SWORD[1]);
  const blade = {
    a: ba, len: Math.hypot(bz.x - ba.x, bz.y - ba.y), th: Math.atan2(bz.y - ba.y, bz.x - ba.x),
    half: SWORD[2] * 1.2 * rect.width, cut: 0.82,
  };

  // A mask that is radial about C in the ring's measure (an ellipse TALL times taller than wide).
  const ringMask = (b, f) => {
    const rmax = reach + soft;
    const n = 56;
    const stops = [];
    for (let i = 0; i <= n; i++) {
      const r = (rmax * i) / n;
      stops.push([r, clamp01(f(r))]);
    }
    b.save();
    b.translate(C.x, C.y);
    b.scale(1, TALL);
    b.translate(-C.x, -C.y);
    bandMask(b, C, stops, w, h / TALL + Math.abs(C.y) * 2);
    b.restore();
    // The face is cut out of every light that passes it.
    b.globalCompositeOperation = 'destination-out';
    b.save();
    b.translate(face.x, face.y);
    b.scale(1, face.ry / face.rx);
    const g = b.createRadialGradient(0, 0, 0, 0, 0, face.rx);
    g.addColorStop(0, 'rgba(0,0,0,1)');
    g.addColorStop(0.7, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    b.fillStyle = g;
    b.fillRect(-face.rx, -face.rx, face.rx * 2, face.rx * 2);
    b.restore();
    // The sword is Manjushri's light, not his: it keeps only a little of what passes it.
    b.save();
    b.translate(blade.a.x, blade.a.y);
    b.rotate(blade.th);
    const across = b.createLinearGradient(0, -blade.half, 0, blade.half);
    across.addColorStop(0, 'rgba(0,0,0,0)');
    across.addColorStop(0.3, `rgba(0,0,0,${blade.cut})`);
    across.addColorStop(0.7, `rgba(0,0,0,${blade.cut})`);
    across.addColorStop(1, 'rgba(0,0,0,0)');
    b.fillStyle = across;
    b.fillRect(-blade.half, -blade.half, blade.len + blade.half * 2, blade.half * 2);
    b.restore();
    b.save();
    b.translate(lap.x, lap.y);
    b.scale(1, lap.ry / lap.rx);
    const lg = b.createRadialGradient(0, 0, 0, 0, 0, lap.rx);
    lg.addColorStop(0, `rgba(0,0,0,${lap.cut})`);
    lg.addColorStop(0.75, `rgba(0,0,0,${lap.cut})`);
    lg.addColorStop(1, 'rgba(0,0,0,0)');
    b.fillStyle = lg;
    b.fillRect(-lap.rx, -lap.rx, lap.rx * 2, lap.rx * 2);
    b.restore();
    b.save();
    b.translate(sash.a.x, sash.a.y);
    b.rotate(sash.th);
    const sg = b.createLinearGradient(0, -sash.half, 0, sash.half);
    sg.addColorStop(0, 'rgba(0,0,0,0)');
    sg.addColorStop(0.35, `rgba(0,0,0,${sash.cut})`);
    sg.addColorStop(0.65, `rgba(0,0,0,${sash.cut})`);
    sg.addColorStop(1, 'rgba(0,0,0,0)');
    b.fillStyle = sg;
    b.fillRect(0, -sash.half, sash.len, sash.half * 2);
    b.restore();
  };
  const drawPlate = (b, img, a) => {
    if (a <= 0.003) return;
    b.globalAlpha = Math.min(1, a);
    b.drawImage(img, P.x, P.y, P.w, P.h);
    if (a > 1) { b.globalAlpha = Math.min(1, a - 1); b.drawImage(img, P.x, P.y, P.w, P.h); }
  };

  // How far round the ring the fire has climbed at draw-time t (1.2: past the crown, all alight).
  const climbed = (t) => { const q = clamp01((t + 0.02) / KINDLE); return 1.2 * (0.5 * q + 0.5 * easeInOut(q)); };
  const climb = (t) => ROOT - (ROOT - TOP) * climbed(t) / 1.2;
  // The two fronts at draw-time t: in toward the middle, out toward the gate (radii in the ring's measure).
  const fronts = (t) => {
    const q = clamp01((t - DELAY) / SPREAD);
    const g = 0.6 * q + 0.4 * easeInOut(q);
    const qi = clamp01((t - DELAY) / (SPREAD * INWARD));
    const gi = 0.5 * qi + 0.5 * easeInOut(qi);
    return { rin: RM - inDist * gi, rout: RM + outDist * g, g, gi };
  };

  // The embers: born on the flame lines, never on the head or sword; the same fire every time.
  let seed = 11;
  const rand = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let q = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q;
    return ((q ^ (q >>> 14)) >>> 0) / 4294967296;
  };
  const taken = [];
  const apart = 9 * s;
  const pad = 24 * s;
  // The left flames are the larger: each side gets its share, and the crown its own.
  const share = [0, 0, 0];
  const embers = linePoints(engraving, 45, (u, v) => {
    if (fire(u, v) < 0.6) return false;
    const p = at([u, v]);
    if (taken.some((o) => Math.hypot(o.x - p.x, o.y - p.y) < apart)) return false;
    const k = v < 0.27 && Math.abs(u - 0.5) < 0.12 ? 2 : u < 0.5 ? 0 : 1;
    if (share[k] >= (k === 2 ? 12 : 16)) return false;
    share[k]++;
    taken.push(p);
    return true;
  }, rand).map(([u, v], i) => {
    const p = at([u, v]);
    // Born once the fire has climbed past it, then one at a time through the whole burning.
    let lit = 0;
    for (; lit < KINDLE && climbed(lit) < 1.05 - round(u, v); lit += 0.005);
    // (not before the fire has gathered: the first ones must not outshine it)
    const b0 = Math.max(lit + 0.02, 0.26);
    const born = b0 + rand() * (0.48 - b0);
    // Up, leaning a little away from him, as heat lifts off the fire; never down, never inward.
    const side = Math.sign(u - 0.5) || 1;
    const crown = v < 0.27 && Math.abs(u - 0.5) < 0.12;
    const lean = crown ? (rand() - 0.5) * 0.16 : side * (0.15 + rand() * 0.45);
    // The crown's go farther and unevenly, so they never cross the roof as one crowd.
    let go = (150 + rand() * 170) * s * (v > 0.45 ? 0.8 : 1) * (crown ? 1.15 + rand() * 0.3 : 1);
    if (p.y - go < pad) go = Math.max(10 * s, p.y - pad);
    const ex = p.x + lean * go;
    if (ex < pad || ex > w - pad) go *= 0.5;
    return {
      x: p.x, y: p.y, lean, go, born,
      life: 0.3 + rand() * 0.15,
      r: (1 + rand() * 0.9) * s,
      sway: (2 + rand() * 4) * s,
      ph: rand() * Math.PI * 2,
      big: i % 5 === 0,
    };
  });

  return (ctx, t, fade) => {
    const T = 0.1 + 0.9 * t;
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / SETTLE)) : 1;
    const lit = settle;
    const { rin, rout, g, gi } = fronts(t);
    const start = ease(clamp01((t - DELAY) / (SPREAD * 0.12)));
    // One breath as the outward front nears the gate.
    const swell = Math.sin(Math.PI * clamp01((t - (DELAY + SPREAD * 0.7)) / (SPREAD * 0.7)));
    const out = ease(clamp01((t - (DELAY + SPREAD * 0.6)) / (SPREAD * 0.35)));

    // The fire: it climbs its flames from the roots to the crown, then burns on, steady and calm, a
    // slow brightness rising through it; it gives way to the rest once the front has left it.
    const yv = climb(t);
    // It catches low and gathers strength as it burns, then gives some of it to the rest.
    const on = ease(clamp01(t / 0.04)) * (0.55 + 0.45 * easeInOut(clamp01((t - 0.06) / 0.3)));
    const give = 1 - 0.2 * ease(clamp01((t - DELAY - SPREAD * 0.4) / (SPREAD * 0.6)));
    const fireA = 0.85 * on * give * (1 + 0.12 * swell) * lit;
    if (fireA > 0.003) {
      kindleBuf.add(ctx, Math.min(1, fireA), (b) => { b.globalAlpha = 1; b.drawImage(flames, P.x, P.y, P.w, P.h); }, (b) => {
        if (b.createConicGradient) {
          // Round the ring: from straight up, clockwise; the right side first, then the left.
          const th = 1 - climbed(t);
          const m = b.createConicGradient(-Math.PI / 2, C.x, C.y);
          const n = 72;
          for (let i = 0; i <= n; i++) {
            const pos = i / n;
            const ang = Math.min(pos, 1 - pos) * Math.PI * 2;
            const f = clamp01(ang / ROOTS[pos <= 0.5 ? 0 : 1]);
            m.addColorStop(pos, `rgba(0,0,0,${smooth(th - 0.12, th + 0.06, f).toFixed(3)})`);
          }
          b.fillStyle = m;
        } else {
          const y0 = at([0, yv]).y;
          const sf = 0.07 * rect.height;
          const m = b.createLinearGradient(0, y0 + sf, 0, y0 - sf);
          m.addColorStop(0, 'rgba(0,0,0,1)');
          m.addColorStop(1, 'rgba(0,0,0,0)');
          b.fillStyle = m;
        }
        b.fillRect(0, 0, w, h);
        // The steady heat: a long, slow swell travelling up the flames (one every couple of seconds).
        if (t > KINDLE * 0.6) {
          b.globalCompositeOperation = 'destination-in';
          const top = at([0, 0.1]).y;
          const bot = at([0, 0.72]).y;
          const hm = b.createLinearGradient(0, bot, 0, top);
          const k = Math.min(1, (t - KINDLE * 0.6) / 0.1);
          const ph = (t * ms) / 1000 * 0.45;
          for (let i = 0; i <= 8; i++) {
            const a = 1 - 0.22 * k * (0.5 + 0.5 * Math.sin(Math.PI * 2 * (i / 8 * 1.3 - ph)));
            hm.addColorStop(i / 8, `rgba(0,0,0,${a})`);
          }
          b.fillStyle = hm;
          b.fillRect(0, 0, w, h);
        }
      });
    }
    if (fireA > 1) kindleBuf.add(ctx, fireA - 1, (b) => b.drawImage(flames, P.x, P.y, P.w, P.h));

    // Behind the fronts: the deep cuts hold a warm light, dimmer the farther from the fire.
    if (start > 0) {
      // (the breath goes into the drawing: the buffer's own alpha stops at 1)
      const hold = 1 + 0.5 * swell;
      holdBuf.add(ctx, start * lit, (b) => { drawPlate(b, engraving.lines, 0.3 * hold); drawPlate(b, engraving.near, 0.06 * hold); }, (b) => ringMask(b, (r) => {
        const inner = smooth(rin, rin + soft * 1.2, r);
        const outer = smooth(rout, rout - soft * 1.2, r);
        const level = r < R0 ? 1 - 0.6 * (1 - r / R0) : 1 - 0.7 * clamp01((r - R1) / (reach - R1));
        return inner * outer * level;
      }));
    }
    // The crests: where the light is passing through the grooves right now, inward and outward.
    const ci = 0.22 * start * (1 - ease(clamp01((gi - 0.7) / 0.3)));
    const co = 0.75 * start * (1 - ease(clamp01((g - 0.85) / 0.15)));
    if ((ci > 0.003 || co > 0.003) && g < 1) {
      const bump = (r, a, b2) => (r < a || r > b2 ? 0 : r < a + (b2 - a) * 0.3 ? smooth(a, a + (b2 - a) * 0.3, r) : smooth(b2, a + (b2 - a) * 0.3, r));
      crestBuf.add(ctx, lit, (b) => { drawPlate(b, engraving.edge, 1); drawPlate(b, engraving.near, 0.08); }, (b) => ringMask(b, (r) => Math.max(
        ci * bump(r, rin, rin + soft * 1.6),
        co * bump(r, rout - soft * 1.6, rout),
      )));
    }
    // The leak: the far bloom, past the card's edge into the dark, breathing once.
    const early = 1 - easeInOut(clamp01((T - FADE_AT + 0.02) / 0.18));
    const far = 0.28 * 1.2 * out * (0.55 + 0.45 * swell) * early * lit;
    drawPlate(ctx, engraving.far, far);

    // The embers: each rises off its flame, swaying a little, cooling as it climbs, and goes out.
    for (const e of embers) {
      const age = (t - e.born) / e.life;
      if (age <= 0 || age >= 1) continue;
      const lift = 0.75 * age + 0.25 * ease(age);
      const x = e.x + e.lean * e.go * lift + e.sway * Math.sin(e.ph + age * 3.2);
      const y = e.y - e.go * lift;
      // Quieter while crossing the gate's roof, so the stone never wears a crowd of them.
      const roof = smooth(rect.top - 12 * s, rect.top + 0.03 * rect.height, y) * smooth(rect.top + 0.22 * rect.height, rect.top + 0.16 * rect.height, y);
      const a = clamp01(age / 0.06) * Math.pow(1 - age, 0.9) * smooth(0.18, 0.32, t) * (1 - 0.4 * roof) * settle;
      if (a <= 0.003) continue;
      const cool = age;
      const col = `255,${Math.round(226 - 40 * cool)},${Math.round(168 - 62 * cool)}`;
      glow(ctx, x, y, (e.big ? 10 : 7) * s * (1 - 0.3 * cool), col, 0.4 * a);
      dot(ctx, x, y, e.r * (e.big ? 1.3 : 1) * (1 - 0.35 * cool), `rgb(${col})`, a);
    }
  };
}
