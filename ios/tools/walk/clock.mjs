// The walk's virtual time (architecture.md 5.3 step 1). One clock per walk process: stage time in ms from the first
// launch, a queue of timers and animation frames, and the walk's wall clock (start + stage ms + every advance), which
// the web modules and the server read through `WalkDate`.
//
// Node's fetch (undici) reads the global setTimeout and performance.now, so this clock never replaces them on
// globalThis: loader.mjs gives the web modules (and the server, Date only) their own bindings to it instead.
//
// Frames: requestAnimationFrame calls back 16 ms after it was asked, with the stage time then. Timers and frames due
// at the same ms run in the order they were asked for. WalkPolicy+Gestures.swift computes the same frames.

const RealDate = Date;
export const FRAME_MS = 16;

/** The wall-clock time of `local` ("yyyy-MM-ddTHH:mm:ss") in the process's zone (TZ is set to the walk's zone). */
export function localEpoch(local) {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})$/.exec(local);
  if (!m) throw new Error(`walk start ${local}: not yyyy-MM-ddTHH:mm:ss`);
  const [y, mo, d, h, mi, s] = m.slice(1).map(Number);
  return new RealDate(y, mo - 1, d, h, mi, s).getTime();
}

export class Clock {
  constructor(startEpoch) {
    this.now = 0;
    this.start = startEpoch;
    this.offset = 0;
    this.seq = 0;
    this.queue = new Map();
    const clock = this;
    // new Date() and Date.now() are the walk's; everything else is the real Date.
    this.Date = class WalkDate extends RealDate {
      constructor(...a) {
        if (a.length === 0) super(clock.epoch());
        else super(...a);
      }
      static now() { return clock.epoch(); }
    };
    this.performance = { now: () => clock.now, timeOrigin: startEpoch };
    this.setTimeout = (fn, ms = 0, ...args) => clock.schedule(clock.now + Math.max(0, Number(ms) || 0), () => fn(...args), 'timer');
    this.clearTimeout = (id) => clock.cancel(id);
    this.setInterval = (fn, ms = 0, ...args) => {
      const every = Math.max(0, Number(ms) || 0);
      const id = ++clock.seq;
      const t = { id, kind: 'interval' };
      t.fn = () => {
        t.at = clock.now + every;
        t.order = ++clock.seq;
        clock.queue.set(id, t);
        fn(...args);
      };
      t.at = clock.now + every;
      t.order = id;
      clock.queue.set(id, t);
      return id;
    };
    this.clearInterval = (id) => clock.cancel(id);
    this.requestAnimationFrame = (fn) => clock.schedule(clock.now + FRAME_MS, () => fn(clock.now), 'frame');
    this.cancelAnimationFrame = (id) => clock.cancel(id);
    /** Called with each new timer's delay; the shim uses it to read a hint's delay (ui.js hint). */
    this.onTimer = null;
  }

  /** The walk's wall clock now, in epoch ms. */
  epoch() {
    return Math.round(this.start + this.now + this.offset);
  }

  schedule(at, fn, kind) {
    const id = ++this.seq;
    this.queue.set(id, { id, at, order: id, fn, kind });
    if (kind === 'timer' && this.onTimer) this.onTimer(at - this.now);
    return id;
  }

  cancel(id) {
    if (id && typeof id === 'object' && 'id' in id) id = id.id;
    this.queue.delete(id);
  }

  /** The next callback due, or null. */
  next() {
    let best = null;
    for (const t of this.queue.values()) {
      if (!best || t.at < best.at || (t.at === best.at && t.order < best.order)) best = t;
    }
    return best;
  }

  /** Runs the next callback at its time. False when nothing is queued. */
  step() {
    const t = this.next();
    if (!t) return false;
    this.queue.delete(t.id);
    if (t.at > this.now) this.now = t.at;
    t.fn();
    return true;
  }

  /** Drops every timer and frame (a launch ends: the old page's timers die with it). */
  clear() {
    this.queue.clear();
  }

  /** WalkDayClock.advance: `days` calendar days on in the walk's zone, then, with `at`, to that time of day. */
  advance(days, at) {
    const cur = new RealDate(this.epoch());
    const t = new RealDate(cur.getFullYear(), cur.getMonth(), cur.getDate() + days, cur.getHours(), cur.getMinutes(),
      cur.getSeconds(), cur.getMilliseconds());
    if (at) {
      const [h, m] = at;
      t.setHours(h, m, 0, 0);
    }
    this.offset += t.getTime() - cur.getTime();
  }
}

/** "HH:mm" -> [h, m], or null. */
export function hhmm(s) {
  const m = /^(\d{1,2}):(\d{2})$/.exec(s || '');
  if (!m) return null;
  const h = Number(m[1]);
  const mi = Number(m[2]);
  return h < 24 && mi < 60 ? [h, mi] : null;
}
