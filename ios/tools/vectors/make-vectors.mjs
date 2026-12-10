// Test vectors for stream E's gesture models and the kept mark, made by running the web's own code under node
// (architecture.md 9.6, tools/README.md). Nothing here is a port: each vector is what web/js computes.
//
//   node ios/tools/vectors/make-vectors.mjs            write ios/tools/vectors/*.json
//   node ios/tools/vectors/make-vectors.mjs --check    fail if any file would change
//
// - ring.json   fx.js ring(): drag() under synthetic pointer events, the release velocity, then spin() frame by frame
//               (normal and reduced motion): RingDrag and RingSpin.
// - hold.json   ui.js hold(): pointer events and animation frames, the progress it reports, when it resolves:
//               HoldTracker.
// - trace.json  mark.js giveMark's tracing listener (lines 236-272), run on synthetic pointer events: TraceModel.
// - mark.json   the mark for birth 1994-03-02 sealed 2026-12-10 (mark.js markOf over reading.js compose, inputs as
//               ios/docs/rebuild/.work-flow-back/mark-edge.mjs), and mansionName of its star: MarkImage's golden glyph.
// - haze.json, eyes.json   the numbers fx.js haze() and opening.js inviteGuardian() use, read from their source.

import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const web = join(here, '../../../web/js');
const check = process.argv.includes('--check');

// ---------------------------------------------------------------- a small browser, enough for fx.js and ui.js

let now = 0;
let frames = [];
Object.defineProperty(globalThis, 'performance', { value: { now: () => now }, configurable: true, writable: true });
globalThis.requestAnimationFrame = (fn) => { frames.push(fn); return frames.length; };
globalThis.cancelAnimationFrame = () => {};
globalThis.location = { search: '' };
globalThis.window = { devicePixelRatio: 2 };
globalThis.addEventListener = () => {};
let reduced = false;
globalThis.matchMedia = () => ({ matches: reduced });

class El {
  constructor(tag) {
    this.tag = tag;
    this.attrs = {};
    this.children = [];
    this.listeners = {};
    this.style = { setProperty() {} };
    this.classList = { add() {}, remove() {}, contains: () => false };
    this.rect = { left: 0, top: 0, width: 380, height: 380 };
  }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  append(...c) { this.children.push(...c); }
  addEventListener(type, fn) { (this.listeners[type] ||= []).push(fn); }
  removeEventListener(type, fn) { this.listeners[type] = (this.listeners[type] || []).filter((f) => f !== fn); }
  dispatch(type, e = {}) { for (const fn of [...(this.listeners[type] || [])]) fn({ preventDefault() {}, pointerId: 1, ...e }); }
  getBoundingClientRect() { return { ...this.rect, right: this.rect.left + this.rect.width, bottom: this.rect.top + this.rect.height }; }
  set textContent(v) { this.text = v; }
  setPointerCapture() {}
}
globalThis.document = {
  createElement: (t) => new El(t),
  createElementNS: (_, t) => new El(t),
  getElementById: () => null,
  fonts: { load: async () => {} },
};
globalThis.localStorage = { getItem: () => null, setItem: () => {}, removeItem: () => {} };

/** Run the queued animation frames at time t (each frame may queue the next). */
function frameAt(t) {
  now = t;
  const run = frames;
  frames = [];
  for (const fn of run) fn(t);
}

const round = (x) => Math.round(x * 1e9) / 1e9;

// ---------------------------------------------------------------- ring.json (fx.js ring)

async function ringVectors() {
  const out = { about: 'fx.js ring(): drag(), then spin(tonight, velocity). Times in ms, angles in degrees.', cases: [] };
  const drags = [
    { name: 'slow quarter turn', natal: 15, tonight: 6, moves: [[0, -90], [40, -80], [80, -70], [120, -60], [160, -50], [200, -40]], up: 210 },
    { name: 'flick clockwise', natal: 15, tonight: 6, moves: [[0, -90], [16, -70], [32, -40], [48, -5], [64, 30]], up: 70 },
    { name: 'flick anticlockwise', natal: 3, tonight: 20, moves: [[0, 0], [16, -20], [32, -45], [48, -75]], up: 52 },
    { name: 'across the seam', natal: 0, tonight: 26, moves: [[0, 170], [20, 179], [40, -172], [60, -160]], up: 61 },
    { name: 'still release counts as .6', natal: 9, tonight: 9, moves: [[0, 10], [200, 10.5]], up: 400 },
    { name: 'eight samples kept', natal: 26, tonight: 1, moves: [[0, 0], [10, 3], [20, 6], [30, 9], [40, 12], [50, 15], [60, 18], [70, 21], [80, 24], [90, 27], [100, 30]], up: 100 },
    { name: 'held then flicked', natal: 12, tonight: 12, moves: [[0, 45], [300, 45], [316, 60], [332, 80]], up: 340 },
  ];
  for (const motion of [false, true]) {
    reduced = motion;
    const { ring } = await import(pathToFileURL(join(web, 'fx.js')).href + (motion ? '?reduced' : '?normal'));
    for (const d of drags) {
      frames = [];
      now = 1000;
      const r = ring({ natal: d.natal });
      r.rotateTo(d.natal);
      const turn = r.el.children[0].children[2]; // the turning group
      const rot = () => Number(/rotate\((-?[\d.e+-]+)/.exec(turn.attrs.transform)[1]);
      const start = rot();
      // The finger: angle a (deg, atan2 frame: 0 = right, 90 = down) at radius 150 from the centre (190, 190).
      const at = (a) => ({ clientX: 190 + 150 * Math.cos((a * Math.PI) / 180), clientY: 190 + 150 * Math.sin((a * Math.PI) / 180) });
      const released = r.drag();
      const samples = [];
      d.moves.forEach(([t, a], k) => {
        now = 1000 + t;
        r.el.dispatch(k === 0 ? 'pointerdown' : 'pointermove', at(a));
        samples.push({ t, angle: a, rotation: round(rot()) });
      });
      now = 1000 + d.up;
      r.el.dispatch('pointerup', {});
      const velocity = await released;
      const releaseDeg = rot();
      // spin, frame by frame at 60 fps from the moment it is called
      const s0 = 1000 + d.up + 16;
      now = s0;
      let resolved = null;
      const spun = r.spin(d.tonight, velocity);
      spun.then(() => { resolved = true; });
      const curve = [];
      let t = s0;
      for (let k = 0; k < 2000 && frames.length; k++) {
        t += 1000 / 60;
        frameAt(t);
        curve.push([round(t - s0), round(rot())]);
        await Promise.resolve();
      }
      await spun;
      const end = rot();
      // The duration, read back from a point of the ease-out quart: rot = from + (end - from)(1 - (1 - t/ms)^4).
      const mid = curve[Math.floor(curve.length / 2)];
      const ms = mid[0] / (1 - Math.pow(1 - (mid[1] - releaseDeg) / (end - releaseDeg), 1 / 4));
      out.cases.push({
        name: d.name, reduced: motion, natal: d.natal, tonight: d.tonight, start: round(start),
        samples, up: d.up, velocity: round(velocity), releaseDeg: round(releaseDeg),
        endDeg: round(end), ms: Math.round(ms * 1e6) / 1e6,
        // (elapsed ms since spin() was called, rotation) every tenth frame and the last
        curve: curve.filter((_, i) => i % 10 === 0 || i === curve.length - 1),
        done: resolved === true,
      });
    }
  }
  reduced = false;
  return out;
}

// ---------------------------------------------------------------- hold.json (ui.js hold)

async function holdVectors() {
  const { hold } = await import(pathToFileURL(join(web, 'ui.js')).href);
  const out = { about: 'ui.js hold(): events at raw ms, frames every 16 ms; progress as reported, and when it resolves.', cases: [] };
  const cases = [
    { name: 'held straight through', ms: 900, accumulate: false, events: [['down', 100], ['up', 1300]] },
    { name: 'let go early, plain: starts again', ms: 900, accumulate: false, events: [['down', 0], ['up', 400], ['down', 900], ['up', 2200]] },
    { name: 'let go early, accumulating: kept', ms: 2800, accumulate: true, events: [['down', 0], ['up', 1000], ['down', 1500], ['up', 2600], ['down', 3100], ['up', 4000]] },
    { name: 'tend', ms: 1400, accumulate: false, events: [['down', 600], ['up', 2100]] },
    { name: 'callback, accumulating', ms: 4200, accumulate: true, events: [['down', 0], ['up', 2000], ['down', 2500], ['up', 5000]] },
  ];
  for (const c of cases) {
    frames = [];
    now = 0;
    const el = new El('div');
    const reports = [];
    let doneAt = null;
    const p = hold(el, { ms: c.ms, accumulate: c.accumulate, onProgress: (v) => reports.push([now, round(v)]) });
    p.then(() => { doneAt = now; });
    const end = c.events[c.events.length - 1][1] + 200;
    let e = 0;
    for (let t = 0; t <= end; t += 16) {
      while (e < c.events.length && c.events[e][1] <= t) {
        now = c.events[e][1];
        el.dispatch(c.events[e][0] === 'down' ? 'pointerdown' : 'pointerup');
        e++;
      }
      frameAt(t);
      await Promise.resolve();
    }
    // keep only the reports at the events and every 160 ms, and the last one
    const kept = reports.filter((r, i) => i === reports.length - 1 || r[1] === 0 || r[1] === 1 || Math.round(r[0]) % 160 === 0);
    out.cases.push({ ...c, frame: 16, reports: kept, doneAt });
  }
  return out;
}

// ---------------------------------------------------------------- trace.json (mark.js giveMark, the tracing listener)

function traceListener() {
  const src = readFileSync(join(web, 'mark.js'), 'utf8');
  const consts = ['W', 'H', 'SPINE'].map((k) => new RegExp(`const ${k} = [^;]+;`).exec(src)[0]).join('\n');
  const a = src.indexOf('  // Trace:');
  const b = src.indexOf('  tip.clear();', a);
  if (a < 0 || b < 0) throw new Error('mark.js: the tracing listener moved; update make-vectors.mjs');
  const block = src.slice(a, b).replace('await new Promise((resolve) =>', 'const done = new Promise((resolve) =>');
  // The listener reads lit, paint, canvas, box, tip and FAST from giveMark's scope.
  return new Function('canvas', 'box', 'tip', 'FAST', 'state', `${consts}
    let lit = 0;
    const paint = () => { state.lit = lit; };
    ${block}
    return { done, read: () => lit };`);
}

function traceVectors() {
  const make = traceListener();
  const out = {
    about: 'mark.js giveMark tracing: pointer events in mark units (300 x 470 box); lit after each event (0...1).',
    spine: { x: 150, top: 26, bottom: 448 }, near: 46, window: 70, finish: 0.97,
    cases: [],
  };
  const paths = {
    'straight down the stroke': { events: Array.from({ length: 31 }, (_, k) => [k === 0 ? 'down' : 'move', 150, 26 + k * 14.5]) },
    'starts below the seal: nothing': { events: [['down', 150, 200], ['move', 150, 260], ['move', 150, 320]] },
    'too far to the side': { events: [['down', 150, 30], ['move', 200, 90], ['move', 197, 100], ['move', 150, 100]] },
    'jumps ahead: ignored': { events: [['down', 150, 40], ['move', 150, 90], ['move', 150, 300], ['move', 150, 150]] },
    'going up does nothing': { events: [['down', 150, 30], ['move', 150, 80], ['move', 150, 120], ['move', 150, 60], ['move', 150, 30]] },
    'lift and come back': { events: [['down', 150, 30], ['move', 150, 90], ['move', 150, 140], ['up', 150, 140], ['move', 150, 200], ['down', 150, 150], ['move', 150, 210]] },
    'wavy, inside the band': { events: Array.from({ length: 40 }, (_, k) => [k === 0 ? 'down' : 'move', 150 + 40 * Math.sin(k / 3), 26 + k * 11]) },
    'above the top, within the window': { events: [['down', 150, -40], ['move', 150, 10], ['move', 150, 60]] },
  };
  for (const [name, { events }] of Object.entries(paths)) {
    const canvas = new El('canvas');
    canvas.rect = { left: 0, top: 0, width: 300, height: 470 };
    const state = { lit: 0 };
    const tip = { classList: { remove() {} } };
    const run = make(canvas, () => canvas.getBoundingClientRect(), tip, false, state);
    let finished = false;
    run.done.then(() => { finished = true; });
    const lits = [];
    for (const [type, x, y] of events) {
      canvas.dispatch(type === 'down' ? 'pointerdown' : type === 'up' ? 'pointerup' : 'pointermove', { clientX: x, clientY: y });
      lits.push(round(run.read()));
    }
    out.cases.push({ name, events: events.map(([t, x, y]) => [t, round(x), round(y)]), lit: lits });
  }
  return out;
}

// ---------------------------------------------------------------- mark.json (the golden glyph)

async function markVectors() {
  const R = await import(pathToFileURL(join(web, 'rules.js')).href);
  const C = await import(pathToFileURL(join(web, 'copy.js')).href);
  const { compose } = await import(pathToFileURL(join(web, 'reading.js')).href);
  const { markOf } = await import(pathToFileURL(join(web, 'mark.js')).href);
  const chart = R.chartOf({ y: 1994, m: 3, d: 2 });
  const sealed = { y: 2026, m: 12, d: 10 };
  const line = 'They keep me waiting at the door and I cannot tell what we are.';
  const sk = R.skeleton({ door: 'love', shadowKey: 'wontchoose', line, natal: chart.natal, sealed });
  const sh = R.shadowOf('love', 'wontchoose');
  const r = { block: sk.block, focus: null, line: null, source: 'local', ...R.chooseRemedy({ candidates: sh.remedies, object: 'lamp', pick: null, still: sk.still }) };
  const plan = { route: 'knot', act: null, occasion: true, occasionInDays: 1 };
  const reading = compose({ sk, r, chart, warm: { object: 'lamp' }, sealed, line, plan });
  const m = markOf({ plan, reading, chart, sealed });
  return {
    about: 'markOf for birth 1994-03-02, sealed 2026-12-10, plan "for tomorrow" (inputs of .work-flow-back/mark-edge.mjs)',
    birth: '1994-03-02', sealed: '2026-12-10', plan,
    glyph: { bija: m.bija, lines: m.lot.lines.map((x) => (x ? 1 : 0)), moving: m.lot.moving, natal: m.natal, label: m.label, day: m.day, stamp: m.stamp },
    guardian: chart.guardian,
    mansionName: R.mansionName(m.natal),
    bijaFromCopy: C.GUARDIANS[chart.guardian].bija,
  };
}

// ---------------------------------------------------------------- haze.json and eyes.json (numbers from the source)

function sourceNumbers() {
  const fx = readFileSync(join(web, 'fx.js'), 'utf8');
  const opening = readFileSync(join(web, 'opening.js'), 'utf8');
  const need = (src, re, what) => {
    const m = re.exec(src);
    if (!m) throw new Error(`${what}: not found in the web source; update make-vectors.mjs`);
    return Number(m[1]);
  };
  const haze = {
    about: 'fx.js haze(): the brush, the stamp spacing, the probe grid, the clear threshold, how often it measures.',
    need: need(opening, /await haze\(cover, ([\d.]+)\)/, 'opening.js haze need'),
    brushMin: need(fx, /const brush = Math\.max\((\d+), w \* [\d.]+\)/, 'brush min'),
    brushShare: need(fx, /const brush = Math\.max\(\d+, w \* ([\d.]+)\)/, 'brush share'),
    step: need(fx, /dist \/ \(brush \* ([\d.]+)\)/, 'stamp step'),
    columns: need(fx, /probe\.width = (\d+)/, 'probe width'),
    rows: need(fx, /probe\.height = (\d+)/, 'probe height'),
    clearBelow: need(fx, /if \(d\[i\] < (\d+)\) clear\+\+/, 'clear threshold'),
    measureEvery: need(fx, /\+\+moves % (\d+) === 0/, 'measure every'),
    centre: need(fx, /addColorStop\(0, 'rgba\(0,0,0,([\d.]+)\)'\)/, 'brush centre alpha'),
    veil: need(fx, /fillStyle = 'rgba\(205, 207, 205, ([\d.]+)\)'/, 'veil alpha'),
    blobs: need(fx, /for \(let i = 0; i < (\d+); i\+\+\) \{\n\s+const x = Math\.random\(\) \* w;/, 'blobs'),
    finishDelay: need(fx, /setTimeout\(resolve, (\d+)\)/, 'finish delay'),
  };
  const eyes = {
    about: 'opening.js inviteGuardian(): a touch opens the nearest unopened eye within this many points; the close-up zoom.',
    within: need(opening, /if \(bestD <= (\d+)\) open\(best\)/, 'eye radius'),
    zoom: need(opening, /const zoom = ([\d.]+);/, 'zoom'),
  };
  return { haze, eyes };
}

// ---------------------------------------------------------------- write or check

const files = {
  'ring.json': await ringVectors(),
  'hold.json': await holdVectors(),
  'trace.json': traceVectors(),
  'mark.json': await markVectors(),
  ...Object.fromEntries(Object.entries(sourceNumbers()).map(([k, v]) => [`${k}.json`, v])),
};
let stale = 0;
for (const [name, data] of Object.entries(files)) {
  const path = join(here, name);
  const text = JSON.stringify(data, null, 1) + '\n';
  if (check) {
    if (!existsSync(path) || readFileSync(path, 'utf8') !== text) { console.error(`vectors: ${name} is stale`); stale++; }
  } else writeFileSync(path, text);
}
if (check && stale) process.exit(1);
console.log(`vectors: ${check ? 'checked' : 'wrote'} ${Object.keys(files).length} files`);
