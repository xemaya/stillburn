// The walk policy of the web oracle (architecture.md 5.1): when and how each answer is given. WalkPolicy.swift and
// WalkPolicy+Gestures.swift compute the same times: change one, change the other.
//
// An answer is a list of timed actions, planned when the prompt is posted: the gesture's events on the DOM (a press,
// a release, a lifted object, a touched eye), then the one action that ends the prompt. Where the answer line is
// written follows what the Swift stage does with a reply:
//
// - the ui.js primitives (tap, choose, clicked, and dates, text and notice, which are a choose or clicked with a date,
//   a field or the notice beside them) write it before the last dispatch, because the reply settles the prompt first
//   and the script reacts after (`tap` then the hint's `remove`);
// - a gesture whose last event resolves the web's own promise (breath, take, eyes) writes it after that dispatch,
//   because Swift sends the event first and the reply after it;
// - a hold writes it in its onProgress, before the first progress of 1 (walk.mjs), the wipe and the ring when the fx
//   stub ends them (fx-stub.mjs).
//
// Times:
//
//   tap       max(armed, posted + delay + 900)        armed = posted + 350 (ui.js tap)
//   choose    posted + 1200                           clicked, notice: the same
//   text      posted + 1500                           dates: the same. Null on tell is "Not tonight".
//   dust      max(1, level) taps on the card's centre, 600 apart from posted + 900; done 600 after the last (dustDoneAt)
//   hold      first press at posted + 600; presses as given (default one of ms + 50); 500 ms between presses.
//             The hold itself runs on the clock's frames (ui.js hold), so it completes at the frame where the time
//             held reaches ms: press + 16 * ceil(ms / 16) for one long press
//   breath    press at posted + 600, released `ms` later
//   take      a pick every 1200 ms from posted (`first`, if it differs, then `object`); "Take it" 1200 after the last
//   eyes      the eyes in order, at posted + 1200, then 900 apart
//   wipe      down at posted + 600 and a move each frame; the share cleared is k / 40 after k moves, read every 6th
//             move (fx.js samples the haze that often): done at the first read >= need; the stub answers 900 later
//   ring      down at posted + 600; let go at posted + 1000 at the walk's speed (deg/ms)
//   swipe     down at posted + 600, then up 10 px a frame: away at the first move past 70 px (the 8th)

import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const FRAME_MS = 16;
const CONTROL = new Set(['sheet', 'approve', 'phase', 'tick']);

// The back half's gestures (stream C: reading, clearing, mark, lamp, keeping) are planned in policy/back.mjs, loaded
// here when the file exists, so the back never edits this file. Every export is optional:
//
//   steps(p, a, ctx)      the timed actions for an answer this file cannot plan: a prompt kind it has no case for, or an
//                         answer of another kind than the prompt (a fold, such as theirStar's `dates` on a choose).
//                         Undefined leaves the answer to this file, which then fails the walk.
//   listen(el, type, ctx) a prompt ({ kind, ... }) to post when the web listens for `type` on `el` itself. Asked before
//                         the front's own gestures (walk.mjs), so the back can claim an element by its context.
//   control(a, p, ctx)    a control answer (sheet, approve, phase, tick), applied when prompt `p` is posted; true when
//                         applied. The walk fails on a control nothing applies.
//   fx                    stand-ins for fx-stub.mjs effects, by name ({ knot(canvas) {...} }), called with the effect's
//                         own arguments.
//
// `ctx` is the one walk.mjs gives every policy: shim, clock, log, fail, press, and post(p) and close(p) for prompts.
const BACK = new URL('./back.mjs', import.meta.url);
export const back = existsSync(fileURLToPath(BACK)) ? await import(BACK.href) : {};

/** The kind an answer is for: its one key. */
export const kindOf = (a) => (a && typeof a === 'object' ? Object.keys(a)[0] : String(a));

/** Steps the runner applies itself, at the next prompt (5.1). */
export const isControl = (a) => CONTROL.has(kindOf(a));

export class PolicyError extends Error {}

/** Numbers in lines, as JS writes them (Swift: JSNumber.format). */
export const fmt = (x) => String(x);

/** A `choose` answer names the value the script passes to choose() (a JS key such as `love`), or `#<index>`. */
function indexOf(v, p) {
  const count = Math.max(p.values.length, p.buttons.length);
  const m = /^#(\d+)$/.exec(String(v));
  if (m && Number(m[1]) < count) return Number(m[1]);
  const i = p.values.indexOf(String(v));
  if (i >= 0) return i;
  throw new PolicyError(`choose ${v}: offered ${p.values.join(', ')}`);
}

/** A hold's presses: `{}` is one press of ms + 50; `[ms, ...]` or `{presses: [...]}` as given. */
export function pressesOf(a, ms) {
  const h = a.hold;
  if (Array.isArray(h)) return h.map(Number);
  if (h && Array.isArray(h.presses)) return h.presses.map(Number);
  return [ms + 50];
}

/** The ring's speed: `1.2` or `{degPerMs: 1.2}`. */
const speedOf = (a) => (typeof a.ring === 'number' ? a.ring : Number(a.ring?.degPerMs ?? 1.2));

/** The send-off: the paper goes up 10 px a frame, and is away once past 70 px (clearing.js `dy < -70`). */
export const SWIPE_STEP = 10;
export const SWIPE_PAST = 70;
export const swipeMoves = (past) => Math.floor(past / SWIPE_STEP) + 1;

/**
 * The card's dust (home.js, dust.js): max(1, level) taps on the card's centre, the first at posted + 900 and then 600
 * apart (dust.js knocks off a share at each, and all of it at the last); the field is done 600 ms after the last tap.
 * The first tap comes after the hint has shown (home.js puts it up at 1800 ms), so the two never fall at the same
 * moment.
 */
export const dustDoneAt = (p) => p.at + 900 + 600 * Math.max(1, p.level);

/** The wipe's last move: the first sixth move whose share k / 40 reaches `need`. */
export function wipeMoves(need) {
  for (let k = 6; k <= 600; k += 6) if (k / 40 >= need) return k;
  throw new PolicyError(`wipe: need ${need} is never reached`);
}

/**
 * The timed actions that answer prompt `p` with answer `a`. `ctx`: `shim` (the DOM), `clock`, `log`, `fail` (ends the
 * walk with a message), `press(el, type, init)` (a pointer event on an element), and `post(p)` and `close(p)`. Every
 * action is `{at, act}`.
 */
export function steps(p, a, ctx) {
  const kind = kindOf(a);
  if (kind !== p.kind) {
    const folded = back.steps?.(p, a, ctx);
    if (folded) return folded;
    throw new PolicyError(`expected ${kind}, prompt was ${p.kind}`);
  }
  const { shim, log, fail } = ctx;
  const click = (b, what) => {
    if (!b) return fail(`${what}: no button`);
    if (b.disabled) return fail(`${what}: the button "${b.textContent.trim()}" is disabled`);
    b.click();
  };
  switch (p.kind) {
    case 'tap':
      return [{ at: Math.max(p.armAt, p.at + p.delay + 900), act: () => {
        log('tap');
        shim.dispatch(p.parent, 'pointerup', {});
      } }];

    case 'choose': {
      const i = indexOf(a.choose, p);
      return [{ at: p.at + 1200, act: () => {
        log(`choose -> ${p.labels[i]}`);
        click(p.buttons[i], 'choose');
      } }];
    }

    case 'clicked': {
      const v = a.clicked;
      if (typeof v === 'string' && v && v !== p.label) throw new PolicyError(`clicked ${v}: the button is ${p.label}`);
      return [{ at: p.at + 1200, act: () => {
        log(`clicked ${p.label}`);
        click(p.button, 'clicked');
      } }];
    }

    case 'dates': {
      const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(a.dates));
      if (!m) throw new PolicyError(`dates ${a.dates}: not yyyy-MM-dd`);
      const [y, mo, d] = m.slice(1).map(Number);
      return [{ at: p.at + 1500, act: () => {
        const pick = (cls, v) => {
          const s = p.box.querySelector(`select.${cls}`);
          if (!s) return fail(`dates: no ${cls} select`);
          s.value = String(v);
          if (s.value !== String(v)) return fail(`dates: ${cls} has no option ${v}`);
          shim.dispatch(s, 'change', {});
        };
        pick('month', mo);
        pick('day', d);
        pick('year', y);
        log(`dates ${a.dates}`);
        click(p.button, 'dates');
      } }];
    }

    case 'text': {
      const s = a.text;
      return [{ at: p.at + 1500, act: () => {
        if (s === null) {
          // asking.js tell's "Not tonight": the field answered with nothing.
          if (!p.away) return fail('text null: this field has no way back');
          log('text null');
          return click(p.away, 'text');
        }
        // `<invite>` is the server's code, as the tape writes it (the gate).
        p.field.value = s === '<invite>' && ctx.invite ? ctx.invite : String(s);
        shim.dispatch(p.field, 'input', {});
        log(`text "${s}"`);
        click(p.button, 'text');
      } }];
    }

    case 'notice': {
      const { ai = false, health = false } = a.notice || {};
      return [{ at: p.at + 1200, act: () => {
        const ticks = p.scope.querySelectorAll('button.tick');
        if (ticks.length !== 2) return fail(`notice: ${ticks.length} ticks`);
        if (ai) ticks[0].click();
        if (health) ticks[1].click();
        log(`notice ai=${ai} health=${health}`);
        const yes = p.values.indexOf('true');
        const no = p.values.indexOf('false');
        click(p.buttons[ai && health ? yes : no], 'notice');
      } }];
    }

    case 'hold': {
      const presses = pressesOf(a, p.ms);
      p.presses = presses;
      const out = [];
      let t = p.at + 600;
      for (const len of presses) {
        const down = t;
        out.push({ at: down, act: () => { if (!p.closed) ctx.press(p.el, 'pointerdown'); } });
        out.push({ at: down + len, act: () => { if (!p.closed) ctx.press(p.el, 'pointerup'); } });
        t = down + len + 500;
      }
      return out;
    }

    case 'breath': {
      const ms = Number(a.breath?.ms ?? 4200);
      const down = p.at + 600;
      return [
        { at: down, act: () => ctx.press(p.el, 'pointerdown') },
        { at: down + ms, act: () => {
          ctx.press(p.el, 'pointerup');
          log(`breath ${fmt(ms)}`);
        } },
      ];
    }

    case 'take': {
      const { object, first } = a.take || {};
      // opening.js take(): the four objects, in this order.
      const keys = ['lamp', 'key', 'thread', 'paper'];
      const buttons = p.grid.querySelectorAll('button.obj');
      const at = (k) => buttons[keys.indexOf(k)];
      if (!at(object)) throw new PolicyError(`take ${object}: offered ${keys.join(', ')}`);
      const picks = first && first !== object ? [first, object] : [object];
      const out = picks.map((k, i) => ({ at: p.at + 1200 * (i + 1), act: () => click(at(k), `take ${k}`) }));
      out.push({ at: p.at + 1200 * (picks.length + 1), act: () => {
        click(p.keep, 'take');
        log(`take ${object}`);
      } });
      return out;
    }

    case 'eyes': {
      const eyes = p.plate.querySelectorAll('div.eye');
      return eyes.map((e, i) => ({ at: p.at + 1200 + 900 * i, act: () => {
        const r = e.getBoundingClientRect();
        ctx.press(p.plate, 'pointerdown', { clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 });
        if (i === eyes.length - 1) log(`eyes ${eyes.length}`);
      } }));
    }

    case 'wipe': {
      const k = wipeMoves(p.need);
      return [{ at: p.at + 600 + FRAME_MS * k, act: () => p.finish() }];
    }

    case 'dust': {
      // dust.js: max(1, level) taps clear it; each is a tap on the card's centre.
      const taps = Math.max(1, p.level);
      const out = [];
      for (let k = 0; k < taps; k++) out.push({ at: p.at + 900 + 600 * k, act: () => p.tap() });
      out.push({ at: dustDoneAt(p), act: () => p.finish() });
      return out;
    }

    case 'ring': {
      const v = speedOf(a);
      return [{ at: p.at + 1000, act: () => p.release(v) }];
    }

    case 'swipe': {
      // clearing.js sendoff: away once the paper is dragged more than 70 px up.
      const n = swipeMoves(SWIPE_PAST);
      const out = [{ at: p.at + 600, act: () => ctx.press(p.el, 'pointerdown', { clientY: 0 }) }];
      for (let k = 1; k <= n; k++) {
        out.push({ at: p.at + 600 + FRAME_MS * k, act: () => {
          ctx.press(p.el, 'pointermove', { clientY: -SWIPE_STEP * k });
          if (k === n) log('swipe');
        } });
      }
      return out;
    }

    default: {
      const theirs = back.steps?.(p, a, ctx);
      if (theirs) return theirs;
      throw new PolicyError(`no walk policy for ${p.kind} yet`);
    }
  }
}
