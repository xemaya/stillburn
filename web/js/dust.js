// Dust on the card, by how long she has been away. Only on the frame, the corners, the base and the
// ground in front: never on the face or the body. A light tap anywhere and it falls.

import { reduceMotion } from './fx.js';

const DPR = Math.min(2, window.devicePixelRatio || 1);

/** How much dust, by whole days since she was last here. 0 none, 1 a few specks, 2 corners and base, 3 a layer. */
export function dustLevel(daysAway) {
  if (!(daysAway > 0)) return 0;
  if (daysAway <= 2) return 1;
  if (daysAway <= 6) return 2;
  return 3;
}

const COUNT = [0, 22, 120, 340];
const DEPTH = [0, 0.09, 0.16, 0.26];

// Where dust may settle, in card units (0..1 across, 0..1 down; a little below 1 is the ground).
function place(level) {
  const D = DEPTH[level];
  for (let tries = 0; tries < 60; tries++) {
    const u = -0.015 + Math.random() * 1.03;
    const v = -0.015 + Math.random() * 1.075;
    // the figure: face and body stay clean
    if (((u - 0.5) / 0.34) ** 2 + ((v - 0.47) / 0.4) ** 2 < 1) continue;
    const edge = Math.min(u, 1 - u, v, 1 - v);
    const cu = Math.min(u, 1 - u);
    const cv = Math.min(v, 1 - v);
    const corner = Math.max(0, 1 - cu / 0.3) * Math.max(0, 1 - cv / 0.3);
    const base = v > 0.86 ? 0.6 : 0;
    const p = Math.max(0, 1 - edge / D) * 0.8 + corner * 0.6 + base;
    if (Math.random() < p * (level === 1 ? 0.5 : 1)) return { u, v };
  }
  return { u: Math.random() < 0.5 ? 0.02 : 0.98, v: 0.9 + Math.random() * 0.1 };
}

/**
 * Lay dust on `card` (an element) and wait for taps on `surface`.
 * With `drift`, it also falls by itself after that many ms. A key (Space or Enter) counts as a tap.
 * Returns { done } (resolves when it has all fallen) and stop() to remove it.
 */
export function dustOn(card, surface, level, { onTap = () => {}, drift = 0 } = {}) {
  const canvas = document.createElement('canvas');
  canvas.className = 'card-dust';
  document.body.append(canvas);
  let w = 0;
  let h = 0;
  const ctx = canvas.getContext('2d');
  const art = card.querySelector('img:not(.glow)');
  const fit = () => {
    w = innerWidth;
    h = innerHeight;
    canvas.width = Math.round(w * DPR);
    canvas.height = Math.round(h * DPR);
    ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  };
  fit();
  addEventListener('resize', fit);

  const big = level >= 3 ? 2.6 : 1.9;
  const specks = Array.from({ length: COUNT[level] }, () => {
    const { u, v } = place(level);
    const fluff = Math.random() < 0.12;
    return {
      u, v, r: fluff ? 1.6 + Math.random() * 2.4 : 0.45 + Math.random() * big,
      a: fluff ? 0.12 + Math.random() * 0.1 : 0.3 + Math.random() * 0.45,
      tone: 136 + Math.floor(Math.random() * 40), fluff, falling: false,
    };
  });
  // A thin film at the edges once she has been away a long time.
  let film = level >= 3 ? 1 : 0;
  const film0 = film;
  const total = specks.length;
  let resting = total;
  let tapsLeft = Math.max(1, level);

  let resolveDone;
  const done = new Promise((r) => (resolveDone = r));
  let stopped = false;
  let last = performance.now();

  const frame = (t) => {
    if (stopped) return;
    const dt = Math.min(40, t - last);
    last = t;
    const r = card.getBoundingClientRect();
    ctx.clearRect(0, 0, w, h);
    if (film > 0.01) {
      const cx = r.left + r.width / 2;
      const cy = r.top + r.height * 0.47;
      const g = ctx.createRadialGradient(cx, r.top + r.height / 2, r.width * 0.3, cx, r.top + r.height / 2, r.height * 0.72);
      g.addColorStop(0, 'rgba(150,146,138,0)');
      g.addColorStop(1, `rgba(150,146,138,${0.42 * film})`);
      ctx.globalAlpha = 1;
      ctx.fillStyle = g;
      ctx.fillRect(r.left, r.top, r.width, r.height);
      // The figure stays clear: punch out the face and body, soft at the edge.
      ctx.save();
      ctx.globalCompositeOperation = 'destination-out';
      ctx.translate(cx, cy);
      ctx.scale(1, (r.height * 0.4) / (r.width * 0.34));
      const k = ctx.createRadialGradient(0, 0, r.width * 0.26, 0, 0, r.width * 0.36);
      k.addColorStop(0, 'rgba(0,0,0,1)');
      k.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = k;
      ctx.beginPath();
      ctx.arc(0, 0, r.width * 0.36, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
      // The card has no ground: the film lies on the engraving only, or it would draw a grey box.
      if (art?.complete && art.naturalWidth) {
        ctx.globalCompositeOperation = 'destination-in';
        ctx.drawImage(art, r.left, r.top, r.width, r.height);
        ctx.globalCompositeOperation = 'source-over';
      }
    }
    let alive = 0;
    for (const s of specks) {
      if (s.gone) continue;
      if (s.falling) {
        s.vy += 0.0011 * dt;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        s.fade = Math.max(0, s.fade - dt / (reduceMotion ? 400 : 1400));
        if (s.y > h + 10 || s.fade <= 0) { s.gone = true; continue; }
      } else {
        s.x = r.left + s.u * r.width;
        s.y = r.top + s.v * r.height;
      }
      alive++;
      ctx.globalAlpha = s.a * (s.falling ? s.fade : 1);
      const c = s.tone;
      ctx.fillStyle = `rgb(${c},${c - 4},${c - 10})`;
      ctx.beginPath();
      ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
      ctx.fill();
    }
    if (!alive && resting === 0) {
      finish();
      return;
    }
    requestAnimationFrame(frame);
  };

  const knock = (e) => {
    if (e.target?.closest?.('button, a, input, textarea, select, .lamp-row')) return;
    if (!resting) return;
    const free = specks.filter((s) => !s.falling);
    const n = tapsLeft <= 1 ? free.length : Math.ceil(free.length / tapsLeft);
    // the loosest first: what sits highest falls first
    free.sort((a, b) => a.v - b.v + (Math.random() - 0.5) * 0.5);
    for (const s of free.slice(0, n)) {
      s.falling = true;
      s.fade = 1;
      s.vx = (Math.random() - 0.5) * 0.05;
      s.vy = -0.02 - Math.random() * 0.06;
    }
    resting -= n;
    tapsLeft = Math.max(1, tapsLeft - 1);
    film = film0 * (resting / total);
    if (e.clientX != null) onTap({ x: e.clientX, y: e.clientY, left: resting });
  };
  surface.addEventListener('pointerup', knock);
  const onKey = (e) => {
    if ((e.key === ' ' || e.key === 'Enter') && !e.target.closest?.('button, a, input, textarea, select')) {
      e.preventDefault();
      knock({});
    }
  };
  document.addEventListener('keydown', onKey);
  // A few specks drift off by themselves if she doesn't touch them.
  let drifting = 0;
  if (drift) drifting = setTimeout(() => { tapsLeft = 1; knock({}); }, drift);

  let finished = false;
  function finish() {
    if (finished) return;
    finished = true;
    stop();
    resolveDone();
  }
  function stop() {
    stopped = true;
    surface.removeEventListener('pointerup', knock);
    document.removeEventListener('keydown', onKey);
    clearTimeout(drifting);
    removeEventListener('resize', fit);
    canvas.remove();
  }
  if (!total) finish();
  else requestAnimationFrame(frame);
  // How much is still resting on the card, 0..1.
  return { done, stop, left: () => (total ? resting / total : 0) };
}
