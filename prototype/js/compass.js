import { BRANCHES } from './almanac.js';
import { MANSIONS, QUADRANTS } from './content.js';

const R = { quad: 484, manOuter: 464, manText: 437, manInner: 416, tick: 398, brOuter: 362, brText: 329, brInner: 304, vec: 286, inner: 184, core: 118, med: 62 };

const pt = (deg, r) => {
  const a = (deg - 90) * Math.PI / 180;
  return [Math.cos(a) * r, Math.sin(a) * r];
};
const f = (n) => n.toFixed(2);

function arc(r, a0, a1) {
  const [x0, y0] = pt(a0, r), [x1, y1] = pt(a1, r);
  return `M${f(x0)} ${f(y0)}A${r} ${r} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${f(x1)} ${f(y1)}`;
}

function sector(r0, r1, a0, a1) {
  const [x0, y0] = pt(a0, r1), [x1, y1] = pt(a1, r1), [x2, y2] = pt(a1, r0), [x3, y3] = pt(a0, r0);
  return `M${f(x0)} ${f(y0)}A${r1} ${r1} 0 0 1 ${f(x1)} ${f(y1)}L${f(x2)} ${f(y2)}A${r0} ${r0} 0 0 0 ${f(x3)} ${f(y3)}Z`;
}

// Small deterministic PRNG so the raden flecks never move between renders.
function rng(seed) {
  let s = seed;
  return () => ((s = (s * 1664525 + 1013904223) % 4294967296) / 4294967296);
}

/**
 * Draw the astrolabe. The top of the instrument is the "you / now" axis:
 * the branch ring is turned so the natal branch sits at 12 o'clock, and the
 * mansion ring is turned so today's lodge sits at 12 o'clock.
 */
export function renderCompass(host, { natal, day, mansion, rel, bija }) {
  const mStep = 360 / 28;
  let s = '';

  // Outer ring: 28 lodges, turned so today's lodge is on the meridian.
  s += `<g transform="rotate(${f(-mansion * mStep)})">`;
  for (let q = 0; q < 4; q++) {
    const a0 = (q * 7 - 0.5) * mStep + 1.2, a1 = (q * 7 + 6.5) * mStep - 1.2;
    s += `<path class="c-quad" d="${arc(R.quad, a0, a1)}"/>`;
    s += `<text class="c-quad-t" transform="rotate(${f((q * 7 + 3) * mStep)}) translate(0 ${-R.quad - 9})">${QUADRANTS[q].name.toUpperCase()} · ${QUADRANTS[q].dir.toUpperCase()}</text>`;
  }
  s += `<circle class="c-hair" r="${R.manOuter}"/><circle class="c-hair" r="${R.manInner}"/>`;
  s += `<path class="c-man-on" d="${sector(R.manInner, R.manOuter, (mansion - 0.5) * mStep, (mansion + 0.5) * mStep)}"/>`;
  for (let i = 0; i < 28; i++) {
    const [x0, y0] = pt((i + 0.5) * mStep, R.manInner), [x1, y1] = pt((i + 0.5) * mStep, R.manOuter);
    s += `<line class="c-div" x1="${f(x0)}" y1="${f(y0)}" x2="${f(x1)}" y2="${f(y1)}"/>`;
    s += `<text class="c-man${i === mansion ? ' on' : ''}" transform="rotate(${f(i * mStep)}) translate(0 ${-R.manText})">${MANSIONS[i].toUpperCase()}</text>`;
  }
  s += '</g>';

  // Degree ticks (fixed).
  for (let i = 0; i < 72; i++) {
    const long = i % 6 === 0;
    const [x0, y0] = pt(i * 5, R.tick), [x1, y1] = pt(i * 5, R.tick + (long ? 10 : 5));
    s += `<line class="c-tick" x1="${f(x0)}" y1="${f(y0)}" x2="${f(x1)}" y2="${f(y1)}"/>`;
  }

  // Raden flecks.
  const rand = rng(7);
  const hues = ['#C9E7E2', '#DDD1EB', '#EAE6DD'];
  for (let i = 0; i < 150; i++) {
    const band = rand() < 0.6 ? [R.inner + 8, R.brInner - 10] : [R.brOuter + 6, R.tick - 6];
    const [x, y] = pt(rand() * 360, band[0] + rand() * (band[1] - band[0]));
    s += `<circle cx="${f(x)}" cy="${f(y)}" r="${f(0.5 + rand() * 1.3)}" fill="${hues[i % 3]}" opacity="${f(0.12 + rand() * 0.5)}"/>`;
  }

  // Branch ring: 12 zodiac years, natal branch on the meridian.
  s += `<g transform="rotate(${-natal * 30})">`;
  s += `<circle class="c-hair" r="${R.brOuter}"/><circle class="c-hair" r="${R.brInner}"/>`;
  for (let i = 0; i < 12; i++) {
    const [x0, y0] = pt(i * 30 + 15, R.brInner), [x1, y1] = pt(i * 30 + 15, R.brOuter);
    s += `<line class="c-div" x1="${f(x0)}" y1="${f(y0)}" x2="${f(x1)}" y2="${f(y1)}"/>`;
    const cls = i === natal ? ' natal' : (i === day ? ' on' : '');
    s += `<text class="c-br${cls}" transform="rotate(${i * 30}) translate(0 ${-R.brText})">${BRANCHES[i].toUpperCase()}</text>`;
  }
  // The vector from the natal branch to the day's branch.
  const [nx, ny] = pt(natal * 30, R.vec), [dx, dy] = pt(day * 30, R.vec);
  if (rel !== 'same') s += `<line class="c-vec ${rel}" x1="${f(nx)}" y1="${f(ny)}" x2="${f(dx)}" y2="${f(dy)}"/>`;
  s += `<circle class="c-dot-day" cx="${f(dx)}" cy="${f(dy)}" r="6"/>`;
  s += `<circle class="c-dot-natal" cx="${f(nx)}" cy="${f(ny)}" r="7"/>`;
  if (rel === 'same') s += `<circle class="c-dot-ring" cx="${f(nx)}" cy="${f(ny)}" r="15"/>`;
  s += '</g>';

  // Meridian: the fixed "you / now" axis both rings are read against.
  s += `<line class="c-meridian" x1="0" y1="${-R.med}" x2="0" y2="${-R.quad - 26}"/><path class="c-meridian-cap" d="M0 ${-R.quad - 20}l-5 -10h10z"/>`;

  // Core.
  s += `<circle class="c-hair" r="${R.inner}"/><circle class="c-hair faint" r="${R.core}"/>`;
  s += `<circle class="c-med" r="${R.med}"/><text class="c-bija" y="16">${bija}</text>`;

  host.innerHTML = `<svg class="compass" viewBox="-520 -520 1040 1040" width="1040" height="1040">${s}</svg>`;
}

/** Pan with one finger, pinch or wheel to zoom, double-tap to recentre. */
export function initCompassGestures(stage, pan) {
  const HOME = { x: 0, y: 0, s: 0.5 };
  const v = { ...HOME };
  const pts = new Map();
  let pinch0 = null, lastTap = 0;

  const apply = (smooth) => {
    pan.style.transition = smooth ? 'transform .6s cubic-bezier(.2,.7,.2,1)' : 'none';
    pan.style.transform = `translate(${v.x}px, ${v.y}px) scale(${v.s})`;
  };
  const clamp = () => {
    v.s = Math.min(1.7, Math.max(0.42, v.s));
    const lim = 520 * v.s;
    v.x = Math.min(lim, Math.max(-lim, v.x));
    v.y = Math.min(lim, Math.max(-lim, v.y));
  };

  stage.addEventListener('pointerdown', (e) => {
    stage.setPointerCapture(e.pointerId);
    pts.set(e.pointerId, [e.clientX, e.clientY]);
    if (pts.size === 2) {
      const [a, b] = [...pts.values()];
      pinch0 = { d: Math.hypot(a[0] - b[0], a[1] - b[1]), s: v.s };
    }
  });
  stage.addEventListener('pointermove', (e) => {
    const p = pts.get(e.pointerId);
    if (!p) return;
    if (pts.size === 1) {
      v.x += e.clientX - p[0];
      v.y += e.clientY - p[1];
    }
    pts.set(e.pointerId, [e.clientX, e.clientY]);
    if (pts.size === 2 && pinch0) {
      const [a, b] = [...pts.values()];
      v.s = pinch0.s * Math.hypot(a[0] - b[0], a[1] - b[1]) / pinch0.d;
    }
    clamp();
    apply(false);
  });
  const up = (e) => {
    pts.delete(e.pointerId);
    pinch0 = null;
    if (e.type === 'pointerup') {
      const now = performance.now();
      if (now - lastTap < 300) { Object.assign(v, HOME); apply(true); }
      lastTap = now;
    }
  };
  stage.addEventListener('pointerup', up);
  stage.addEventListener('pointercancel', up);
  stage.addEventListener('wheel', (e) => {
    e.preventDefault();
    v.s *= e.deltaY < 0 ? 1.06 : 0.94;
    clamp();
    apply(false);
  }, { passive: false });

  apply(false);
  return { home: () => { Object.assign(v, HOME); apply(true); } };
}
