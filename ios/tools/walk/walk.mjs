// One walk in the web oracle (architecture.md 5.3): `node walk.mjs <walk.json> <out dir>`, started by run.mjs with TZ
// set to the walk's zone. It runs the real web/js on the shim against the real server, answers each prompt by the
// walk policy, and writes <out>/golden/<id>.txt and <out>/tapes/<id>.json. Exit code 1 on a failed walk, with the
// reason and the last lines on stderr.
//
// Order matters: the lunar shim, the clock and globalThis.__walk exist before the loader hooks are registered, and
// those before any server or web module is imported (their prologues read __walk when they are evaluated).

import { register } from 'node:module';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { Clock, hhmm, localEpoch } from './clock.mjs';
import { createShim, createStorage, PHONE_KEY } from './shim.mjs';
import { installLunarShim } from './lunar-shim.mjs';
import { createNet } from './tape.mjs';
import { back, fmt, isControl, kindOf, steps } from './policy/index.mjs';
import { calendarPath, sourcesHash } from './sources.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = join(HERE, '..', '..', '..');
const [walkPath, outDir] = process.argv.slice(2);
if (!walkPath || !outDir) {
  console.error('usage: node walk.mjs <walk.json> <out dir>');
  process.exit(2);
}
const walk = JSON.parse(readFileSync(walkPath, 'utf8'));
if (process.env.TZ !== walk.zone) {
  console.error(`walk ${walk.id}: TZ is ${process.env.TZ}, the walk says ${walk.zone} (run it through run.mjs)`);
  process.exit(2);
}
if (walk.oracle !== 'web') {
  console.error(`walk ${walk.id}: oracle ${walk.oracle}, not web`);
  process.exit(2);
}

// ---------------------------------------------------------------- time, the transcript, the lunar shim

installLunarShim(calendarPath(REPO));

const clock = new Clock(localEpoch(walk.start));
const lines = [];
const log = (text) => lines.push({ t: clock.now, text });
let failure = null;
const fail = (why) => {
  if (!failure) failure = why;
};
const reduced = walk.pace === 'reduced';
const SPEED = reduced ? 0.5 : 1;

const W = {
  Date: clock.Date,
  clock,
  reduced,
  gestures: {},
  knots: new Map(),
  flags: {},
  fx: (text) => log(`fx ${text}`),
  // policy/back.mjs, for its stand-ins of fx-stub.mjs effects.
  back,
};
globalThis.__walk = W;

const webDir = join(REPO, 'web', 'js');
const webURL = `${pathToFileURL(webDir).href}/`;
register(pathToFileURL(join(HERE, 'loader.mjs')).href, {
  data: {
    web: webURL,
    stub: pathToFileURL(join(HERE, 'fx-stub.mjs')).href,
    server: [`${pathToFileURL(join(REPO, 'server', 'src')).href}/`, `${pathToFileURL(join(REPO, 'server', 'test', 'helpers')).href}/`],
  },
});

// ---------------------------------------------------------------- the server and the network

const { startServer } = await import('./server.mjs');
const server = await startServer(REPO, walk.server);
const net = createNet({ base: server.base, invite: server.invite, log, clock, faults: (walk.faults || []).map((f) => ({ ...f })) });
const { AI_NOTICE } = await import(`${webURL}copy.js`);

// ---------------------------------------------------------------- the page

const shim = createShim({ log, noticeVersion: AI_NOTICE.version });
const phone = new Map();
if (walk.phone && walk.phone !== 'fresh') phone.set(PHONE_KEY, JSON.stringify(walk.phone));
const localStorage = createStorage(phone, log);
let reloadAsked = false;
const location = {
  pathname: '/',
  search: '',
  hash: '',
  get href() { return `http://127.0.0.1${this.pathname}${this.search}`; },
  get origin() { return 'http://127.0.0.1'; },
  replace() { reloadAsked = true; },
  reload() { reloadAsked = true; },
  assign() { reloadAsked = true; },
};
const history = {
  replaceState(_s, _t, url) {
    const u = new URL(String(url), 'http://127.0.0.1');
    location.pathname = u.pathname;
    location.search = u.search;
  },
  pushState(s, t, url) { history.replaceState(s, t, url); },
};
const navigator = { languages: walk.languages || [], language: (walk.languages || [])[0] || '', userAgent: 'walk' };
// where.js reads globalThis.navigator: the walk's languages, not Node's.
Object.defineProperty(globalThis, 'navigator', { value: navigator, configurable: true, writable: true });
const env = {
  document: shim.document,
  localStorage,
  location,
  history,
  navigator,
  matchMedia: (q) => ({
    matches: /prefers-reduced-motion:\s*reduce/.test(q) ? reduced : false, media: q,
    addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {},
  }),
  requestAnimationFrame: clock.requestAnimationFrame,
  cancelAnimationFrame: clock.cancelAnimationFrame,
  performance: clock.performance,
  setTimeout: clock.setTimeout,
  clearTimeout: clock.clearTimeout,
  setInterval: clock.setInterval,
  clearInterval: clock.clearInterval,
  Date: clock.Date,
  fetch: net.fetch,
  getComputedStyle: (el) => el.style,
  devicePixelRatio: 1,
  addEventListener: (type, fn) => { (shim.windowListeners[type] ||= []).push(fn); },
  removeEventListener: (type, fn) => {
    const l = shim.windowListeners[type];
    if (l) shim.windowListeners[type] = l.filter((x) => x !== fn);
  },
  Node: shim.Node,
  Blob,
  File,
  innerWidth: 402,
  innerHeight: 874,
  scrollTo() {},
};
env.window = env;
W.env = env;
W.shim = shim;

// ---------------------------------------------------------------- prompts

let answers = [];
let posted = 0;
let stopAt = null;
let parked = false;
let main = null;
const open = new Set();
let inHold = false;
const ctx = {
  shim,
  clock,
  log,
  fail,
  press: (el, type, init = {}) => shim.dispatch(el, type, { pointerId: 1, ...init }),
  // The server's invite code, which a walk's text answer names `<invite>` (the gate).
  invite: server.invite,
  post: (p) => post(p),
  close: (p) => close(p),
};
W.ctx = ctx;

const close = (p) => {
  p.closed = true;
  open.delete(p);
};

/** WalkRunner.plan: count it, apply control steps, then take the next answer and plan it by the policy. */
function post(p) {
  p.at = clock.now;
  posted += 1;
  open.add(p);
  if (stopAt != null && posted >= stopAt) return p;
  while (answers.length && isControl(answers[0])) {
    const c = answers.shift();
    if (back.control?.(c, p, ctx)) continue;
    fail(`control step ${kindOf(c)} is not ported to the oracle yet`);
    return p;
  }
  if (p.kind === 'parked' || !answers.length) return p;
  const a = answers.shift();
  let planned;
  try {
    planned = steps(p, a, ctx);
  } catch (e) {
    fail(e.message);
    return p;
  }
  for (const s of planned) {
    clock.schedule(Math.max(s.at, clock.now), () => {
      if (!failure) s.act();
    }, 'timer');
  }
  return p;
}

/** The value a walk names a choice by: a string as is, a number or boolean as JS writes it; others only by #index. */
const walkName = (v) => (typeof v === 'string' ? v : typeof v === 'number' || typeof v === 'boolean' ? String(v) : `#?${typeof v}`);
const labelOf = (b) => b.textContent.trim() || b.getAttribute('aria-label') || '';
const is = (el, tag, cls) => el.localName === tag && el._cls.includes(cls);

/** The screen or sheet a control is on (where a date, a field or the notice beside it is looked for). */
function scopeOf(el) {
  for (let x = el; x; x = x.parentNode) {
    if (shim.isScreen(x) || (x._cls && x._cls.includes('sheet-in'))) return x;
  }
  return shim.currentScreen() || shim.document.body;
}

W.ui = {
  hint(orig, args) {
    const [, text, delay = 2200] = args;
    const el = orig(...args);
    shim.hintLine(el, text, fmt(clock.now + delay * SPEED));
    return el;
  },
  vanish(orig, args) {
    const [el, ms = 600] = args;
    if (el) shim.vanishing(el, ms);
    return orig(...args);
  },
  tap(orig, args) {
    const [parent, opts = {}] = args;
    const at = clock.now;
    const done = orig(...args);
    post({ kind: 'tap', parent, armAt: at + 350, delay: (opts.delay ?? 2400) * SPEED });
    return done;
  },
  choose(orig, args) {
    const [pairs] = args;
    const done = orig(...args);
    const buttons = pairs.map(([b]) => b);
    const scope = scopeOf(buttons[0]);
    // asking.js tell: her words and "Give it", or "Not tonight" (51d7779). It is the field's prompt, as in Swift
    // (Ask.field), whose answer with nothing is the way back.
    const field = scope.querySelector('textarea.tell');
    if (field && pairs.length === 2 && pairs[0][1] === true && pairs[1][1] === false) {
      post({ kind: 'text', button: buttons[0], away: buttons[1], field, scope });
      return done;
    }
    const kind = scope.querySelector('div.notice-body') ? 'notice' : 'choose';
    post({ kind, buttons, labels: buttons.map(labelOf), values: pairs.map(([, v]) => walkName(v)), scope });
    return done;
  },
  clicked(orig, args) {
    const [button] = args;
    const done = orig(...args);
    const scope = scopeOf(button);
    const box = scope.querySelector('div.datebox');
    const field = scope.querySelector('textarea.tell') || scope.querySelector('input');
    if (box) post({ kind: 'dates', button, box, scope });
    else if (field) post({ kind: 'text', button, field, scope });
    else post({ kind: 'clicked', button, label: labelOf(button), scope });
    return done;
  },
  hold(orig, args) {
    const [el, opts = {}] = args;
    const p = { kind: 'hold', el, ms: opts.ms ?? 800, accumulate: Boolean(opts.accumulate), presses: [] };
    const theirs = opts.onProgress || (() => {});
    const onProgress = (v) => {
      if (v >= 1 && !p.closed) {
        log(`hold ${p.presses.map(fmt).join(' ')}`);
        close(p);
      }
      theirs(v);
    };
    inHold = true;
    let done;
    try {
      done = orig(el, { ...opts, onProgress });
    } finally {
      inHold = false;
    }
    post(p);
    return done;
  },
};

// The gestures the web listens for itself (opening.js, clearing.js, mark.js), help.js crisis()'s way back and the gate's
// door (opening.js gate): a prompt when the listener goes on. policy/back.mjs is asked first, so the back half can claim
// an element by its context. The gate listens once and asks again by enabling its button after a refused code, which
// is when the Swift gate asks again: each time it is enabled, its prompt is posted again.
shim.hooks.listener.push((el, type) => {
  if (inHold) return;
  const claimed = back.listen?.(el, type, ctx);
  if (claimed) post(claimed);
  else if (type === 'pointerdown' && is(el, 'div', 'orb-hit')) post({ kind: 'breath', el });
  else if (type === 'click' && is(el, 'button', 'obj')) {
    const grid = el.parentNode;
    if (grid._asked) return;
    grid._asked = true;
    const after = grid.parentNode.children.slice(grid.parentNode.children.indexOf(grid) + 1);
    post({ kind: 'take', grid, keep: after.find((b) => is(b, 'button', 'btn')) });
  } else if (type === 'pointerdown' && is(el, 'div', 'plate')) post({ kind: 'eyes', plate: el });
  else if (type === 'pointerdown' && is(el, 'canvas', 'mark')) post({ kind: 'trace', el });
  else if (type === 'pointerdown' && is(el, 'div', 'paperline')) post({ kind: 'swipe', el });
  else if (type === 'click' && is(el, 'button', 'btn') && el.parentNode && shim.isScreen(el.parentNode)
    && el.parentNode._cls.includes('help')) post({ kind: 'clicked', button: el, label: labelOf(el), scope: el.parentNode });
  else if (type === 'click' && is(el, 'button', 'btn') && el.parentNode?.querySelector('input.code')) gateDoor(el);
});

/** opening.js gate: her code, typed and entered; asked again each time the door's button is enabled again. */
function gateDoor(button) {
  const scope = button.parentNode;
  const field = scope.querySelector('input.code');
  const ask = () => post({ kind: 'text', button, field, scope });
  const proto = Object.getPrototypeOf(button);
  const { get, set } = Object.getOwnPropertyDescriptor(proto, 'disabled')
    || Object.getOwnPropertyDescriptor(Object.getPrototypeOf(proto), 'disabled');
  Object.defineProperty(button, 'disabled', {
    configurable: true,
    get() { return get.call(this); },
    set(v) {
      const was = get.call(this);
      set.call(this, v);
      if (was && !v && !failure) ask();
    },
  });
  ask();
}

// fx-stub.mjs: the haze and the ring are prompts.
W.prompt = (kind, data, make) => {
  const p = { kind, ...data };
  const done = make(p);
  post(p);
  return done;
};
W.answered = (p, v) => {
  if (p.kind === 'wipe') log('wipe');
  if (p.kind === 'ring') log(`ring ${fmt(v)}`);
  close(p);
};
// The park: the main screen with nothing to pick (a lamp lit tonight), where home.js waits on a choice that never
// comes.
W.park = () => {
  log('park');
  parked = true;
  post({ kind: 'parked' });
  return new Promise(() => {});
};
// home.js, once tonight's line is said (loader.mjs): a click on its one way on, or the park.
W.home = (ask, row) => {
  const button = ask || row;
  if (!button) return W.park();
  post({ kind: 'clicked', button, label: labelOf(button), scope: scopeOf(button) });
  return null;
};
// home.js the dust's hint: its line now, with the time it shows (ui.js hint writes the same).
W.hintAt = (el, text, ms) => shim.hintLine(el, text, fmt(clock.now + ms));
/**
 * dust.js dustOn. Thick dust (no drift) is a `dust` prompt: the policy taps the card's centre (each tap is dust.js's
 * onTap there, the script's flare), and the field is done when the prompt is answered. A few specks (drift) fall by
 * themselves `drift` ms later, with no prompt. left() is 1 until it has fallen, 0 after; stop() ends it unanswered.
 */
W.dustOn = (card, _surface, level, { drift = 0, onTap = null } = {}) => {
  let resolveDone;
  const done = new Promise((r) => { resolveDone = r; });
  let fallen = false;
  let stopped = false;
  let timer = 0;
  const p = drift ? null : { kind: 'dust', card, level };
  const fall = () => {
    if (fallen || stopped) return;
    fallen = true;
    if (p) {
      log('dust');
      close(p);
    }
    resolveDone();
  };
  if (p) {
    p.tap = () => {
      if (fallen || stopped || !onTap) return;
      const r = card.getBoundingClientRect();
      onTap({ x: r.left + r.width / 2, y: r.top + r.height / 2 });
    };
    p.finish = fall;
    post(p);
  } else {
    timer = clock.setTimeout(fall, drift);
  }
  return {
    done,
    stop: () => {
      stopped = true;
      clock.clearTimeout(timer);
      if (p && !p.closed) close(p);
    },
    left: () => (fallen ? 0 : 1),
  };
};
// main.js: `boot().catch(...)`, the launch's main task.
W.main = (p) => ({
  catch(handler) {
    const run = { done: false, error: null };
    main = run;
    const chained = p.catch((e) => {
      run.error = e;
      return handler(e);
    });
    chained.then(() => { run.done = true; }, (e) => { run.done = true; run.error = run.error || e; });
    return chained;
  },
});

// ---------------------------------------------------------------- launches

let graph = 0;
const turn = () => new Promise((r) => setImmediate(r));
/** Real I/O and every microtask finished: two quiet turns with nothing in flight. */
async function settle() {
  let quiet = 0;
  while (quiet < 2) {
    await turn();
    quiet = net.inflight === 0 ? quiet + 1 : 0;
  }
}

async function bootPage() {
  graph += 1;
  main = null;
  await import(`${webURL}main.js?launch=${graph}`);
}

/** The app killed (WalkRunner.kill): timers, prompts and the page go, without a line. */
function kill() {
  clock.clear();
  for (const p of [...open]) close(p);
  parked = false;
  shim.reset();
}

/** 5.2 step 3: wake the next timer only when everything is quiet. */
async function loop() {
  for (;;) {
    await settle();
    if (failure) return { outcome: 'failed', why: failure };
    if (stopAt != null && posted >= stopAt) return { outcome: 'finished' };
    if (reloadAsked) {
      // location.replace / reload (R6): the launch goes on, in a fresh page.
      reloadAsked = false;
      kill();
      log('relaunch');
      await bootPage();
      continue;
    }
    if (main && main.done) {
      // An answer the server gave (a status) or a network the walk took away (an offline fault) is the boot's to
      // meet, on its error screen; anything else thrown is the oracle's failure, never a screen to compare.
      if (main.error && !main.error.status && !main.error.walkOffline) {
        return { outcome: 'failed', why: `the boot threw: ${main.error && main.error.stack ? main.error.stack : main.error}` };
      }
      return { outcome: 'finished' };
    }
    if (!clock.next()) {
      if (parked && !answers.length) return { outcome: 'parked' };
      const kinds = [...open].map((p) => p.kind).join(', ') || 'nothing open';
      return { outcome: 'stuck', why: `quiet; open prompts: ${kinds}${answers.length ? `; next answer ${kindOf(answers[0])}` : '; no answers left'}` };
    }
    clock.step();
  }
}

const expected = (o, until) => (o.outcome === 'parked' && until === 'park') || (o.outcome === 'finished' && (until === 'end' || until.startsWith('prompt:')));

let result = { outcome: 'finished' };
for (const [i, l] of walk.launches.entries()) {
  answers = [...(l.answers || [])];
  posted = 0;
  stopAt = null;
  if (l.until.startsWith('prompt:')) {
    stopAt = Number(l.until.slice('prompt:'.length));
    if (!(stopAt > 0)) { result = { outcome: 'failed', why: `until ${l.until}` }; break; }
  }
  if (i === 0) {
    if (walk.server.session !== 'open') location.search = `?i=${server.invite}`;
  } else {
    kill();
    if (l.advance) {
      const at = l.advance.at ? hhmm(l.advance.at) : null;
      if (l.advance.at && !at) { result = { outcome: 'failed', why: `advance at ${l.advance.at}: not HH:mm` }; break; }
      clock.advance(l.advance.days || 0, at);
    }
    // `cleared`: the page's storage is gone (iOS clears it after a week unused), its cookie, the session, is not.
    // Silent, as WalkRunner's (the app's file and outbox gone with a reinstall, the Keychain's token kept).
    if (l.cleared) phone.delete(PHONE_KEY);
    log('relaunch');
  }
  await bootPage();
  result = await loop();
  if (!expected(result, l.until)) {
    if (result.outcome === 'parked') result = { outcome: 'failed', why: `parked, the walk said until ${l.until}` };
    else if (result.outcome === 'finished') result = { outcome: 'failed', why: `the run ended, the walk said until ${l.until}` };
    break;
  }
}

// ---------------------------------------------------------------- output

/** Transcript.render: `%7.0f  text`, ids and signed transactions numbered by first appearance. */
function render() {
  const ids = new Map();
  const jws = new Map();
  const UUID = /[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/g;
  const ACCT = /("appAccountToken"\s*:\s*")[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"/g;
  const JWS = /eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g;
  return lines.map(({ t, text }) => {
    let s = text.replace(ACCT, '$1<acct>"');
    s = s.replace(JWS, (m) => {
      if (!jws.has(m)) jws.set(m, jws.size + 1);
      return `<jws:${jws.get(m)}>`;
    });
    s = s.replace(UUID, (m) => {
      const k = m.toLowerCase();
      if (!ids.has(k)) ids.set(k, ids.size + 1);
      return `<id:${ids.get(k)}>`;
    });
    return `${String(Math.floor(t + 0.5)).padStart(7)}  ${s}\n`;
  }).join('');
}

const text = render();
if (result.outcome === 'failed' || result.outcome === 'stuck') {
  console.error(`walk ${walk.id}: ${result.outcome}: ${result.why}`);
  console.error(text.split('\n').slice(-60).join('\n'));
  await server.close();
  process.exit(1);
}
mkdirSync(join(outDir, 'golden'), { recursive: true });
mkdirSync(join(outDir, 'tapes'), { recursive: true });
writeFileSync(join(outDir, 'golden', `${walk.id}.txt`), text);
const tape = net.tape({ id: walk.id, sources: sourcesHash(REPO, walkPath), server: walk.server });
writeFileSync(join(outDir, 'tapes', `${walk.id}.json`), `${JSON.stringify(tape, null, 2)}\n`);
await server.close();
process.exit(0);
