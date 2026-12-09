// Infinite Light: the light wakes in the small lotus he holds in his joined hands, opening from its
// base to its tip; from there it goes out slowly and evenly through the engraving. The round halo
// behind his head wakes while the front is still on his breast, then the arch and the roof take it;
// it breathes once a little farther into the dark than the others and a little longer, and settles
// back to silver. Nothing is sent out: the quality is the calm, even reach of the light, and the
// lotus stays its brightest place throughout. His face, carved pale, is left alone, and the pale
// stripes of his robe keep only part of the light. No point at the brow.

import { clamp01, easeInOut } from './paint.js';
import { placePlate, plateOptions, seep } from './seep.js';

export const ms = 7400;
export const point = false;
export const plate = true;

// The lotus on the card (fractions of the card): its base in his hands, and the tip of its petals.
const BASE = [0.498, 0.632];
const TIP = [0.498, 0.588];
// The front sets out from the heart of the lotus.
const HEART = [0.498, 0.61];
// His face (centre, then radii as fractions of the card's width and height): no gold lands on it.
// Nor on the pale jewel on his crown, which would light as a spot of its own above the face.
const FACE = [0.5, 0.355, 0.055, 0.048];
const JEWEL = [0.5, 0.26, 0.022, 0.014];
const EAR_L = [0.428, 0.395, 0.016, 0.028];
const EAR_R = [0.572, 0.395, 0.016, 0.028];
// The pale sleeves and breast of his robe, striped with folds: as the light passes, the pale stripes
// between the folds would turn it into one warm mass as the front passes, so there the passing
// front and the bloom keep little of it, and the light left behind a little more (centre and radii;
// then the share each layer loses). The lotus itself is spared.
const ROBE = [0.5, 0.57, 0.34, 0.2];
const THIN = { lines: 0.45, edge: 0.8, near: 0.8 };
const LOTUS = [0.498, 0.61, 0.06, 0.035];
// The round halo behind his head (centre; its ring's radii in card heights). The light that escapes
// into the dark gathers about it, and its ring wakes as the front comes up the body, before the
// front itself has reached the pillars.
const CROWN = [0.5, 0.33];
const HALO = [0.5, 0.325];
const RING = [0.085, 0.13];
// The dome the far bloom keeps (centre; then where it starts to thin and where it is gone, in card
// heights): all of it over the roof and the upper arch, none at the foot of the pillars.
const DOME = [0.5, 0.42, 0.26, 0.72];

// The engraving's light: only the carved ridges carry gold, so his pale robes stay silver; the long
// drape of the robe and the lotus seat low on the card are held back a little. The halo is wide and
// even on both sides, leaning toward the head, and never fills the arch or the top of its opening.
plateOptions('amitabha', {
  cut: [0.45, 0.9],
  curve: 1.8,
  ridge: [0.07, 0.24],
  detail: 2,
  figure: [0.5, 0.55, 0.38, 0.46],
  below: [0.64, 0.88, 0.3],
  halo: { near: 0.45, wide: 0.55, wideR: 14, from: CROWN, lean: 0.6, hollow: [0.15, 0.17, 0.85, 0.97], floor: 0.74, roofCap: 0.3, crown: 0.3, over: 0.15, rays: 0 },
});

// The plate as this light uses it, made once per plate: the face (and the crown jewel and the
// earlobes) taken out of every layer, the robe's lines thinned, and the far bloom evened out and
// gathered into a dome about the head, so it rises over the roof and the shoulders of the arch and
// dies down the pillars instead of tracing them as a frame.
const shaped = new WeakMap();
function prepare(p) {
  if (shaped.has(p)) return shaped.get(p);
  const copy = (img) => {
    const c = document.createElement('canvas');
    c.width = img.width;
    c.height = img.height;
    const x = c.getContext('2d');
    if (!x) return null;
    x.drawImage(img, 0, 0);
    x.globalCompositeOperation = 'destination-out';
    return x;
  };
  // A soft oval taken out of a layer: `a` of it inside `inner` of its radius, nothing past `outer`.
  const oval = (x, [u, v, ru, rv], a, inner, outer) => {
    const rx = p.W * ru;
    x.save();
    x.translate(p.ox + p.W * u, p.oy + p.H * v);
    x.scale(1, (p.H * rv) / rx);
    const g = x.createRadialGradient(0, 0, 0, 0, 0, rx * outer);
    g.addColorStop(0, `rgba(0,0,0,${a})`);
    g.addColorStop(inner / outer, `rgba(0,0,0,${a})`);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(-rx * outer, -rx * outer, rx * outer * 2, rx * outer * 2);
    x.restore();
  };
  const unface = (x) => {
    oval(x, FACE, 1, 0.8, 1.35);
    oval(x, JEWEL, 1, 0.8, 1.35);
    // His long pale earlobes, beside the eyes, would turn into two gold earrings.
    oval(x, EAR_L, 0.75, 0.8, 1.35);
    oval(x, EAR_R, 0.75, 0.8, 1.35);
  };
  // What the robe loses: a soft oval, less the lotus.
  let thin = document.createElement('canvas');
  thin.width = p.pw;
  thin.height = p.ph;
  const tx = thin.getContext('2d');
  if (tx) {
    oval(tx, ROBE, 1, 0.6, 1);
    tx.globalCompositeOperation = 'destination-out';
    oval(tx, LOTUS, 1, 1, 1.6);
  } else thin = null;
  const cut = (img, share = 0) => {
    const x = copy(img);
    if (!x) return img;
    unface(x);
    if (share && thin) {
      x.globalAlpha = share;
      x.drawImage(thin, 0, 0, img.width, img.height);
    }
    return x.canvas;
  };
  // The far bloom is made from the card's own brightness, and one pillar is paler and cleaner than
  // the other: left as it is, the breath would lean to that side, as if lit from there. It is evened
  // out with its mirror image (the padded plate is symmetric about the card's centre).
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
    return c;
  };
  const dome = (img) => {
    const x = copy(even(img));
    if (!x) return img;
    unface(x);
    const c = { x: p.ox + p.W * DOME[0], y: p.oy + p.H * DOME[1] };
    const g = x.createRadialGradient(c.x, c.y, p.H * DOME[2], c.x, c.y, p.H * DOME[3]);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(0.5, 'rgba(0,0,0,0.55)');
    g.addColorStop(1, 'rgba(0,0,0,1)');
    x.fillStyle = g;
    x.fillRect(0, 0, p.pw, p.ph);
    return x.canvas;
  };
  const q = { ...p, lines: cut(p.lines, THIN.lines), edge: cut(p.edge, THIN.edge), near: cut(p.near, THIN.near), far: dome(p.far) };
  // The ring of the round halo, its own lines cut out once: a small square about it.
  const cx = p.ox + p.W * HALO[0];
  const cy = p.oy + p.H * HALO[1];
  const R = Math.ceil(p.H * (RING[1] + 0.025));
  const ring = document.createElement('canvas');
  ring.width = 2 * R;
  ring.height = 2 * R;
  const rx = ring.getContext('2d');
  if (rx) {
    rx.translate(R - cx, R - cy);
    rx.drawImage(q.lines, 0, 0);
    rx.globalAlpha = 0.2;
    rx.drawImage(q.near, 0, 0);
    rx.globalAlpha = 1;
    rx.globalCompositeOperation = 'destination-in';
    rx.setTransform(1, 0, 0, 1, 0, 0);
    const ri = p.H * RING[0];
    const ro = p.H * RING[1];
    const rs = p.H * 0.02;
    const g = rx.createRadialGradient(R, R, ri - rs, R, R, ro + rs);
    const span = ro - ri + 2 * rs;
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(rs / span, 'rgba(0,0,0,1)');
    g.addColorStop((span - rs) / span, 'rgba(0,0,0,1)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    rx.fillStyle = g;
    rx.fillRect(0, 0, 2 * R, 2 * R);
    q.ring = { img: ring, x: cx - R, y: cy - R, size: 2 * R };
  }
  shaped.set(p, q);
  return q;
}

const DELAY = 0.14;
const SPREAD = 0.5;
const FADE_AT = 0.66;
const SETTLE = 0.32;

export default function light({ rect, w, h, dpr, plate: engraving }) {
  if (!engraving) return () => {};
  const at = ([u, v]) => ({ x: rect.left + rect.width * u, y: rect.top + rect.height * v });
  const lit = prepare(engraving);
  const base = seep({
    rect, w, h, dpr, plate: lit,
    origin: at(HEART),
    reach: rect.height * 0.82,
    delay: DELAY,
    spread: SPREAD,
    stretch: 1.25,
    leak: 1.5,
    breath: 0.3,
    fadeAt: FADE_AT,
    settle: SETTLE,
    hold: { lines: 0.36, near: 0.06, falloff: 0.6 },
    crest: { near: 0.05, soft: 0.16 },
    swell: [0.55, 0.85],
    source: { from: BASE, to: TIP, width: 0.11, run: 0.1, alpha: 1.4, near: 0.3, color: '255,190,112', keep: 1, yield: 0.9 },
  });

  // The ring of the round halo: it wakes softly while the front is still on his breast, holds, and
  // settles with the rest.
  const P = placePlate(lit, rect);
  const ring = lit.ring;
  return (ctx, t, fade, now) => {
    const T = 0.1 + 0.9 * t;
    const wake = easeInOut(clamp01((t - (DELAY + SPREAD * 0.24)) / (SPREAD * 0.3)));
    const settle = T > FADE_AT ? 1 - easeInOut(clamp01((T - FADE_AT) / SETTLE)) : 1;
    const a = 0.5 * wake * settle;
    if (ring && a > 0.003) {
      ctx.globalAlpha = a;
      ctx.drawImage(ring.img, P.x + ring.x * P.s, P.y + ring.y * P.s, ring.size * P.s, ring.size * P.s);
    }
    base(ctx, t, fade, now);
  };
}
