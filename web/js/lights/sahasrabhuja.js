// Thousand Arms: the light wakes in the joined palms at the chest, then goes out along the great
// ring of arms behind him, one arm after another, climbing both sides from the lowest hands to the
// raised ones above the crown, and a soft mote leaves each hand as it lights. From there it seeps
// into the rest of the engraving and the gate, breathes once past the card into the dark, and
// settles back to silver. No point at the brow, and the dark face is never lit.

import { GOLD, clamp01, dot, ease, easeInOut, glow, wobble } from './paint.js';
import { placePlate, plateOptions, seep } from './seep.js';

export const ms = 7600;
export const point = false;
export const plate = true;

// The joined palms (card fractions): wrists, and the fingertips just under the chin.
const WRIST = [0.502, 0.552];
const TIPS = [0.502, 0.47];
const PALMS = [0.502, 0.51];
// The ring of arms turns about this point; its angles are measured from straight down, both sides.
const HUB = [0.5, 0.454];
// Each arm: its angle (degrees from down) and the hand at its end (card fractions), left then right.
const ARMS = [
  [44, 0.246, 0.648], [59, 0.201, 0.586], [76, 0.209, 0.508], [92, 0.201, 0.448], [106, 0.238, 0.398], [131, 0.282, 0.308], [150, 0.368, 0.286],
  [44, 0.746, 0.648], [56, 0.776, 0.592], [74, 0.782, 0.514], [89, 0.776, 0.458], [107, 0.746, 0.398], [122, 0.709, 0.358], [148, 0.634, 0.292],
];
// The face and crown are left out of the ring (card fractions; radii in card heights).
const HEAD = [0.5, 0.33, 0.078, 0.115];

// Draw-time of the sweep: from the lowest pair (lit by the lead) up to the top of the ring.
const SWEEP = [0.18, 0.48];
const PHI = [30, 172]; // degrees from down, where the sweep starts and ends
const LEAD = [0.07, 0.2]; // draw-time over which the light runs from the palms out to the ring
const SOFT = 6; // degrees: the sweep's soft edge
const PAST = 14; // degrees: where it lingers, just past each pair of arms
const HOLD = 0.4; // the arms' light behind the sweep
const LEAD_FLARE = 0.7; // the lead's light as it runs out, and each arm's flare as it lights:
const FLARE = 0.8; // both stay below the palms'
const RING_A = 1; // the ring's light at its fullest
const THIN = [0.3, 0.65]; // the ring keeps only its strong lines: the alpha ramp over which they are kept
const RING_GAIN = 1.8; // and what it keeps is made stronger: a crisp line, not a tint
const RING_GOLD = [255, 188, 100]; // and carries them in a deeper gold than the rest
const SEEP_GAIN = 0.5; // the seep's own lines over the arms, thinned the same way
const FAR_ARMS = 0.75; // how much of the far bloom is taken off the arms
const GLINT = [0.82, 1]; // the ring's strongest lines, which glint with the breath: alpha ramp
const GLINT_A = 1; // and how strongly
const GLINT_GOLD = [255, 150, 60]; // and in what gold
// The palms' own light: how strong, its gold, and the oval it is held to (card widths, heights).
const PALM_A = 1; // eases to 0.8 once the arms are lit, then swells with the breath
const PALM_GOLD = '255,194,112';
const PALM_R = [0.04, 0.048];
const PALM_PASSES = 2; // how many times their outlines are laid down (they are fine and faint)
const CORE = '255,236,196'; // a mote's warm core
const DELAY = 0.3;
const SPREAD = 0.36;
const FADE_AT = 0.68;
const SETTLE = 0.29;

const smooth = (a, b, x) => { const u = clamp01((x - a) / (b - a)); return u * u * (3 - 2 * u); };

// The engraving's light: only its carved ridges carry gold, so the broad pale arms, robes and lap
// stay silver; the big pale shapes low on the card held back; a halo that escapes nearest the palms
// and the ring, never filling the arch.
plateOptions('sahasrabhuja', {
  cut: [0.45, 0.9],
  curve: 2,
  ridge: [0.1, 0.24],
  detail: 3,
  figure: [0.5, 0.52, 0.38, 0.46],
  below: [0.58, 0.85, 0.45],
  halo: { near: 0.45, wide: 0.55, wideR: 11, from: HUB, lean: 0.75, hollow: [0.14, 0.2, 0.86, 0.97], floor: 0.8, roofCap: 0.25, crown: 0.25, over: 0.55, rays: 0 },
});

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const H = rect.height;
  // The far bloom is made from the card's own brightness, and the left pillar is paler than the
  // right: left as it is, the breath would lean to that side. It is evened out with its mirror image
  // (the padded plate is symmetric about the card's centre).
  const even = (img) => {
    const c = document.createElement('canvas');
    c.width = img.width;
    c.height = img.height;
    const x = c.getContext('2d');
    if (!x) return img;
    x.globalAlpha = 0.5;
    x.drawImage(img, 0, 0);
    x.globalCompositeOperation = 'lighter';
    x.translate(img.width, 0);
    x.scale(-1, 1);
    x.drawImage(img, 0, 0);
    // And it lies on the arms only thinly: over their broad pale shapes it would read as cream.
    x.setTransform(1, 0, 0, 1, 0, 0);
    x.globalCompositeOperation = 'destination-out';
    x.translate(engraving.ox + engraving.W * HUB[0], engraving.oy + engraving.H * HUB[1]);
    x.scale(1, 1.3);
    const r = engraving.H * 0.25;
    const g = x.createRadialGradient(0, 0, 0, 0, 0, r * 1.2);
    g.addColorStop(0, `rgba(0,0,0,${FAR_ARMS})`);
    g.addColorStop(0.8, `rgba(0,0,0,${FAR_ARMS})`);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-img.width, -img.height, img.width * 2, img.height * 2);
    return c;
  };
  // Over the arms (the ring's band) the seep's lines are thinned as the ring's are: only the strong
  // lines are kept, so the broad pale arms stay silver through the breath. Elsewhere they are as made.
  const thinned = (img, bloom = false) => {
    const c = document.createElement('canvas');
    c.width = img.width;
    c.height = img.height;
    const x = c.getContext('2d', { willReadFrequently: true });
    if (!x) return img;
    x.drawImage(img, 0, 0);
    const u0 = engraving.ox + engraving.W * 0.1;
    const v0 = engraving.oy + engraving.H * 0.15;
    const cw = Math.round(engraving.W * 0.8);
    const ch = Math.round(engraving.H * 0.62);
    const d = x.getImageData(Math.round(u0), Math.round(v0), cw, ch);
    const px = d.data;
    const aspect = engraving.W / engraving.H;
    for (let j = 0; j < ch; j++) {
      // Card fractions of this row, and its height above the hub in card heights.
      const v = (Math.round(v0) + j - engraving.oy) / engraving.H;
      const dy = v - HUB[1];
      for (let i = 0; i < cw; i++) {
        const k = (j * cw + i) * 4 + 3;
        if (!px[k]) continue;
        const u = (Math.round(u0) + i - engraving.ox) / engraving.W;
        const dx = (u - HUB[0]) * aspect;
        // Only within the ring's band (as the ring's own), and not the lap below it.
        const e = Math.hypot(dx, dy / 1.3) / 0.25;
        const inRing = smooth(0.2, 0.32, e) * smooth(1.15, 1.0, e) * smooth(28, 40, Math.atan2(Math.abs(dx), dy) * 57.2958);
        if (inRing <= 0) continue;
        const a = px[k] / 255;
        // A bloom (soft, no lines in it to keep) is mostly taken off the arms.
        const kept = bloom ? 0.1 * a : Math.min(1, SEEP_GAIN * smooth(THIN[0], THIN[1], a) * a);
        px[k] = Math.round(255 * (a + inRing * (kept - a)));
      }
    }
    x.putImageData(d, Math.round(u0), Math.round(v0));
    return c;
  };
  const base = seep({
    rect, w, h, dpr, plate: { ...engraving, lines: thinned(engraving.lines), edge: thinned(engraving.edge), near: thinned(engraving.near, true), far: even(engraving.far) },
    origin: at(PALMS),
    reach: H * 0.8,
    delay: DELAY,
    spread: SPREAD,
    stretch: 1.1,
    leak: 1.5,
    breath: 0.45,
    // The passing front is held down (the arms are already lit, and their broad pale shapes must
    // not flash cream as it crosses them); the hold behind it is raised to match.
    glow: 0.6,
    fadeAt: FADE_AT,
    settle: SETTLE,
    hold: { lines: 1, near: 0.08, falloff: 0.6 },
    crest: { near: 0.03, soft: 0.14 },
    swell: [0.7, 0.7],
  });

  const P = placePlate(engraving, rect);
  const hub = at(HUB);
  const s = rect.width / 330; // sizes are tuned on a 330px card
  // The ring is drawn in a buffer of its own, only as large as the ring: the lines of the arms and
  // their petals, cut once to the band where they lie, with the head left out.
  const RX = H * 0.25;
  const RY = RX * 1.3;
  const bx = Math.max(0, Math.floor(hub.x - RX * 1.15));
  const by = Math.max(0, Math.floor(hub.y - RY * 1.15));
  const bw = Math.min(w, Math.ceil(hub.x + RX * 1.15)) - bx;
  const bh = Math.min(h, Math.ceil(hub.y + RY * 1.15)) - by;
  const make = () => {
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(bw * dpr));
    c.height = Math.max(1, Math.round(bh * dpr));
    return c;
  };
  const raw = make();
  {
    const b = raw.getContext('2d');
    if (b) {
      b.setTransform(dpr, 0, 0, dpr, -bx * dpr, -by * dpr);
      b.globalCompositeOperation = 'lighter';
      b.drawImage(engraving.lines, P.x, P.y, P.w, P.h);
      // The band: an ellipse a little taller than wide, so it holds the petals but not the pillars.
      b.globalCompositeOperation = 'destination-in';
      b.save();
      b.translate(hub.x, hub.y);
      b.scale(1, RY / RX);
      const band = b.createRadialGradient(0, 0, 0, 0, 0, RX * 1.12);
      band.addColorStop(0, 'rgba(0,0,0,0)');
      band.addColorStop(0.04, 'rgba(0,0,0,0)');
      band.addColorStop(0.2, 'rgba(0,0,0,1)');
      band.addColorStop(0.88, 'rgba(0,0,0,1)');
      band.addColorStop(1, 'rgba(0,0,0,0)');
      b.fillStyle = band;
      b.fillRect(-w, -h, w * 2, h * 2);
      b.restore();
      // The head: out.
      b.globalCompositeOperation = 'destination-out';
      const head = at(HEAD);
      b.save();
      b.translate(head.x, head.y);
      b.scale(1, HEAD[3] / HEAD[2]);
      const hr = HEAD[2] * H;
      const hole = b.createRadialGradient(0, 0, 0, 0, 0, hr * 1.25);
      hole.addColorStop(0, 'rgba(0,0,0,1)');
      hole.addColorStop(0.8, 'rgba(0,0,0,1)');
      hole.addColorStop(1, 'rgba(0,0,0,0)');
      b.fillStyle = hole;
      b.fillRect(-w, -h, w * 2, h * 2);
      b.restore();
    }
  }
  // Within the arms, only their drawn edges and the things the hands hold carry the light: the
  // faint grain inside the broad pale arms is let go, so they never turn cream; and a deeper gold
  // than the rest, so on the pale arms it still reads as gold.
  // (The lead alone runs through all of them, `raw`: between the chest and the lowest hands few
  // strong lines would be left to carry it.)
  const baked = make();
  {
    const b = baked.getContext('2d', { willReadFrequently: true });
    if (b) b.drawImage(raw, 0, 0);
    if (b && baked.width > 1) {
      const d = b.getImageData(0, 0, baked.width, baked.height);
      const px = d.data;
      for (let i = 0; i < px.length; i += 4) {
        const a = px[i + 3] / 255;
        px[i] = RING_GOLD[0];
        px[i + 1] = RING_GOLD[1];
        px[i + 2] = RING_GOLD[2];
        px[i + 3] = Math.round(255 * Math.min(1, RING_GAIN * smooth(THIN[0], THIN[1], a) * a));
      }
      b.putImageData(d, 0, 0);
    }
  }
  // The glint: of those, only the strongest (the hands, what they hold, the arms' crisp outlines),
  // which catch the light as it breathes.
  const glint = make();
  {
    const b = glint.getContext('2d', { willReadFrequently: true });
    if (b && glint.width > 1) {
      b.drawImage(baked, 0, 0);
      const d = b.getImageData(0, 0, glint.width, glint.height);
      const px = d.data;
      // In a deeper gold than the ring's: stacked on the pale arms, red saturates first, and a
      // lighter gold would turn lemon.
      for (let i = 0; i < px.length; i += 4) {
        px[i] = GLINT_GOLD[0];
        px[i + 1] = GLINT_GOLD[1];
        px[i + 2] = GLINT_GOLD[2];
        px[i + 3] = Math.round(255 * smooth(GLINT[0], GLINT[1], px[i + 3] / 255));
      }
      b.putImageData(d, 0, 0);
    }
  }
  const live = make();
  const lx = live.getContext('2d');

  // The palms, made once in a buffer of their own: their outlines in gold, several times over (they
  // are fine lines and must still lead), cut to a soft oval that stops below the chin.
  const pc = at(PALMS);
  const prx = rect.width * PALM_R[0];
  const pry = H * PALM_R[1];
  const px0 = Math.floor(pc.x - prx * 1.3);
  const py0 = Math.floor(pc.y - pry * 1.3);
  const pw = Math.ceil(prx * 2.6);
  const ph = Math.ceil(pry * 2.6);
  const palmCanvas = () => {
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(pw * dpr));
    c.height = Math.max(1, Math.round(ph * dpr));
    return c;
  };
  const palms = palmCanvas();
  {
    const b = palms.getContext('2d');
    if (b) {
      b.setTransform(dpr, 0, 0, dpr, -px0 * dpr, -py0 * dpr);
      b.globalCompositeOperation = 'lighter';
      // Drawn four times a little apart, so the grain in their outlines closes into a clean line.
      const o = 0.45;
      for (let k = 0; k < PALM_PASSES; k++) {
        for (const [dx, dy] of [[-o, -o], [o, -o], [-o, o], [o, o]]) b.drawImage(engraving.lines, P.x + dx, P.y + dy, P.w, P.h);
        b.drawImage(engraving.edge, P.x, P.y, P.w, P.h);
      }
      b.globalAlpha = 0.12;
      b.drawImage(engraving.near, P.x, P.y, P.w, P.h);
      b.globalAlpha = 1;
      b.globalCompositeOperation = 'source-in';
      b.fillStyle = `rgb(${PALM_GOLD})`;
      b.fillRect(px0, py0, pw, ph);
      b.globalCompositeOperation = 'destination-in';
      b.save();
      b.translate(pc.x, pc.y);
      b.scale(1, pry / prx);
      const g = b.createRadialGradient(0, 0, 0, 0, 0, prx * 1.25);
      g.addColorStop(0, 'rgba(0,0,0,1)');
      g.addColorStop(0.7, 'rgba(0,0,0,1)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      b.fillStyle = g;
      b.fillRect(-pw, -ph * 2, pw * 2, ph * 4);
      b.restore();
    }
  }
  const palmLive = palmCanvas();
  const plx = palmLive.getContext('2d');
  const wrist = at(WRIST);
  const tips = at(TIPS);
  // The palms light from the wrists up to the fingertips, then hold through the peak.
  const palmsAt = (ctx, a, t) => {
    if (a <= 0.003) return;
    const head = ease(clamp01(t / 0.14)) * 1.3;
    ctx.globalAlpha = Math.min(1, a);
    if (head >= 1.3 || !plx) {
      ctx.drawImage(palms, px0, py0, pw, ph);
      if (a > 1.003) { ctx.globalAlpha = Math.min(1, a - 1); ctx.drawImage(palms, px0, py0, pw, ph); }
      return;
    }
    plx.setTransform(dpr, 0, 0, dpr, -px0 * dpr, -py0 * dpr);
    plx.globalCompositeOperation = 'source-over';
    plx.globalAlpha = 1;
    plx.clearRect(px0, py0, pw, ph);
    plx.drawImage(palms, px0, py0, pw, ph);
    plx.globalCompositeOperation = 'destination-in';
    const m = plx.createLinearGradient(wrist.x, wrist.y + pry * 0.3, tips.x, tips.y - pry * 0.3);
    m.addColorStop(0, 'rgba(0,0,0,1)');
    m.addColorStop(clamp01(head - 0.3), 'rgba(0,0,0,1)');
    m.addColorStop(Math.max(0.001, Math.min(1, head)), 'rgba(0,0,0,0)');
    plx.fillStyle = m;
    plx.fillRect(px0, py0, pw, ph);
    ctx.drawImage(palmLive, px0, py0, pw, ph);
  };

  // First the lead: the light runs out from the palms along the lowest arms to their hands (a
  // radial front, in their wedge only). Then the sweep moves on arm by arm: quickly between two
  // arms, lingering just past each one, so each lights in turn. Its knots sit a little beyond each
  // pair of arms (degrees from down).
  const pairs = [];
  for (let i = 0; i < ARMS.length / 2; i++) pairs.push((ARMS[i][0] + ARMS[i + ARMS.length / 2][0]) / 2);
  const knots = [...pairs.map((a) => a + PAST), PHI[1]];
  const steps = knots.length - 1;
  const front = (t) => {
    if (t < SWEEP[0]) return t < LEAD[0] ? PHI[0] : knots[0];
    const x = clamp01((t - SWEEP[0]) / (SWEEP[1] - SWEEP[0])) * steps;
    const i = Math.min(steps - 1, Math.floor(x));
    const f = x - i;
    return knots[i] + (knots[i + 1] - knots[i]) * (0.25 * f + 0.75 * f * f * (3 - 2 * f));
  };
  // Draw-time at which the sweep has lit arm k (its front crosses the arm's own angle); the lowest
  // pair is lit by the lead, as it reaches their hands.
  const litAt = (phi) => {
    let lo = SWEEP[0];
    let hi = 1;
    for (let i = 0; i < 14; i++) {
      const m = (lo + hi) / 2;
      if (front(m) >= phi + SOFT * 0.5) hi = m; else lo = m;
    }
    return hi;
  };
  const flares = pairs.map((phi, i) => ({ phi, t: i === 0 ? LEAD[1] - 0.02 : litAt(phi) }));
  const gate = (phi) => smooth(28, 40, phi);
  // The ring's mask at draw-time t: a conic gradient from straight down, the same on both sides.
  // Behind the sweep the arms hold; each arm flares as it lights, then settles to the hold.
  const STOPS = 72;
  const profile = (t, hold) => {
    const phiF = front(t);
    return (phi) => {
      // The lead runs out from the chest, its front drawn by the radial mask, in a wedge a little
      // wider than the lowest arms; it stays below the palms' own light.
      const lf = LEAD_FLARE * smooth(LEAD[0], LEAD[0] + 0.02, t) * (1 - smooth(LEAD[1] - 0.02, LEAD[1] + 0.12, t))
        * smooth(18, 30, phi) * (1 - smooth(50, 58, phi));
      let f = 0;
      for (const fl of flares.slice(1)) {
        const age = t - fl.t;
        if (age < -0.03 || age > 0.14) continue;
        const k = age < 0 ? smooth(-0.03, 0, age) : 1 - smooth(0, 0.14, age);
        f = Math.max(f, FLARE * k * (1 - smooth(5, 11, Math.abs(phi - fl.phi))));
      }
      return Math.max(lf, gate(phi) * Math.max(hold * smooth(phiF, phiF - SOFT, phi), f));
    };
  };
  // How far (px, across the ring's ellipse) the lead has run from the palms at draw-time t.
  const LEAD_SOFT = H * 0.05;
  const lead = (t) => {
    const q = clamp01((t - LEAD[0]) / (LEAD[1] - LEAD[0]));
    return H * 0.06 + (RX * 1.15 - H * 0.06) * (0.5 * q + 0.5 * ease(q));
  };
  const ring = (ctx, alpha, t, hold) => {
    if (!lx || alpha <= 0.003 || bw <= 0 || bh <= 0) return;
    const prof = profile(t, hold);
    lx.setTransform(dpr, 0, 0, dpr, 0, 0);
    lx.globalCompositeOperation = 'source-over';
    lx.globalAlpha = 1;
    lx.clearRect(0, 0, bw, bh);
    const m = 1 - smooth(LEAD[1] - 0.06, LEAD[1], t);
    if (m > 0.003) {
      lx.globalCompositeOperation = 'lighter';
      lx.globalAlpha = m;
      lx.drawImage(raw, 0, 0, bw, bh);
      lx.globalAlpha = 1 - m;
    }
    if (m < 0.997) lx.drawImage(baked, 0, 0, bw, bh);
    lx.globalAlpha = 1;
    lx.globalCompositeOperation = 'destination-in';
    const g = lx.createConicGradient(Math.PI / 2, hub.x - bx, hub.y - by);
    for (let i = 0; i <= STOPS; i++) {
      const f = i / STOPS;
      g.addColorStop(f, `rgba(0,0,0,${clamp01(prof(Math.min(f, 1 - f) * 360)).toFixed(3)})`);
    }
    lx.fillStyle = g;
    lx.fillRect(0, 0, bw, bh);
    // The lead: at first the light runs out from the palms along the lowest forearms to their
    // hands, so the ring is reached from the chest, not lit from its rim.
    const r = lead(t);
    if (r < RY * 1.2) {
      lx.save();
      lx.translate(hub.x - bx, hub.y - by);
      lx.scale(1, RY / RX);
      const k = lx.createRadialGradient(0, 0, 0, 0, 0, r + LEAD_SOFT);
      k.addColorStop(0, 'rgba(0,0,0,1)');
      k.addColorStop(r / (r + LEAD_SOFT), 'rgba(0,0,0,1)');
      k.addColorStop(1, 'rgba(0,0,0,0)');
      lx.fillStyle = k;
      lx.fillRect(-bw * 2, -bh * 2, bw * 4, bh * 4);
      lx.restore();
    }
    ctx.globalAlpha = Math.min(1, alpha);
    ctx.drawImage(live, bx, by, bw, bh);
  };

  // A soft mote leaves each hand as its arm lights and rises out into the night; the same every time.
  let seed = 11;
  const rand = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let q = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q;
    return ((q ^ (q >>> 14)) >>> 0) / 4294967296;
  };
  const half = ARMS.length / 2;
  const motes = ARMS.map(([, u, v], i) => {
    const p = at([u, v]);
    const ux = Math.sign(p.x - hub.x) * (0.15 + rand() * 0.3);
    const uy = -(0.7 + rand() * 0.6);
    const n = Math.hypot(ux, uy);
    return {
      x: p.x, y: p.y, ux: ux / n, uy: uy / n,
      go: (55 + rand() * 40) * s,
      born: flares[i % half].t + rand() * 0.04,
      seed: i * 1.91,
    };
  });

  return (ctx, t, fade, now) => {
    const T = 0.1 + 0.9 * t;
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / SETTLE)) : 1;
    const on = smooth(LEAD[0] - 0.01, LEAD[0] + 0.01, t);
    // The breath, as seep's: the arms' lines and the palms rise with it.
    const swell = Math.sin(Math.PI * clamp01((t - (DELAY + SPREAD * 0.7)) / (SPREAD * 0.7)));
    // As the seep comes into the ring, most of the ring's own hold gives way to it (the arms never
    // light twice); what is left rises with the breath, as a glint in the arms' lines.
    const give = 1 - 0.7 * ease(clamp01((t - (DELAY + SPREAD * 0.45)) / 0.1));
    ring(ctx, RING_A * settle * on, t, HOLD * give);
    base(ctx, t, fade, now);
    const gl = GLINT_A * swell * settle;
    if (gl > 0.003 && bw > 0 && bh > 0) {
      ctx.globalAlpha = Math.min(1, gl);
      ctx.drawImage(glint, bx, by, bw, bh);
    }
    // The palms stay the brightest place: full while the arms light, a little less once they have,
    // and they swell with the breath.
    palmsAt(ctx, PALM_A * (1 - 0.2 * smooth(0.3, 0.45, t)) * settle * (1 + 0.3 * swell), t);
    // The motes: born at the hand, then rising out and up, each gone within about two seconds.
    for (const mo of motes) {
      const age = (t - mo.born) / 0.3;
      if (age <= 0 || age >= 1) continue;
      const out = settle * (1 - smooth(0.45, 1, age));
      if (out <= 0.003) continue;
      const lift = ease(clamp01(age));
      const x = mo.x + mo.ux * mo.go * lift;
      const y = mo.y + mo.uy * mo.go * lift;
      const flare = 1 - ease(clamp01(age / 0.2));
      const k = wobble(now + mo.seed * 700, mo.seed);
      // Over the pale pillars a mote would be lost: it fades before it reaches them.
      const u = (x - rect.left) / rect.width;
      const side = smooth(0.15, 0.2, u) * smooth(0.85, 0.8, u);
      const al = clamp01(age / 0.06) * out * side * (0.55 + 0.25 * k + 0.4 * flare);
      glow(ctx, x, y, (7 + 6 * flare) * s, GOLD, 0.5 * al);
      dot(ctx, x, y, 2 * s, `rgb(${CORE})`, 0.65 * al);
    }
  };
}
