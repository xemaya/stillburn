// Draw one moment of an appearing exactly as the app would, with the dice fixed.
import { GUARDIANS } from '/js/copy.js';
import { LIGHTS, META, MS } from '/js/lights/index.js';
import { APPEAR_MS, paintAppear, ease } from '/js/lights/paint.js';
import { loadLayers } from '/lab/fixtures/layers.js'; // only the rejected fixtures still draw painted layers
import { loadPlateLight } from '/js/lights/seep.js';

// Also: &light=0 draws the card alone (the validator's baseline); &check=1 hides the label and
// exposes the geometry as window.__geom; &bench=1 times the light's drawing as window.__bench;
// &mod=/lab/... draws a module under trial in place of the registered one (same exports).
const q = new URLSearchParams(location.search);
const key = LIGHTS[q.get('g')] ? q.get('g') : 'vairocana';
const modUrl = q.get('mod');
const trial = modUrl && /^\/(lab|js\/lights)\/[\w./-]+\.js$/.test(modUrl) && !modUrl.includes('..') ? await import(modUrl) : null;
let t = Math.max(0, Math.min(1, +(q.get('t') ?? 0.4)));
if (!Number.isFinite(t)) t = 0.4;
let seed = +(q.get('seed') || 1) >>> 0;
Math.random = () => { seed = (seed + 0x6D2B79F5) >>> 0; let x = seed; x = Math.imul(x ^ (x >>> 15), x | 1); x ^= x + Math.imul(x ^ (x >>> 7), x | 61); return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };

const g = GUARDIANS[key];
const stage = document.getElementById('stage');
const el = document.createElement('section');
el.className = 'screen plate-screen in';
const slot = document.createElement('div');
slot.className = 'slot';
const plate = document.createElement('div');
plate.className = 'plate';
plate.innerHTML = `<div class="plate-in"><img class="glow" src="/img/plates/${key}.png" alt=""><img class="art" src="/img/plates/${key}.png" alt=""></div>`;
el.append(slot, plate);
stage.append(el);
const img = plate.querySelector('img.art');
await img.decode().catch(() => {});

const meta = trial ? { ms: trial.ms, point: trial.point !== false, plate: !!trial.plate } : META[key];
const ms = (trial ? trial.ms : MS[key]) || APPEAR_MS;
const life = t * ms;
// The card as the app shows it at that moment: it starts to come up 0.9 s in (opening.js).
const show = ease(Math.max(0, Math.min(1, (life - 900) / 3600)));
const clear = ease(Math.max(0, Math.min(1, (life - 1300) / 4200)));
plate.style.opacity = String(show);
img.style.filter = `grayscale(${0.5 * (1 - clear)}) brightness(${0.3 + 0.7 * clear})`;

const canvas = document.getElementById('fx');
const DPR = Math.min(2, devicePixelRatio || 1);
const w = innerWidth;
const h = innerHeight;
canvas.width = w * DPR;
canvas.height = h * DPR;
const ctx = canvas.getContext('2d');
ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
const r = plate.getBoundingClientRect();
const [[lx, ly], [rx, ry]] = g.eyes;
const brow = { x: r.left + (r.width * (lx + rx)) / 200, y: r.top + (r.height * ((ly + ry) / 2 - 2.6)) / 100 };
const engraving = meta.plate ? await loadPlateLight(key) : null;
const layers = meta.plate ? [] : await loadLayers(key);
const make = () => (trial ? trial.default : LIGHTS[key])({ o: brow, rect: r, reach: Math.hypot(w, h), w, h, dpr: DPR, layers, plate: engraving });
const draw = make();
ctx.globalCompositeOperation = 'lighter';
if (q.get('light') !== '0') paintAppear(ctx, draw, brow, t, life, { point: meta.point });
if (q.get('check')) {
  const eyes = g.eyes.map(([x, y]) => ({ x: r.left + (r.width * x) / 100, y: r.top + (r.height * y) / 100 }));
  window.__geom = { key, w, h, dpr: DPR, ms, rect: { left: r.left, top: r.top, width: r.width, height: r.height }, brow, eyes, meta };
} else {
  document.getElementById('label').textContent = `${key}  t=${t.toFixed(2)}  ${(life / 1000).toFixed(1)}s`;
}
if (q.get('bench')) {
  // What one frame of the light costs on the CPU, over a whole appearing, on a canvas of its own.
  const c = document.createElement('canvas');
  c.width = w * DPR;
  c.height = h * DPR;
  const x = c.getContext('2d');
  x.setTransform(DPR, 0, 0, DPR, 0, 0);
  x.globalCompositeOperation = 'lighter';
  const s0 = performance.now();
  const d = make();
  const setup = performance.now() - s0;
  const times = [];
  for (let i = 0; i <= 120; i++) {
    const tt = i / 120;
    const a = performance.now();
    paintAppear(x, d, brow, tt, tt * ms, { point: meta.point });
    times.push(performance.now() - a);
  }
  x.getImageData(0, 0, 1, 1);
  times.sort((a, b) => a - b);
  window.__bench = { setup, median: times[60], p90: times[108], max: times[120] };
}
document.title = 'ready';
