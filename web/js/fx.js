// Light, haze, embers, the knot, the ring of 27. Canvas and SVG only; no libraries.

import { MANSIONS } from './rules.js';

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
    fx.parts = fx.parts.filter((p) => p.step(dt, ctx));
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

// ---------------------------------------------------------------- haze over the plate

/** Haze to wipe away. Resolves when about `need` of it is gone. */
export function haze(canvas, need = 0.55) {
  const { ctx, w, h } = fit(canvas);
  ctx.fillStyle = 'rgba(205, 207, 205, 0.93)';
  ctx.fillRect(0, 0, w, h);
  for (let i = 0; i < 140; i++) {
    const x = Math.random() * w;
    const y = Math.random() * h;
    const r = 10 + Math.random() * 60;
    const g = ctx.createRadialGradient(x, y, 0, x, y, r);
    const light = Math.random() < 0.5;
    g.addColorStop(0, light ? 'rgba(240,240,236,0.35)' : 'rgba(150,154,156,0.28)');
    g.addColorStop(1, 'rgba(200,200,200,0)');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }
  const probe = document.createElement('canvas');
  probe.width = 24;
  probe.height = 32;
  const pctx = probe.getContext('2d', { willReadFrequently: true });
  const cleared = () => {
    pctx.clearRect(0, 0, 24, 32);
    pctx.drawImage(canvas, 0, 0, 24, 32);
    const d = pctx.getImageData(0, 0, 24, 32).data;
    let clear = 0;
    for (let i = 3; i < d.length; i += 4) if (d[i] < 90) clear++;
    return clear / (24 * 32);
  };

  return new Promise((resolve) => {
    let last = null;
    let moves = 0;
    const brush = Math.max(26, w * 0.1);
    const erase = (x, y) => {
      ctx.globalCompositeOperation = 'destination-out';
      const g = ctx.createRadialGradient(x, y, 0, x, y, brush);
      g.addColorStop(0, 'rgba(0,0,0,0.95)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(x, y, brush, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
    };
    const pos = (e) => {
      const r = canvas.getBoundingClientRect();
      return { x: e.clientX - r.left, y: e.clientY - r.top };
    };
    const move = (e) => {
      if (!last) return;
      const p = pos(e);
      const dist = Math.hypot(p.x - last.x, p.y - last.y);
      const n = Math.max(1, Math.ceil(dist / (brush * 0.35)));
      for (let i = 1; i <= n; i++) erase(lerp(last.x, p.x, i / n), lerp(last.y, p.y, i / n));
      last = p;
      if (++moves % 6 === 0 && cleared() >= need) finish();
    };
    const down = (e) => {
      e.preventDefault();
      canvas.setPointerCapture?.(e.pointerId);
      last = pos(e);
      erase(last.x, last.y);
    };
    const up = () => {
      last = null;
      if (cleared() >= need) finish();
    };
    let finished = false;
    function finish() {
      if (finished) return;
      finished = true;
      canvas.removeEventListener('pointerdown', down);
      canvas.removeEventListener('pointermove', move);
      canvas.style.opacity = '0';
      setTimeout(resolve, 900);
    }
    canvas.addEventListener('pointerdown', down);
    canvas.addEventListener('pointermove', move);
    canvas.addEventListener('pointerup', up);
    canvas.addEventListener('pointercancel', up);
  });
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
