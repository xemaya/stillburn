// Shared brushes for the appearing lights. Each guardian's light is its own module in this folder,
// so they can be tuned one at a time; web/lab/light.html renders any moment of one.

export const WARM = '255,244,222';
export const GOLD = '255,222,170';

export const lerp = (a, b, t) => a + (b - a) * t;
export const ease = (t) => 1 - Math.pow(1 - t, 3);
export const easeInOut = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);
export const clamp01 = (t) => Math.max(0, Math.min(1, t));

export function dot(ctx, x, y, r, color, a) {
  ctx.globalAlpha = Math.max(0, Math.min(1, a));
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();
}

/** A soft round glow; `color` is "r,g,b". */
export function glow(ctx, x, y, r, color, a) {
  if (!(a > 0.003) || !(r > 0.5) || !Number.isFinite(x + y + r)) return;
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, `rgba(${color},1)`);
  g.addColorStop(1, `rgba(${color},0)`);
  ctx.globalAlpha = Math.min(1, a);
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();
}

/** A tapering ray of light from (x, y) along angle a. */
export function ray(ctx, x, y, a, len, w, alpha, color = WARM) {
  if (alpha <= 0.003 || len <= 1) return;
  const ex = x + Math.cos(a) * len;
  const ey = y + Math.sin(a) * len;
  const g = ctx.createLinearGradient(x, y, ex, ey);
  g.addColorStop(0, `rgba(${color},${alpha})`);
  g.addColorStop(1, `rgba(${color},0)`);
  const nx = -Math.sin(a) * w;
  const ny = Math.cos(a) * w;
  ctx.globalAlpha = 1;
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.moveTo(x - nx * 0.15, y - ny * 0.15);
  ctx.lineTo(ex + nx, ey + ny);
  ctx.lineTo(ex - nx, ey - ny);
  ctx.lineTo(x + nx * 0.15, y + ny * 0.15);
  ctx.closePath();
  ctx.fill();
}

/** How long an appearing lasts, unless a light module exports its own `ms`. */
export const APPEAR_MS = 6200;

/**
 * One frame of an appearing at t (0..1) and `life` ms: the point between the brows opens, then the
 * guardian's own light is drawn, then it all settles. The canvas composite is 'lighter'.
 */
export function paintAppear(ctx, draw, origin, t, life, { point = true } = {}) {
  const open = ease(Math.min(1, t / 0.16));
  const fade = t > 0.62 ? 1 - easeInOut((t - 0.62) / 0.38) : 1;
  if (t > 0.1) draw(ctx, (t - 0.1) / 0.9, fade, life);
  if (!point) return;
  // The point itself: small and bright, so it never hides the face it opens on.
  glow(ctx, origin.x, origin.y, 10 + 22 * open, '246,231,200', 0.28 * fade);
  glow(ctx, origin.x, origin.y, 2 + 5 * open, '255,252,244', 0.95 * fade);
}

// ---------------------------------------------------------------- drawing helpers

/**
 * A screen-sized scratch canvas for masking light: draw the light into it, cut it with a mask
 * ('destination-in'), then add the result to the screen. One per light, made once.
 */
export function scratch(w, h, dpr) {
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(w * dpr));
  c.height = Math.max(1, Math.round(h * dpr));
  const b = c.getContext('2d');
  // Out of canvas memory (iOS can say no): no painted light, nothing broken.
  if (!b) return { add() {} };
  return {
    /** paint(b) draws the light into the buffer; mask(b) paints where it may show (alpha). */
    add(ctx, alpha, paint, mask) {
      if (alpha <= 0.003) return;
      b.setTransform(dpr, 0, 0, dpr, 0, 0);
      b.globalCompositeOperation = 'source-over';
      b.globalAlpha = 1;
      b.clearRect(0, 0, w, h);
      b.globalCompositeOperation = 'lighter';
      paint(b);
      if (mask) {
        b.globalCompositeOperation = 'destination-in';
        b.globalAlpha = 1;
        mask(b);
      }
      ctx.globalAlpha = Math.min(1, alpha);
      ctx.drawImage(c, 0, 0, w, h);
    },
  };
}

/** A radial mask from stops [[radius, alpha], ...] (radii ascending); beyond the last, its alpha. */
export function bandMask(b, c, stops, w, h) {
  if (!stops.every(([r, a]) => Number.isFinite(r) && Number.isFinite(a))) return;
  const r0 = Math.max(0, stops[0][0]);
  const r1 = Math.max(r0 + 1, stops[stops.length - 1][0]);
  const g = b.createRadialGradient(c.x, c.y, r0, c.x, c.y, r1);
  for (const [r, a] of stops) g.addColorStop(Math.max(0, Math.min(1, (r - r0) / (r1 - r0))), `rgba(0,0,0,${Math.max(0, Math.min(1, a))})`);
  b.fillStyle = g;
  b.fillRect(0, 0, w, h);
}

/** Fill the buffer with a radial mask: fully open inside r0, gone by r1. */
export function radialMask(b, c, r0, r1, w, h) {
  const g = b.createRadialGradient(c.x, c.y, Math.max(0, r0), c.x, c.y, Math.max(r0 + 1, r1));
  g.addColorStop(0, 'rgba(0,0,0,1)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  b.fillStyle = g;
  b.fillRect(0, 0, w, h);
}

/** A ring-shaped mask: open around radius r, `width` wide, soft both sides. */
export function ringMask(b, c, r, width, w, h) {
  const r0 = Math.max(0, r - width);
  const r1 = r + width;
  const g = b.createRadialGradient(c.x, c.y, r0, c.x, c.y, Math.max(r0 + 1, r1));
  g.addColorStop(0, 'rgba(0,0,0,0)');
  g.addColorStop(0.5, 'rgba(0,0,0,1)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  b.fillStyle = g;
  b.fillRect(0, 0, w, h);
}

/** A straight wipe: open behind the front (from `from` toward `to`), with a soft edge `soft` px. */
export function wipeMask(b, from, to, front, soft, w, h) {
  if (!Number.isFinite(front) || !Number.isFinite(soft)) return;
  const len = Math.hypot(to.x - from.x, to.y - from.y) || 1;
  if (front >= len) { b.fillStyle = '#000'; b.fillRect(0, 0, w, h); return; }
  const g = b.createLinearGradient(from.x, from.y, to.x, to.y);
  const a = Math.max(0, Math.min(0.9999, front / len));
  const z = Math.min(1, Math.max(a + 0.0001, (front + soft) / len));
  g.addColorStop(0, 'rgba(0,0,0,1)');
  if (a > 0) g.addColorStop(a, 'rgba(0,0,0,1)');
  g.addColorStop(z, 'rgba(0,0,0,0)');
  if (z < 1) g.addColorStop(1, 'rgba(0,0,0,0)');
  b.fillStyle = g;
  b.fillRect(0, 0, w, h);
}

/** Smooth, slow noise in 0..1 from a few incommensurate sines (for flicker and twinkle). */
export function wobble(ms, seed = 0) {
  const s = ms / 1000;
  return 0.5 + 0.22 * Math.sin(s * 2.3 + seed) + 0.17 * Math.sin(s * 3.7 + seed * 1.7) + 0.11 * Math.sin(s * 6.1 + seed * 2.9);
}
