// Light, flowers, embers, the knot, the ring of 27. Canvas and SVG only; no libraries.

import { MANSIONS } from './rules.js';
import { LIGHTS, META } from './lights/index.js';
import { loadPlateLight, placePlate } from './lights/seep.js';
import { APPEAR_MS, paintAppear } from './lights/paint.js';

/** Start reading a guardian's card for its light early, so it is there when the guardian appears. */
export const preloadLight = (guardian) => loadPlateLight(LIGHTS[guardian] ? guardian : 'vairocana');

const DPR = Math.min(2, window.devicePixelRatio || 1);
export const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;

function fit(canvas) {
  const w = canvas.clientWidth;
  const h = canvas.clientHeight;
  canvas.width = Math.round(w * DPR);
  canvas.height = Math.round(h * DPR);
  const ctx = canvas.getContext('2d');
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  return { ctx, w, h };
}

// ---------------------------------------------------------------- dust in the dark

export function startDust() {
  const canvas = document.getElementById('dust');
  let { ctx, w, h } = fit(canvas);
  const motes = Array.from({ length: 46 }, () => ({
    x: Math.random() * w, y: Math.random() * h, r: 0.4 + Math.random() * 1.2,
    vx: (Math.random() - 0.5) * 0.06, vy: -0.03 - Math.random() * 0.08,
    a: 0.05 + Math.random() * 0.22, p: Math.random() * Math.PI * 2,
  }));
  addEventListener('resize', () => ({ ctx, w, h } = fit(canvas)));
  let last = performance.now();
  const frame = (t) => {
    const dt = Math.min(50, t - last);
    last = t;
    if (!document.hidden) {
      ctx.clearRect(0, 0, w, h);
      for (const m of motes) {
        m.x += m.vx * dt * 0.06 * 16;
        m.y += m.vy * dt * 0.06 * 16;
        m.p += dt * 0.0012;
        if (m.y < -4) { m.y = h + 4; m.x = Math.random() * w; }
        if (m.x < -4) m.x = w + 4;
        if (m.x > w + 4) m.x = -4;
        ctx.globalAlpha = m.a * (0.6 + 0.4 * Math.sin(m.p));
        ctx.fillStyle = '#EAE6DD';
        ctx.beginPath();
        ctx.arc(m.x, m.y, m.r, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    requestAnimationFrame(frame);
  };
  if (!reduceMotion) requestAnimationFrame(frame);
}

// ---------------------------------------------------------------- particles over everything

const fx = { canvas: null, ctx: null, w: 0, h: 0, parts: [], running: false, last: 0 };

function ensureFx() {
  if (fx.canvas) return;
  fx.canvas = document.getElementById('fx');
  Object.assign(fx, fit(fx.canvas));
  addEventListener('resize', () => Object.assign(fx, fit(fx.canvas)));
}

function run() {
  if (fx.running) return;
  fx.running = true;
  fx.last = performance.now();
  const frame = (t) => {
    const dt = Math.min(48, t - fx.last);
    fx.last = t;
    const { ctx } = fx;
    ctx.clearRect(0, 0, fx.w, fx.h);
    ctx.globalCompositeOperation = 'lighter';
    // One broken effect must not stop the others, or the screen waiting on it.
    fx.parts = fx.parts.filter((p) => {
      try { return p.step(dt, ctx); } catch (e) { console.error(e); p.fail?.(); return false; }
    });
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
    if (fx.parts.length) requestAnimationFrame(frame);
    else { fx.running = false; ctx.clearRect(0, 0, fx.w, fx.h); }
  };
  requestAnimationFrame(frame);
}

function dot(ctx, x, y, r, color, a) {
  ctx.globalAlpha = Math.max(0, Math.min(1, a));
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();
}

const lerp = (a, b, t) => a + (b - a) * t;
const ease = (t) => 1 - Math.pow(1 - t, 3);
const easeInOut = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

/** Embers rising from a burning edge. Ember colour fading to ash: the only place ember is used. */
export function embers(x0, x1, y, n = 6) {
  ensureFx();
  for (let i = 0; i < n; i++) {
    const p = {
      x: lerp(x0, x1, Math.random()), y: y + (Math.random() - 0.5) * 4,
      vx: (Math.random() - 0.5) * 0.03, vy: -0.03 - Math.random() * 0.07,
      r: 0.8 + Math.random() * 1.8, life: 0, max: 900 + Math.random() * 1300, sway: Math.random() * 6,
      step(dt, ctx) {
        this.life += dt;
        const t = this.life / this.max;
        if (t >= 1) return false;
        this.x += (this.vx + Math.sin(this.life * 0.004 + this.sway) * 0.012) * dt;
        this.y += this.vy * dt;
        const color = t < 0.55 ? '#D96B27' : '#6E5A4E';
        dot(ctx, this.x, this.y, this.r * (1 - t * 0.6), color, (1 - t) * 0.9);
        if (t < 0.35) dot(ctx, this.x, this.y, this.r * 3, '#D96B27', (0.35 - t) * 0.35);
        return true;
      },
    };
    fx.parts.push(p);
  }
  run();
}

/**
 * Turn an element's text into light that rises and gathers at a point.
 * Resolves when the light has arrived.
 */
export function dissolveToPoint(el, target, { color = '#F6ECD8', ms = 2200 } = {}) {
  ensureFx();
  const rect = el.getBoundingClientRect();
  const off = document.createElement('canvas');
  off.width = Math.ceil(rect.width);
  off.height = Math.ceil(rect.height);
  const octx = off.getContext('2d');
  const cs = getComputedStyle(el);
  octx.font = `${cs.fontWeight} ${cs.fontSize} ${cs.fontFamily}`;
  octx.fillStyle = '#fff';
  octx.textBaseline = 'middle';
  octx.textAlign = 'center';
  if ('letterSpacing' in octx) octx.letterSpacing = cs.letterSpacing;
  octx.fillText(el.textContent, off.width / 2, off.height / 2);
  const data = octx.getImageData(0, 0, off.width, off.height).data;
  const pts = [];
  const stride = 3;
  for (let y = 0; y < off.height; y += stride) {
    for (let x = 0; x < off.width; x += stride) {
      if (data[(y * off.width + x) * 4 + 3] > 120) pts.push([rect.left + x, rect.top + y]);
    }
  }
  el.style.opacity = '0';
  return new Promise((resolve) => {
    let arrived = 0;
    const total = pts.length || 1;
    if (!pts.length) resolve();
    for (const [x, y] of pts) {
      const delay = Math.random() * ms * 0.35;
      const p = {
        x, y, sx: x, sy: y, life: -delay, max: ms * (0.55 + Math.random() * 0.25),
        cx: lerp(x, target.x, 0.5) + (Math.random() - 0.5) * 120, cy: Math.min(y, target.y) - 40 - Math.random() * 120,
        step(dt, ctx) {
          this.life += dt;
          if (this.life < 0) { dot(ctx, this.sx, this.sy, 0.9, color, 0.8); return true; }
          const t = Math.min(1, this.life / this.max);
          const e = easeInOut(t);
          // a quadratic curve from the letter, up and around, into the point
          this.x = (1 - e) * (1 - e) * this.sx + 2 * (1 - e) * e * this.cx + e * e * target.x;
          this.y = (1 - e) * (1 - e) * this.sy + 2 * (1 - e) * e * this.cy + e * e * target.y;
          dot(ctx, this.x, this.y, lerp(1.1, 0.6, t), color, lerp(0.9, 0.5, t));
          if (t >= 1) {
            arrived++;
            if (arrived === total) resolve();
            return false;
          }
          return true;
        },
      };
      fx.parts.push(p);
    }
    run();
  });
}

/** A flare at a point, for when light arrives. */
export function flare(x, y, { color = '#FFF4DE', r = 30, ms = 1100 } = {}) {
  ensureFx();
  fx.parts.push({
    life: 0,
    step(dt, ctx) {
      this.life += dt;
      const t = this.life / ms;
      if (t >= 1) return false;
      const g = ctx.createRadialGradient(x, y, 0, x, y, r * (0.6 + t));
      g.addColorStop(0, color);
      g.addColorStop(1, 'rgba(255,244,222,0)');
      ctx.globalAlpha = (1 - t) * 0.9;
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(x, y, r * (0.6 + t), 0, Math.PI * 2);
      ctx.fill();
      return true;
    },
  });
  run();
}

/** Scattered lights that come home while held. Returns { pull(on), done } */
export function scattered(center, n = 70) {
  ensureFx();
  let pulling = false;
  let home = 0;
  let resolveDone;
  const done = new Promise((r) => (resolveDone = r));
  const parts = Array.from({ length: n }, () => {
    const a = Math.random() * Math.PI * 2;
    const d = 90 + Math.random() * Math.max(fx.w, fx.h) * 0.45;
    return {
      x: center.x + Math.cos(a) * d, y: center.y + Math.sin(a) * d,
      vx: (Math.random() - 0.5) * 0.03, vy: (Math.random() - 0.5) * 0.03, r: 0.7 + Math.random() * 1.3,
      a: 0.25 + Math.random() * 0.5, home: false, ph: Math.random() * 6,
      step(dt, ctx) {
        if (this.home) return false;
        this.ph += dt * 0.003;
        if (pulling) {
          const dx = center.x - this.x;
          const dy = center.y - this.y;
          const dist = Math.hypot(dx, dy);
          if (dist < 6) {
            this.home = true;
            home++;
            if (home >= n) resolveDone();
            return false;
          }
          const sp = Math.min(dist, 0.05 * dt + dist * 0.0028 * dt);
          this.x += (dx / dist) * sp;
          this.y += (dy / dist) * sp;
        } else {
          this.x += this.vx * dt;
          this.y += this.vy * dt;
        }
        dot(ctx, this.x, this.y, this.r, '#F6ECD8', this.a * (0.7 + 0.3 * Math.sin(this.ph)));
        return true;
      },
    };
  });
  fx.parts.push(...parts);
  run();
  return { pull: (on) => { pulling = on; if (on) run(); }, done, homeCount: () => home, total: n };
}

// ---------------------------------------------------------------- light from between the brows

/**
 * A guardian appearing: a point of light opens between the brows (the sutras' white hair, whose
 * light reaches every world), then the light goes out in that guardian's own way (js/lights/).
 * `origin` is the brow on screen, `rect` the card. Resolves when the light has settled.
 */
export function appearLight(guardian, origin, rect) {
  ensureFx();
  const key = LIGHTS[guardian] ? guardian : 'vairocana';
  const reach = Math.hypot(fx.w, fx.h);
  const meta = META[key];
  const ms = meta.ms || APPEAR_MS;
  // The clock starts at once; the light joins when the card's engraving has been read (it was
  // preloaded at the birth night, so normally at once too).
  let draw = () => {};
  loadPlateLight(key).then((plate) => {
    if (!plate) return;
    draw = reduceMotion ? stillLight(plate, rect)
      : LIGHTS[key]({ o: origin, rect, reach, w: fx.w, h: fx.h, dpr: DPR, plate });
  }).catch(() => {});
  return new Promise((resolve) => {
    const t0 = performance.now();
    fx.parts.push({
      life: 0,
      fail: resolve,
      step(dt, ctx) {
        // By the clock, not by frames: a slow phone drops frames, not seconds.
        this.life = performance.now() - t0;
        const t = Math.min(1, this.life / ms);
        try {
          paintAppear(ctx, draw, origin, t, this.life, { point: meta.point });
        } catch (e) {
          // A broken light leaves the point of light and the clock: the guardian still appears.
          console.error(e);
          draw = () => {};
        }
        if (t >= 1) { resolve(); return false; }
        return true;
      },
    });
    run();
  });
}

/** With reduced motion the engraving's light is simply there, and fades: no reveal, no movement. */
function stillLight(plate, rect) {
  const p = placePlate(plate, rect);
  return (ctx, t, fade) => {
    ctx.globalAlpha = 0.3 * fade * Math.min(1, t / 0.25);
    ctx.drawImage(plate.lines, p.x, p.y, p.w, p.h);
    ctx.drawImage(plate.far, p.x, p.y, p.w, p.h);
  };
}

const WARM = '255,244,222';

/** A short sheen of light across the card, for when the dust is gone. */
export function sheen(rect, { ms = 1500, art = null } = {}) {
  ensureFx();
  // With the card's art, the sheen runs along its engraving only (the card has no ground to light).
  let lines = null;
  if (art?.complete && art.naturalWidth) {
    lines = document.createElement('canvas');
    lines.width = Math.max(1, Math.round(rect.width * DPR));
    lines.height = Math.max(1, Math.round(rect.height * DPR));
  }
  fx.parts.push({
    life: 0,
    step(dt, ctx) {
      this.life += dt;
      const t = this.life / ms;
      if (t >= 1) return false;
      const x = rect.left - rect.width * 0.4 + rect.width * 1.8 * easeInOut(t);
      const g = ctx.createLinearGradient(x - 60, 0, x + 60, 0);
      g.addColorStop(0, `rgba(${WARM},0)`);
      g.addColorStop(0.5, `rgba(${WARM},${0.22 * Math.sin(Math.PI * t)})`);
      g.addColorStop(1, `rgba(${WARM},0)`);
      const l = lines?.getContext('2d');
      if (l) {
        const s = lines.width / rect.width;
        l.setTransform(1, 0, 0, 1, 0, 0);
        l.globalCompositeOperation = 'source-over';
        l.clearRect(0, 0, lines.width, lines.height);
        l.drawImage(art, 0, 0, lines.width, lines.height);
        l.globalCompositeOperation = 'source-in';
        l.setTransform(s, 0, 0, s, -rect.left * s, -rect.top * s);
        l.fillStyle = g;
        l.fillRect(x - 60, rect.top, 120, rect.height);
        ctx.globalAlpha = 1;
        ctx.drawImage(lines, rect.left, rect.top, rect.width, rect.height);
        ctx.drawImage(lines, rect.left, rect.top, rect.width, rect.height);
        return true;
      }
      ctx.save();
      ctx.beginPath();
      ctx.rect(rect.left, rect.top, rect.width, rect.height);
      ctx.clip();
      ctx.globalAlpha = 1;
      ctx.fillStyle = g;
      ctx.fillRect(x - 60, rect.top, 120, rect.height);
      ctx.restore();
      return true;
    },
  });
  run();
}

// ---------------------------------------------------------------- flowers from the sky

const PETAL = ['255,246,236', '252,228,226', '246,233,200', '255,250,244'];

/**
 * Flowers falling from the sky, as in the sutras when a teaching is given. They do not stay on the
 * guardian: those that drift over the card are turned aside and slide off (the Vimalakirti sutra:
 * the flowers do not cling to one who is free of clinging). `avoid` is the card element, or a list
 * of elements; its words can be added once they are on screen with the returned `avoid(el)`.
 */
export function flowers({ n = 54, avoid = null, ms = 9000 } = {}) {
  ensureFx();
  if (reduceMotion) n = Math.round(n / 3);
  const avoiding = [].concat(avoid || []);
  let boxes = [];
  let boxAt = -1;
  // A card is its box; words are only as wide as their text, so the flowers part around the lines, not the screen.
  // A line is short and wide, too thin to slide off while crossing it, so the flowers start turning aside above it.
  const extent = (el) => {
    if (el.querySelector('img')) return { r: el.getBoundingClientRect(), lead: 0 };
    const range = document.createRange();
    range.selectNodeContents(el);
    const r = range.getBoundingClientRect();
    return { r, lead: Math.min(140, r.width * 0.5) };
  };
  // What to turn aside from: what was given, or whichever card is on screen now.
  const near = (now) => {
    if (now - boxAt > 200) {
      let els = avoiding.filter((el) => el.isConnected);
      if (!els.length) els = [document.querySelector('.home-card, .plate')].filter(Boolean);
      boxes = els.map(extent).filter((b) => b.r.width && b.r.height);
      boxAt = now;
    }
    return boxes;
  };
  const mine = [];
  for (let i = 0; i < n; i++) {
    const p = {
      petal: true, dying: 0,
      x: Math.random() * fx.w, y: -12 - Math.random() * 60, delay: Math.random() * ms * 0.3,
      vy: 0.045 + Math.random() * 0.035, sway: Math.random() * 6.28, sw: 0.6 + Math.random() * 0.9,
      rot: Math.random() * 6.28, vr: (Math.random() - 0.5) * 0.004, size: 2.6 + Math.random() * 3,
      c: PETAL[i % PETAL.length], a: 0.5 + Math.random() * 0.4, push: 0, off: 0, words: false, below: 0, life: 0,
      step(dt, ctx) {
        this.life += dt;
        if (this.dying) {
          this.dying -= dt;
          if (this.dying <= 0 || this.life < this.delay) return false;
        }
        if (this.life < this.delay) return true;
        this.sway += dt * 0.0015 * this.sw;
        let over = false;
        let turning = false;
        for (const { r, lead } of near(performance.now())) {
          if (this.x > r.left - 6 && this.x < r.right + 6 && this.y > r.top - 10 - lead && this.y < r.bottom) {
            turning = true;
            over = this.y > r.top - 10;
            if (lead > 0) { this.words = true; this.below = r.bottom; }
            const side = this.x < r.left + r.width / 2 ? -1 : 1;
            this.push += side * dt * 0.00012;
            break;
          }
        }
        if (!turning && this.words && this.y > this.below) {
          // Past the words they drift back to where they were falling, like water closing behind a stone: no wake.
          this.push = 0;
          const back = this.off * Math.min(1, dt * 0.0016);
          this.x -= back;
          this.off -= back;
          if (Math.abs(this.off) < 1) { this.words = false; this.off = 0; }
        } else this.push *= turning ? 1 : 0.992;
        this.off += this.push * dt;
        this.x += (Math.sin(this.sway) * 0.028 + this.push) * dt;
        this.y += this.vy * dt;
        this.rot += this.vr * dt;
        if (this.y > fx.h + 16 || this.x < -30 || this.x > fx.w + 30) return false;
        const s = this.size;
        const fade = this.dying ? Math.max(0, this.dying / 700) : 1;
        ctx.save();
        ctx.translate(this.x, this.y);
        ctx.rotate(this.rot);
        ctx.scale(1, 0.45 + 0.55 * Math.abs(Math.sin(this.rot * 1.7)));
        ctx.globalAlpha = this.a * (over ? 0.5 : 1) * fade;
        ctx.fillStyle = `rgb(${this.c})`;
        ctx.beginPath();
        ctx.moveTo(0, -s);
        ctx.quadraticCurveTo(s * 0.95, 0, 0, s);
        ctx.quadraticCurveTo(-s * 0.95, 0, 0, -s);
        ctx.fill();
        ctx.restore();
        return true;
      },
    };
    mine.push(p);
    fx.parts.push(p);
  }
  run();
  return {
    stop: () => mine.forEach((p) => { if (!p.dying) p.dying = 700; }),
    avoid: (el) => { avoiding.push(el); boxAt = -1; },
  };
}

/** Flowers belong to the screen they fell on: when the screen changes, the rest fade. */
export function settleFlowers() {
  for (const p of fx.parts) if (p.petal && !p.dying) p.dying = 700;
}

// ---------------------------------------------------------------- the knot

/** A knot of light that comes loose as it is held at its heart. Returns { set(t) } with t 0..1. */
export function knot(canvas) {
  const { ctx, w, h } = fit(canvas);
  const N = 260;
  const R = Math.min(w, h) * 0.13;
  const cx = w / 2;
  const cy = h / 2;
  const knotPts = [];
  const linePts = [];
  for (let i = 0; i <= N; i++) {
    const t = (i / N) * Math.PI * 2;
    // a trefoil, seen from above
    knotPts.push([cx + R * (Math.sin(t) + 2 * Math.sin(2 * t)), cy + R * (Math.cos(t) - 2 * Math.cos(2 * t)) + R * 0.3]);
    linePts.push([lerp(w * 0.04, w * 0.96, i / N), cy + Math.sin((i / N) * Math.PI * 3) * 3]);
  }
  const draw = (t) => {
    ctx.clearRect(0, 0, w, h);
    const e = easeInOut(t);
    ctx.lineWidth = 1.6;
    ctx.strokeStyle = '#EDE3CF';
    ctx.shadowColor = 'rgba(242,226,196,0.7)';
    ctx.shadowBlur = 8;
    ctx.globalAlpha = 1 - Math.max(0, t - 0.85) / 0.15 * 0.6;
    ctx.beginPath();
    for (let i = 0; i <= N; i++) {
      const x = lerp(knotPts[i][0], linePts[i][0], e);
      const y = lerp(knotPts[i][1], linePts[i][1], e);
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.stroke();
    // the heart of the knot
    ctx.shadowBlur = 0;
    ctx.globalAlpha = 1 - e;
    const g = ctx.createRadialGradient(cx, cy + R * 0.3, 0, cx, cy + R * 0.3, 18);
    g.addColorStop(0, 'rgba(255,246,228,0.95)');
    g.addColorStop(1, 'rgba(255,246,228,0)');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(cx, cy + R * 0.3, 18, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 1;
  };
  draw(0);
  return { set: draw };
}

// ---------------------------------------------------------------- the ring of 27

const NS = 'http://www.w3.org/2000/svg';
const svg = (tag, attrs = {}) => {
  const el = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v);
  return el;
};

/**
 * The 27 mansions on a ring. Returns { el, rotateTo(index), spin(index, velocity), drag(), light(index) }.
 * Index i sits at the top when the ring is turned to i.
 */
export function ring({ natal, small = false, labels = true }) {
  const wrap = document.createElement('div');
  wrap.className = `ring-wrap${small ? ' small' : ''}`;
  const root = svg('svg', { viewBox: '0 0 400 400', 'aria-hidden': 'true' });
  const C = 200;
  const R = 148;
  const step = 360 / 27;
  root.append(svg('circle', { cx: C, cy: C, r: 186, class: 'rim' }));
  root.append(svg('circle', { cx: C, cy: C, r: 128, class: 'rim' }));
  const turn = svg('g');
  root.append(turn);
  turn.append(svg('circle', { cx: C, cy: C, r: R, class: 'rim' }));
  const stars = [];
  const names = [];
  for (let i = 0; i < 27; i++) {
    const a = i * step;
    const g = svg('g', { transform: `rotate(${a} ${C} ${C})` });
    g.append(svg('line', { x1: C, y1: C - 128, x2: C, y2: C - 136, class: 'tick' }));
    const star = svg('circle', { cx: C, cy: C - R, r: i === natal ? 3.6 : 2.1, class: `star${i === natal ? ' natal' : ''}` });
    g.append(star);
    stars.push(star);
    if (labels) {
      const text = svg('text', { x: C, y: C - R - 14, 'text-anchor': 'middle', class: i === natal ? 'natal' : '' });
      text.textContent = MANSIONS[i];
      g.append(text);
      names[i] = text;
    }
    turn.append(g);
  }
  // the fixed marker at the top
  root.append(svg('path', { d: `M ${C} ${C - 196} l -4.5 -8 h 9 z`, class: 'marker' }));
  wrap.append(root);
  const center = document.createElement('div');
  center.className = 'ring-center';
  wrap.append(center);

  let rot = 0;
  const set = (r) => {
    rot = r;
    turn.setAttribute('transform', `rotate(${r} ${C} ${C})`);
  };
  const angleFor = (i) => -i * step;
  const mod = (x) => ((x % 360) + 360) % 360;

  function rotateTo(i) { set(angleFor(i)); }

  /** Let her turn it with a finger. Resolves with the angular velocity (deg/ms) on release. */
  function drag() {
    return new Promise((resolve) => {
      let last = null;
      let samples = [];
      const angle = (e) => {
        const r = wrap.getBoundingClientRect();
        return (Math.atan2(e.clientY - (r.top + r.height / 2), e.clientX - (r.left + r.width / 2)) * 180) / Math.PI;
      };
      const down = (e) => {
        e.preventDefault();
        wrap.setPointerCapture?.(e.pointerId);
        last = angle(e);
        samples = [{ t: performance.now(), r: rot }];
      };
      const move = (e) => {
        if (last === null) return;
        const a = angle(e);
        let d = a - last;
        if (d > 180) d -= 360;
        if (d < -180) d += 360;
        last = a;
        set(rot + d);
        samples.push({ t: performance.now(), r: rot });
        if (samples.length > 8) samples.shift();
      };
      const up = () => {
        if (last === null) return;
        last = null;
        const now = performance.now();
        const recent = samples.filter((s) => now - s.t < 120);
        let v = 0;
        if (recent.length >= 2) {
          const a = recent[0];
          const b = recent[recent.length - 1];
          v = (b.r - a.r) / Math.max(16, b.t - a.t);
        }
        wrap.removeEventListener('pointerdown', down);
        wrap.removeEventListener('pointermove', move);
        wrap.removeEventListener('pointerup', up);
        wrap.removeEventListener('pointercancel', up);
        resolve(Math.abs(v) < 0.05 ? 0.6 : v);
      };
      wrap.addEventListener('pointerdown', down);
      wrap.addEventListener('pointermove', move);
      wrap.addEventListener('pointerup', up);
      wrap.addEventListener('pointercancel', up);
    });
  }

  /** Spin on, slowing, and come to rest with mansion i at the top. */
  function spin(i, velocity) {
    const dir = velocity >= 0 ? 1 : -1;
    const turns = 1 + Math.min(3, Math.abs(velocity) * 1.2);
    let end = rot + dir * turns * 360;
    const target = angleFor(i);
    end = dir > 0 ? end + mod(target - end) : end - mod(end - target);
    const from = rot;
    const ms = reduceMotion ? 600 : Math.min(5600, 2600 + Math.abs(end - from) * 1.6);
    return new Promise((resolve) => {
      const t0 = performance.now();
      const frame = (t) => {
        const k = Math.min(1, (t - t0) / ms);
        set(from + (end - from) * (1 - Math.pow(1 - k, 4)));
        if (k < 1) requestAnimationFrame(frame);
        else resolve();
      };
      requestAnimationFrame(frame);
    });
  }

  function light(i) {
    stars[i].classList.add('tonight');
    stars[i].setAttribute('r', 4.2);
    names[i]?.classList.add('tonight');
  }

  /** Where mansion i is on screen right now. */
  function pointOf(i) {
    const r = wrap.getBoundingClientRect();
    const a = ((i * step + rot - 90) * Math.PI) / 180;
    const s = r.width / 400;
    return { x: r.left + r.width / 2 + Math.cos(a) * R * s, y: r.top + r.height / 2 + Math.sin(a) * R * s };
  }

  return { el: wrap, center, rotateTo, drag, spin, light, pointOf };
}
