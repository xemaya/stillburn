// The walk policy of the back half (stream C: reading, clearing, mark, lamp, keeping), loaded by policy/index.mjs.
// The answers the front's file has no case for, as the web's own listeners and promises see them, at the times
// WalkPolicy+Gestures.swift gives the same answers:
//
//   lamp touch  the clearing's lamp waits for one pointerdown on its `div.orb-hit`: a `hold` of ms 0, so `{"hold": {}}`
//               presses at posted + 600 and the line `hold 50` is written at the press
//   gather      callback's hold on `div.gather` (`{"gather": {}}` on the web's `hold` prompt): one press at
//               posted + 600, held to the end of the hold (press + 16 * ceil(ms / 16)), where the line `gather` is
//               written; the lights are not all home then, so the web waits its 1500 ms more
//   trace       the mark (`canvas.mark`): down at the top of the stroke at posted + 600, then down the stroke a twelfth
//               a frame; lit at the 12th move (posted + 792), where the line `trace` is written
//   keep        the share sheet (`navigator.share`, here a prompt): `{"keep": true}` at posted + 1200 keeps the
//               picture, false is the sheet cancelled (AbortError); the line `keep true` or `keep false`
//   gift        lamp.js giveToLamp: `{"text": "words"}` on the gift box's choose fills the field and gives it at
//               posted + 1500 (`text "words"`); `{"text": null}` is "Not tonight" (`text null`)
//   their star  asking.js theirStar: `{"dates": "yyyy-MM-dd"}` on its choose sets the three selects and reckons at
//               posted + 1500 (`dates yyyy-MM-dd`); "I don't" is `{"choose": "false"}`
//   crisis      help.js crisis(): "I'm safe. Take me back." listens on the button itself, a `clicked` here
//   the sheet   keeping.js gives each button a click listener of its own: the buttons one view makes are one prompt,
//               a `choose` named by keeping.js's views (main, forget, stop, read, help, close, back, no, yes), or a
//               `clicked` where the view has one button (help's Back). A failed erase enables its buttons again,
//               which asks again, as the app's loop does
//   `{"sheet": {"open": "keeping"}}` (a control) taps the corner word when the next prompt is posted, and
//               `{"sheet": {"open": "mark"}}` the lamp's "see the mark again". A prompt that was open under the sheet
//               waits for it, and is answered from the moment the sheet is gone (WalkRunner's deferred prompt)
//
// This file imports nothing from policy/index.mjs, which imports it while it is still being evaluated.

const FRAME_MS = 16;
const fmt = (x) => String(x);
const kindOf = (a) => (a && typeof a === 'object' ? Object.keys(a)[0] : String(a));
const is = (el, tag, cls) => Boolean(el) && el.localName === tag && (el._cls || []).includes(cls);

/** mark.js W, H and SPINE: the mark's own units. */
const MARK_W = 300;
const MARK_H = 470;
const SPINE = { x: 150, top: 26, bottom: 448 };
/** A twelfth of the stroke a frame: 35 units, inside the 70 the trace allows ahead of the light. */
export const TRACE_MOVES = 12;

/** The web's copy (KEEPING), the module walk.mjs loaded before the first page. */
const COPY_URL = new URL('../../../../web/js/copy.js', import.meta.url).href;
let copy = null;
let copyAsked = null;

let ctx = null;
let pending = [];
let flushing = false;
/** The prompt that was open when a sheet step opened a sheet: { p, kind }. */
let deferred = null;

/** Once a walk: the share sheet, the lamp's touch line, the copy. */
function install(c) {
  if (ctx === c) return;
  ctx = c;
  copyAsked ??= import(COPY_URL).then((m) => { copy = m; });
  const press = c.press;
  c.press = (el, type, init) => {
    const p = el && el._backTouch;
    if (type === 'pointerdown' && p && !p.closed) {
      c.log(`hold ${p.presses.map(fmt).join(' ')}`);
      c.close(p);
    }
    return press(el, type, init);
  };
  const nav = globalThis.__walk.env.navigator;
  nav.canShare = () => true;
  nav.share = () => new Promise((resolve, reject) => {
    c.post({ kind: 'keep', resolve, reject });
  });
}

/** The value a keeping.js button stands for in a walk, by its words. */
function keepingValue(label) {
  const K = copy && copy.KEEPING;
  if (!K) return null;
  const names = { forget: K.forget, stop: K.stop, read: K.read, help: K.help, close: K.close, back: K.back, no: K.forgetNo, yes: K.forgetYes };
  for (const [v, words] of Object.entries(names)) if (words === label) return v;
  return null;
}

const labelOf = (b) => b.textContent.trim() || b.getAttribute('aria-label') || '';
const sheetOf = (el) => {
  for (let x = el; x; x = x.parentNode) if (x._cls && x._cls.includes('sheet-in')) return x;
  return null;
};

/** One prompt for the buttons a keeping view made, once the view is on the sheet. */
function sheetPrompt(buttons) {
  const scope = sheetOf(buttons[0]);
  if (buttons.length === 1) return { kind: 'clicked', button: buttons[0], label: labelOf(buttons[0]), scope, sheetButtons: buttons };
  const values = buttons.map((b) => keepingValue(labelOf(b)) ?? labelOf(b));
  return { kind: 'choose', buttons, labels: buttons.map(labelOf), values, scope, sheetButtons: buttons };
}

/** keeping.js turns its buttons off while the server is asked, and on again if it fails: that asks again. */
function watchEnabled(buttons) {
  const desc = (o) => {
    for (let x = Object.getPrototypeOf(o); x; x = Object.getPrototypeOf(x)) {
      const d = Object.getOwnPropertyDescriptor(x, 'disabled');
      if (d) return d;
    }
    return null;
  };
  let again = false;
  for (const b of buttons) {
    const d = desc(b);
    if (!d || !d.set) continue;
    Object.defineProperty(b, 'disabled', {
      configurable: true,
      get() { return d.get.call(this); },
      set(v) {
        const was = d.get.call(this);
        d.set.call(this, v);
        if (!was || v || again) return;
        again = true;
        queueMicrotask(() => {
          again = false;
          if (!buttons.every((x) => !x.disabled && sheetOf(x))) return;
          ctx.post(sheetPrompt(buttons));
        });
      },
    });
  }
}

function flush() {
  flushing = false;
  const mine = pending.filter((b) => sheetOf(b));
  pending = [];
  if (!mine.length) return;
  watchEnabled(mine);
  ctx.post(sheetPrompt(mine));
}

/** The prompt to post when the web listens for `type` on `el` (policy/index.mjs). */
export function listen(el, type, c) {
  install(c);
  if (type === 'pointerdown' && is(el, 'div', 'orb-hit') && el.getAttribute('aria-label') === 'The lamp') {
    const p = { kind: 'hold', el, ms: 0, accumulate: false, presses: [] };
    el._backTouch = p;
    return p;
  }
  if (type === 'click' && is(el, 'button', 'btn')) {
    const list = (el.listeners && el.listeners.click) || [];
    const last = list[list.length - 1];
    // help.js crisis(): its one way back listens on the button itself, once.
    if (last && last.once && copy && labelOf(el) === copy.CRISIS.back) {
      return { kind: 'clicked', button: el, label: labelOf(el), scope: el.parentNode };
    }
    // ui.js choose and clicked listen once; keeping.js's own buttons for as long as the view stands.
    if (last && !last.once) {
      pending.push(el);
      if (!flushing) {
        flushing = true;
        queueMicrotask(flush);
      }
    }
  }
  return null;
}

/** The timed actions for an answer the front's file does not plan (policy/index.mjs). */
export function steps(p, a, c) {
  install(c);
  const kind = kindOf(a);
  const { log, fail } = c;
  const click = (b, what) => {
    if (!b) return fail(`${what}: no button`);
    if (b.disabled) return fail(`${what}: the button "${b.textContent.trim()}" is disabled`);
    b.click();
  };

  if (kind === 'trace' && p.kind === 'trace') {
    const at = (y) => {
      const r = p.el.getBoundingClientRect();
      return { clientX: r.left + (SPINE.x / MARK_W) * r.width, clientY: r.top + (y / MARK_H) * r.height };
    };
    const out = [{ at: p.at + 600, act: () => c.press(p.el, 'pointerdown', at(SPINE.top)) }];
    for (let k = 1; k <= TRACE_MOVES; k++) {
      out.push({ at: p.at + 600 + FRAME_MS * k, act: () => {
        c.press(p.el, 'pointermove', at(SPINE.top + ((SPINE.bottom - SPINE.top) * k) / TRACE_MOVES));
        if (k === TRACE_MOVES) {
          log('trace');
          c.close(p);
        }
      } });
    }
    return out;
  }

  if (kind === 'keep' && p.kind === 'keep') {
    const kept = a.keep !== false;
    return [{ at: p.at + 1200, act: () => {
      log(`keep ${kept}`);
      c.close(p);
      if (kept) p.resolve();
      else p.reject(Object.assign(new Error('The share sheet was cancelled.'), { name: 'AbortError' }));
    } }];
  }

  if (kind === 'gather' && p.kind === 'hold' && is(p.el, 'div', 'gather')) {
    const down = p.at + 600;
    p.presses = [p.ms + 50];
    return [
      { at: down, act: () => c.press(p.el, 'pointerdown') },
      // Before the hold's own last frame (asked for later), so that its `hold` line is not written.
      { at: down + FRAME_MS * Math.ceil(p.ms / FRAME_MS), act: () => {
        log('gather');
        c.close(p);
      } },
      { at: down + p.ms + 50, act: () => c.press(p.el, 'pointerup') },
    ];
  }

  if (kind === 'text' && p.kind === 'choose' && p.scope && p.scope.querySelector('input')) {
    const field = p.scope.querySelector('input');
    const give = p.buttons[p.values.indexOf('true')];
    const skip = p.buttons[p.values.indexOf('false')];
    const s = a.text;
    return [{ at: p.at + 1500, act: () => {
      if (s === null || s === undefined) {
        log('text null');
        return click(skip, 'text null');
      }
      field.value = String(s);
      c.shim.dispatch(field, 'input', {});
      log(`text "${s}"`);
      click(give, 'text');
    } }];
  }

  if (kind === 'dates' && p.kind === 'choose' && p.scope && p.scope.querySelector('div.datebox')) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(a.dates));
    if (!m) throw new Error(`dates ${a.dates}: not yyyy-MM-dd`);
    const [y, mo, d] = m.slice(1).map(Number);
    const box = p.scope.querySelector('div.datebox');
    return [{ at: p.at + 1500, act: () => {
      for (const [cls, v] of [['month', mo], ['day', d], ['year', y]]) {
        const s = box.querySelector(`select.${cls}`);
        if (!s) return fail(`dates: no ${cls} select`);
        s.value = String(v);
        if (s.value !== String(v)) return fail(`dates: ${cls} has no option ${v}`);
        c.shim.dispatch(s, 'change', {});
      }
      log(`dates ${a.dates}`);
      click(p.buttons[p.values.indexOf('true')], 'dates');
    } }];
  }
  return undefined;
}

/** The newest sheet on the page. */
const newestSheet = (shim) => [...shim.document.body.children].reverse().find((x) => is(x, 'div', 'sheet')) || null;

/** A control step (policy/index.mjs): the sheets that open from a walk step. */
export function control(a, p, c) {
  install(c);
  if (kindOf(a) !== 'sheet') return false;
  const open = typeof a.sheet === 'string' ? a.sheet : a.sheet && a.sheet.open;
  const { shim } = c;
  const screen = shim.currentScreen();
  let target = null;
  if (open === 'keeping') target = screen && screen.querySelector('button.corner');
  else if (open === 'mark') {
    target = screen && [...screen.querySelectorAll('button.btn')].find((b) => ((b.listeners && b.listeners.click) || []).some((x) => !x.once));
  }
  if (!target) {
    c.fail(`sheet ${open}: nothing on this screen opens it`);
    return true;
  }
  if (p.kind !== 'parked') {
    deferred = { p, kind: p.kind };
    // walk.mjs answers a parked prompt with nothing: this one waits for the sheet.
    p.kind = 'parked';
  }
  c.clock.setTimeout(async () => {
    target.click();
    // keeping.js draws its sheet at once; mark.js showMark draws its own after `await document.fonts.load(...)`, a few
    // microtasks on, and the clock moves only once they are done.
    let sheet = newestSheet(shim);
    for (let turn = 0; !sheet && turn < 20; turn++) {
      await Promise.resolve();
      sheet = newestSheet(shim);
    }
    if (!sheet) return c.fail(`sheet ${open}: no sheet opened`);
    const remove = sheet.remove.bind(sheet);
    sheet.remove = () => {
      remove();
      if (!deferred) return;
      const { p: q, kind } = deferred;
      deferred = null;
      q.kind = kind;
      if (!q.closed) c.post(q);
    };
  }, 0);
  return true;
}
