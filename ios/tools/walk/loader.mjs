// Module hooks for the walk process (architecture.md 5.3 step 3), registered by walk.mjs with module.register.
//
// - web/js modules of a launch (`?launch=N`, passed on to every relative import, so each launch is a fresh module
//   graph) get the walk's browser bindings in a one-line prologue: document, timers, Date, fetch, ... from
//   globalThis.__walk.env. Node's own globals are never replaced, because Node's fetch reads them (clock.mjs).
// - fx.js is swapped for fx-stub.mjs.
// - ui.js's primitives (hint, vanish, tap, choose, clicked, hold) are wrapped by the walk's ui hooks, inside the
//   module, so its own calls (tap's hint, holdHint's hints) go through them too, and main.js's boot (with its error
//   screen) is the launch's main task.
// - home.js: once tonight's line is said, the main screen is at rest, and the walk is asked there (walk.mjs `home`):
//   a click on its one way on (the ask button, or the lamp row when the lamp is due), or the park when there is none
//   (a lamp lit tonight). The dust's hint goes through the walk too (its line, as ui.js hint writes one), and is not
//   put up at all once she has learned it, since it would never show.
// - dust.js dustOn is the walk's (walk.mjs `dustOn`): thick dust is a prompt, a few specks drift off on their own.
// - server/src, server/test/helpers and the web modules the server imports (no launch) read the walk's Date.
//
// Every rewrite keeps line numbers: prologues are on line 1 and nothing adds a newline.

let roots = null;

export function initialize(data) {
  roots = data;
}

const WEB_GLOBALS = [
  'window', 'document', 'localStorage', 'location', 'history', 'navigator', 'matchMedia', 'requestAnimationFrame',
  'cancelAnimationFrame', 'performance', 'setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'Date', 'fetch',
  'getComputedStyle', 'devicePixelRatio', 'addEventListener', 'removeEventListener', 'Node', 'Blob', 'File',
];

/** Top-level names a module declares or imports, which a prologue must not declare again. */
function declared(src) {
  const names = new Set();
  for (const m of src.matchAll(/import\s*\{([^}]*)\}\s*from/g)) {
    for (const part of m[1].split(',')) {
      const n = part.trim().split(/\s+as\s+/).pop().trim();
      if (n) names.add(n);
    }
  }
  for (const m of src.matchAll(/import\s+(\w+)\s*(?:,|from)/g)) names.add(m[1]);
  for (const m of src.matchAll(/import\s*\*\s*as\s+(\w+)/g)) names.add(m[1]);
  for (const m of src.matchAll(/^(?:export\s+)?(?:async\s+)?function\s*\*?\s*(\w+)/gm)) names.add(m[1]);
  for (const m of src.matchAll(/^(?:export\s+)?(?:const|let|var|class)\s+(\w+)/gm)) names.add(m[1]);
  for (const m of src.matchAll(/^(?:export\s+)?(?:const|let|var)\s*\{([^}]*)\}/gm)) {
    for (const part of m[1].split(',')) {
      const n = part.trim().split(/\s*:\s*/).pop().trim();
      if (n) names.add(n);
    }
  }
  return names;
}

function replaceOnce(src, from, to, file) {
  const i = src.indexOf(from);
  if (i < 0 || src.indexOf(from, i + from.length) >= 0) throw new Error(`walk loader: ${file}: "${from}" must occur once`);
  return src.slice(0, i) + to + src.slice(i + from.length);
}

/** ui.js: each primitive becomes a wrapper of the same name around the original, renamed. */
function hookUi(src) {
  const H = 'globalThis.__walk.ui';
  src = replaceOnce(src, 'export function hint(', `export function hint(...a) { return ${H}.hint(__ui_hint, a); } function __ui_hint(`, 'ui.js');
  src = replaceOnce(src, 'export async function vanish(', `export function vanish(...a) { return ${H}.vanish(__ui_vanish, a); } async function __ui_vanish(`, 'ui.js');
  src = replaceOnce(src, 'export function tap(', `export function tap(...a) { return ${H}.tap(__ui_tap, a); } function __ui_tap(`, 'ui.js');
  src = replaceOnce(src, 'export function choose(', `export function choose(...a) { return ${H}.choose(__ui_choose, a); } function __ui_choose(`, 'ui.js');
  src = replaceOnce(src, 'export const clicked = (btn) =>', `export const clicked = (...a) => ${H}.clicked(__ui_clicked, a); const __ui_clicked = (btn) =>`, 'ui.js');
  src = replaceOnce(src, 'export function hold(', `export function hold(...a) { return ${H}.hold(__ui_hold, a); } function __ui_hold(`, 'ui.js');
  return src;
}

/** home.js: the walk is asked once tonight's line is said; the dust's hint writes its line, unless it never shows. */
function hookHome(src) {
  src = replaceOnce(src, 'await v.done;', 'await v.done; globalThis.__walk.home(ask, lamp?.due ? lampRow : null);', 'home.js');
  src = replaceOnce(src, 'words.append(hl);', 'if (!saved.dustLearned) words.append(hl);', 'home.js');
  src = replaceOnce(src, 'setTimeout(() => hl.classList.add(\'on\'), 1800)',
    '(globalThis.__walk.hintAt(hl, HOME.dustHint, 1800), setTimeout(() => hl.classList.add(\'on\'), 1800))', 'home.js');
  return src;
}

const launchOf = (url) => {
  try { return new URL(url).searchParams.get('launch'); } catch { return null; }
};

export async function resolve(specifier, context, next) {
  const r = await next(specifier, context);
  const launch = context.parentURL ? launchOf(context.parentURL) : null;
  if (!launch || !roots) return r;
  const u = new URL(r.url);
  if (!u.href.startsWith(roots.web)) return r;
  if (u.pathname === new URL(`${roots.web}fx.js`).pathname) {
    return { url: `${roots.stub}?launch=${launch}`, format: 'module', shortCircuit: true };
  }
  if (!u.searchParams.has('launch')) u.searchParams.set('launch', launch);
  return { ...r, url: u.href, format: 'module', shortCircuit: true };
}

export async function load(url, context, next) {
  if (!roots) return next(url, context);
  const plain = url.split('?')[0];
  const web = plain.startsWith(roots.web);
  const server = roots.server.some((s) => plain.startsWith(s));
  if (!web && !server) return next(url, context);
  const r = await next(url, { ...context, format: 'module' });
  let src = typeof r.source === 'string' ? r.source : Buffer.from(r.source).toString('utf8');
  if (web && launchOf(url)) {
    const file = plain.slice(roots.web.length);
    if (file === 'ui.js') src = hookUi(src);
    if (file === 'home.js') src = hookHome(src);
    if (file === 'dust.js') {
      src = replaceOnce(src, 'export function dustOn(', 'export function dustOn(...a) { return globalThis.__walk.dustOn(...a); } function __dust_dustOn(', file);
    }
    // The boot's run, error screen included, is the launch's main task (WalkRunner: host.main).
    if (file === 'main.js') src = replaceOnce(src, 'boot().catch(', 'globalThis.__walk.main(boot()).catch(', file);
    const mine = declared(src);
    const names = WEB_GLOBALS.filter((n) => !mine.has(n));
    src = `const { ${names.join(', ')} } = globalThis.__walk.env;${src}`;
  } else if (!declared(src).has('Date')) {
    src = `const Date = globalThis.__walk.Date;${src}`;
  }
  return { format: 'module', source: src, shortCircuit: true };
}
