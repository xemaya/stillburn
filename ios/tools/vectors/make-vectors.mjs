// Test vectors for stream E's gesture models and the kept mark, made by running the web's own code under node
// (architecture.md 9.6, tools/README.md). Nothing here is a port: each vector is what web/js computes.
//
//   node ios/tools/vectors/make-vectors.mjs            write ios/tools/vectors/*.json
//   node ios/tools/vectors/make-vectors.mjs --check    fail if any file would change
//
// - ring.json   fx.js ring(): drag() under synthetic pointer events, the release velocity, then spin() frame by frame
//               (normal and reduced motion): RingDrag and RingSpin.
// - hold.json   ui.js hold(): pointer events, Space held down and the window losing focus, animation frames, the
//               progress it reports, when it resolves: HoldTracker.
// - trace.json  mark.js giveMark's tracing listener (lines 236-272), run on synthetic pointer events: TraceModel.
// - mark.json   the mark for birth 1994-03-02 sealed 2026-12-10 (mark.js markOf over reading.js compose, inputs as
//               ios/docs/rebuild/.work-flow-back/mark-edge.mjs), and mansionName of its star: MarkImage's golden glyph.
// - dust.json   dust.js dustOn(): taps, keys and the drift on the card's dust; what falls at each, what is left, the
//               film, when it is done. No Swift reads it yet: it is for the dust the native home screen will have.
// - haze.json, eyes.json   FROZEN, not read from the web: the web dropped the haze and the eyes in 51d7779 (the
//               guardian appears by its own light now, with no touch). They keep fx.js haze()'s and opening.js
//               inviteGuardian()'s numbers as they were at 10ea427, while HazeGrid and EyesModel still read them;
//               retire them with those.

import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const web = join(here, '../../../web/js');
const check = process.argv.includes('--check');

// ---------------------------------------------------------------- a small browser, enough for fx.js, ui.js and dust.js

let now = 0;
let frames = [];
Object.defineProperty(globalThis, 'performance', { value: { now: () => now }, configurable: true, writable: true });
globalThis.requestAnimationFrame = (fn) => { frames.push(fn); return frames.length; };
globalThis.cancelAnimationFrame = () => {};
globalThis.location = { search: '' };
globalThis.window = { devicePixelRatio: 2 };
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
  hasAttribute(k) { return k in this.attrs; }
  append(...c) { this.children.push(...c); }
  addEventListener(type, fn) { (this.listeners[type] ||= []).push(fn); }
  removeEventListener(type, fn) { this.listeners[type] = (this.listeners[type] || []).filter((f) => f !== fn); }
  dispatch(type, e = {}) { for (const fn of [...(this.listeners[type] || [])]) fn({ preventDefault() {}, pointerId: 1, ...e }); }
  getBoundingClientRect() { return { ...this.rect, right: this.rect.left + this.rect.width, bottom: this.rect.top + this.rect.height }; }
  set textContent(v) { this.text = v; }
  setPointerCapture() {}
  querySelector() { return null; }
  remove() { this.removed = true; }
  getContext() { return (this.ctx ||= new Ctx()); }
}
/**
 * A 2d context that draws nothing and keeps what dust.js's frame tells: the specks drawn (the arcs painted over, not
 * the one that punches the figure out of the film) and the film's alpha.
 */
class Ctx {
  constructor() { this.specks = 0; this.film = null; this.globalCompositeOperation = 'source-over'; this.saved = []; }
  clearRect() { this.specks = 0; this.film = null; }
  arc() { if (this.globalCompositeOperation === 'source-over') this.specks++; }
  save() { this.saved.push(this.globalCompositeOperation); }
  restore() { this.globalCompositeOperation = this.saved.pop() ?? 'source-over'; }
  createRadialGradient() {
    return { addColorStop: (k, c) => { const m = /^rgba\(150,146,138,(.+)\)$/.exec(c); if (k === 1 && m) this.film = Number(m[1]); } };
  }
  setTransform() {} fillRect() {} translate() {} scale() {} beginPath() {} fill() {} drawImage() {}
}
// The window's and the document's own listeners: a hold lets go when the window loses focus (ui.js hold), and a key
// knocks the dust off (dust.js dustOn).
const page = new El('window');
const doc = new El('document');
globalThis.addEventListener = (type, fn) => page.addEventListener(type, fn);
globalThis.removeEventListener = (type, fn) => page.removeEventListener(type, fn);
globalThis.document = {
  createElement: (t) => new El(t),
  createElementNS: (_, t) => new El(t),
  getElementById: () => null,
  fonts: { load: async () => {} },
  body: new El('body'),
  addEventListener: (type, fn) => doc.addEventListener(type, fn),
  removeEventListener: (type, fn) => doc.removeEventListener(type, fn),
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
  const out = {
    about: 'ui.js hold(): events at raw ms, frames every 16 ms; progress as reported, and when it resolves. ' +
      'via "key": Space held down in place of a finger, its auto-repeats (at `repeats`) ignored. ' +
      '"blur": the window losing focus, which lets go as an up does.',
    cases: [],
  };
  const cases = [
    { name: 'held straight through', ms: 900, accumulate: false, events: [['down', 100], ['up', 1300]] },
    { name: 'let go early, plain: starts again', ms: 900, accumulate: false, events: [['down', 0], ['up', 400], ['down', 900], ['up', 2200]] },
    { name: 'let go early, accumulating: kept', ms: 2800, accumulate: true, events: [['down', 0], ['up', 1000], ['down', 1500], ['up', 2600], ['down', 3100], ['up', 4000]] },
    { name: 'tend', ms: 1400, accumulate: false, events: [['down', 600], ['up', 2100]] },
    { name: 'callback, accumulating', ms: 4200, accumulate: true, events: [['down', 0], ['up', 2000], ['down', 2500], ['up', 5000]] },
    { name: 'held by Space: its repeats change nothing', ms: 900, accumulate: false, via: 'key', events: [['down', 100], ['up', 1300]], repeats: [600, 650, 700, 750, 800, 850, 900, 950] },
    { name: 'the window loses focus: let go, and the burn keeps what was held', ms: 1400, accumulate: true, via: 'key', events: [['down', 0], ['blur', 700], ['down', 1200], ['up', 2400]] },
  ];
  for (const c of cases) {
    frames = [];
    now = 0;
    page.listeners = {};
    const el = new El('div');
    const reports = [];
    let doneAt = null;
    const p = hold(el, { ms: c.ms, accumulate: c.accumulate, onProgress: (v) => reports.push([now, round(v)]) });
    p.then(() => { doneAt = now; });
    const send = (kind) => {
      if (kind === 'blur') page.dispatch('blur');
      else if (kind === 'repeat') el.dispatch('keydown', { key: ' ', repeat: true, pointerId: undefined });
      else if (c.via === 'key') el.dispatch(kind === 'down' ? 'keydown' : 'keyup', { key: ' ', repeat: false, pointerId: undefined });
      else el.dispatch(kind === 'down' ? 'pointerdown' : 'pointerup');
    };
    const timeline = [...c.events, ...(c.repeats || []).map((t) => ['repeat', t])].sort((a, b) => a[1] - b[1]);
    const end = c.events[c.events.length - 1][1] + 200;
    let e = 0;
    for (let t = 0; t <= end; t += 16) {
      while (e < timeline.length && timeline[e][1] <= t) {
        now = timeline[e][1];
        send(timeline[e][0]);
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

// ---------------------------------------------------------------- dust.json (dust.js dustOn)

/** A repeatable Math.random (mulberry32) for the runs that draw from it. */
function seeded(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), a | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

async function dustVectors() {
  const src = readFileSync(join(web, 'dust.js'), 'utf8');
  const find = (re, what) => {
    const m = re.exec(src);
    if (!m) throw new Error(`dust.js ${what}: not found; update make-vectors.mjs`);
    return m;
  };
  const need = (re, what) => find(re, what).slice(1).map(Number);
  const list = (re, what) => find(re, what)[1].split(',').map(Number);
  const [fadeReducedMs, fadeMs] = need(/dt \/ \(reduceMotion \? (\d+) : (\d+)\)/, 'fade');
  const [fu, fru, fv, frv] = need(/\(\(u - ([\d.]+)\) \/ ([\d.]+)\) \*\* 2 \+ \(\(v - ([\d.]+)\) \/ ([\d.]+)\) \*\* 2 < 1/, 'figure');
  const shape = {
    count: list(/const COUNT = \[([\d, ]+)\];/, 'COUNT'),
    depth: list(/const DEPTH = \[([\d., ]+)\];/, 'DEPTH'),
    figure: { u: fu, ru: fru, v: fv, rv: frv },
    fadeMs, fadeReducedMs,
    gravity: need(/s\.vy \+= ([\d.]+) \* dt;/, 'gravity')[0],
    dtCap: need(/const dt = Math\.min\((\d+), t - last\);/, 'dt cap')[0],
    film: need(/rgba\(150,146,138,\$\{([\d.]+) \* film\}\)/, 'film alpha')[0],
  };

  // The reduced-motion run needs its own dust.js, bound to an fx.js that read prefers-reduced-motion as set.
  const fxUrl = pathToFileURL(join(web, 'fx.js')).href;
  const bound = src.replace("from './fx.js'", `from '${fxUrl}?reduced'`);
  if (bound === src) throw new Error("dust.js no longer imports './fx.js'; update make-vectors.mjs");
  const plain = await import(pathToFileURL(join(web, 'dust.js')).href);
  reduced = true;
  const slow = await import(`data:text/javascript,${encodeURIComponent(bound)}`);
  reduced = false;

  // A speck is gone when it has faded or fallen below the screen (y > height + 10). On a phone most fall out before
  // they fade, at a moment that depends on where each sat and how it was knocked: chance, which a vector must not pin.
  // So this screen is tall enough that none falls out, and doneAt is the fade's alone.
  const screen = { width: 390, height: 2000 };
  const card = { left: 75, top: 150, width: 240, height: 340 };
  const out = {
    about: 'dust.js dustOn(card, stage, level, { drift, onTap }): frames every 16 ms from 0, when dustOn is called. ' +
      'Each entry of `after` is [ms, what, specks still resting, onTap called, the film\'s alpha on the next frame or ' +
      'null]. doneAt is when `done` resolves, once every speck is gone: faded (fadeMs from the first frame after its ' +
      'knock) or below the screen (y > height + 10), which this tall screen never lets happen first. Math.random is ' +
      'seeded, and every case is the same for five seeds. The numbers before the cases shape the dust and are read ' +
      'from the source: COUNT, DEPTH, the figure that stays clean, the fade, the fall.',
    ...shape, screen, card, frame: 16, cases: [],
  };
  const cases = [
    { name: 'none: done at once', level: 0, events: [] },
    { name: 'a few specks: one tap takes them all', level: 1, events: [['tap', 1000, 195, 420]] },
    { name: 'corners and base: two taps', level: 2, events: [['tap', 1000, 120, 200], ['tap', 1600, 260, 470]] },
    { name: 'a layer: three taps, and the film thins with what is left', level: 3, events: [['tap', 1000, 195, 300], ['tap', 1500, 100, 480], ['tap', 2000, 300, 180]] },
    { name: 'taps on a control, or once all is falling, knock nothing', level: 3, events: [['tap on a control', 800, 195, 700], ['tap', 1000, 195, 300], ['tap', 1400, 195, 300], ['tap', 1800, 195, 300], ['tap', 2000, 195, 300]] },
    { name: 'Space or Enter knocks as a tap does, with no flare', level: 2, events: [['key', 1000, ' '], ['key', 1200, 'a'], ['key on a control', 1300, 'Enter'], ['key', 1500, 'Enter']] },
    { name: 'a few specks drift off by themselves', level: 1, drift: 5000, events: [] },
    { name: 'a tap first: all is gone before the drift comes', level: 1, drift: 5000, events: [['tap', 2000, 195, 420]] },
    { name: 'reduced motion: the specks fade in .4 s', level: 2, reduced: true, events: [['tap', 1000, 195, 300], ['tap', 1600, 195, 300]] },
    { name: 'leaving early: stop() keeps what was knocked off', level: 3, events: [['tap', 1000, 195, 300], ['stop', 1300]] },
  ];

  const random = Math.random;
  const timeouts = { setTimeout: globalThis.setTimeout, clearTimeout: globalThis.clearTimeout };
  let timers = [];
  let ids = 0;
  globalThis.setTimeout = (fn, ms = 0) => { timers.push({ id: ++ids, at: now + ms, fn }); return ids; };
  globalThis.clearTimeout = (id) => { timers = timers.filter((x) => x.id !== id); };
  globalThis.innerWidth = screen.width;
  globalThis.innerHeight = screen.height;
  const plainTarget = { closest: () => null };
  const control = { closest: () => ({}) };

  async function run(c, seed) {
    Math.random = seeded(seed);
    frames = [];
    timers = [];
    now = 0;
    page.listeners = {};
    doc.listeners = {};
    document.body.children = [];
    const cardEl = new El('div');
    cardEl.rect = card;
    const stage = new El('div');
    let flared = false;
    const total = shape.count[c.level];
    const field = (c.reduced ? slow : plain).dustOn(cardEl, stage, c.level, {
      drift: c.drift || 0,
      onTap: ({ left }) => {
        flared = true;
        if (left !== Math.round(field.left() * total)) throw new Error('dust.js onTap: its `left` is not what is resting');
      },
    });
    const canvas = document.body.children[0];
    let doneAt = null;
    field.done.then(() => { doneAt = now; });
    const after = [];
    let pending = null;
    const note = (t, what) => {
      after.push([t, what, total ? Math.round(field.left() * total) : 0, flared, null]);
      flared = false;
      pending = what === 'stop' ? null : after[after.length - 1];
    };
    const due = [...c.events];
    const end = Math.max(c.drift || 0, ...c.events.map((e) => e[1]), 0) + 3000;
    let first = true;
    for (let t = 0; t <= end; t += 16) {
      for (;;) {
        const timer = timers.filter((x) => x.at <= t).sort((a, b) => a.at - b.at)[0];
        const e = due[0] && due[0][1] <= t ? due[0] : null;
        if (!timer && !e) break;
        if (timer && (!e || timer.at <= e[1])) {
          timers = timers.filter((x) => x !== timer);
          now = timer.at;
          timer.fn();
          note(timer.at, 'drift');
          continue;
        }
        due.shift();
        now = e[1];
        const [what, , x, y] = e;
        if (what === 'tap' || what === 'tap on a control') stage.dispatch('pointerup', { clientX: x, clientY: y, target: what === 'tap' ? plainTarget : control });
        else if (what === 'key' || what === 'key on a control') doc.dispatch('keydown', { key: x, target: what === 'key' ? plainTarget : control, pointerId: undefined });
        else if (what === 'stop') field.stop();
        note(e[1], what);
      }
      frameAt(t);
      await Promise.resolve();
      if (first && total && canvas.ctx.specks !== total) throw new Error(`dust.js: ${canvas.ctx.specks} specks drawn, COUNT says ${total}`);
      first = false;
      if (pending && !canvas.removed) { pending[4] = canvas.ctx.film === null ? null : round(canvas.ctx.film); pending = null; }
      if (doneAt !== null) break;
    }
    if (doneAt !== null && !canvas.removed) throw new Error('dust.js: done, but its canvas is still there');
    return { after, doneAt, removed: !!canvas.removed };
  }

  try {
    for (const c of cases) {
      const runs = [];
      for (const seed of [1, 2, 3, 4, 5]) runs.push(await run(c, seed));
      const one = JSON.stringify(runs[0]);
      if (runs.some((r) => JSON.stringify(r) !== one)) {
        throw new Error(`dust.json "${c.name}": the seeds disagree (${runs.map((r) => r.doneAt).join(', ')}); the vector would pin chance`);
      }
      out.cases.push({ name: c.name, level: c.level, drift: c.drift || 0, reduced: !!c.reduced, events: c.events, after: runs[0].after, doneAt: runs[0].doneAt });
    }
  } finally {
    Math.random = random;
    Object.assign(globalThis, timeouts);
  }
  return out;
}

// ---------------------------------------------------------------- haze.json and eyes.json (frozen)

// The web dropped the haze and the eyes in 51d7779: the guardian appears by its own light (js/lights), and nothing on
// that screen takes a touch but the seal's hold. These are fx.js haze()'s and opening.js inviteGuardian()'s numbers as
// make-vectors read them at 10ea427, kept as they were while the Swift HazeGrid and EyesModel (and HazeGridTests and
// EyesTests) still read them. Retire them with those, and nothing else needs to change here.
const frozen = 'web 10ea427, the last with it: gone from the web in 51d7779, so no longer read from it';
const haze = {
  frozen,
  about: 'fx.js haze(): the brush, the stamp spacing, the probe grid, the clear threshold, how often it measures.',
  need: 0.55, brushMin: 26, brushShare: 0.1, step: 0.35, columns: 24, rows: 32, clearBelow: 90, measureEvery: 6,
  centre: 0.95, veil: 0.93, blobs: 140, finishDelay: 900,
};
const eyes = {
  frozen,
  about: 'opening.js inviteGuardian(): a touch opens the nearest unopened eye within this many points; the close-up zoom.',
  within: 64, zoom: 2.8,
};

// ---------------------------------------------------------------- write or check

const files = {
  'ring.json': await ringVectors(),
  'hold.json': await holdVectors(),
  'trace.json': traceVectors(),
  'mark.json': await markVectors(),
  'dust.json': await dustVectors(),
  'haze.json': haze,
  'eyes.json': eyes,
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
