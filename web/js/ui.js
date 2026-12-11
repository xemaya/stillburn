// Small DOM helpers: screens, lines that fade in by sentence, taps, holds.

import { reduceMotion, settleFlowers } from './fx.js';

const params = new URLSearchParams(location.search);
/** ?fast speeds everything up and makes holds a tap; for walking the flow while building it. */
export const FAST = params.has('fast');
const SPEED = FAST ? 0.12 : reduceMotion ? 0.5 : 1;
export const wait = (ms) => new Promise((r) => setTimeout(r, ms * SPEED));

export function h(tag, attrs = {}, ...children) {
  const [name, ...classes] = tag.split('.');
  const el = document.createElement(name || 'div');
  if (classes.length) el.className = classes.join(' ');
  for (const [k, v] of Object.entries(attrs || {})) {
    if (v == null || v === false) continue;
    if (k === 'style') {
      for (const [p, val] of Object.entries(v)) {
        if (p.startsWith('--')) el.style.setProperty(p, val);
        else el.style[p] = val;
      }
    }
    else if (k === 'text') el.textContent = v;
    else if (k === 'svg') el.innerHTML = v; // only our own fixed SVG strings
    else if (k.startsWith('on') && typeof v === 'function') el.addEventListener(k.slice(2), v);
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const c of children.flat()) {
    if (c == null || c === false) continue;
    el.append(c instanceof Node ? c : document.createTextNode(String(c)));
  }
  return el;
}

let current = null;

/** Fade the old screen out, the new one in. */
export async function screen(...classes) {
  const next = h(['section', 'screen', ...classes].join('.'));
  if (current) {
    settleFlowers();
    current.classList.remove('in');
    await wait(560);
    current.remove();
  }
  document.getElementById('stage').append(next);
  next.getBoundingClientRect();
  next.classList.add('in');
  current = next;
  return next;
}

const sentences = (t) => (t.match(/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g) || [t]).map((s) => s.trim()).filter(Boolean);

/** A line that comes in sentence by sentence. `el.done` resolves when it has all arrived. */
export function say(parent, text, { cls = 'voice', stagger = 1000, before = null } = {}) {
  const el = h(`p.${cls.split(' ').join('.')}`);
  const spans = sentences(text).map((s) => h('span.s', {}, `${s} `));
  el.append(...spans);
  if (before) parent.insertBefore(el, before);
  else parent.append(el);
  el.done = (async () => {
    await wait(60);
    for (const [i, sp] of spans.entries()) {
      if (i) await wait(stagger);
      sp.classList.add('on');
    }
    await wait(800);
  })();
  return el;
}

/** Fade an element out and remove it. */
export async function vanish(el, ms = 600) {
  if (!el) return;
  el.style.transition = `opacity ${ms}ms ease`;
  el.style.opacity = '0';
  await wait(ms);
  el.remove();
}

/** A quiet instruction at the foot of the screen, shown after a pause. */
export function hint(parent, text, delay = 2200) {
  const el = h('div.hint', {}, text);
  parent.append(el);
  const t = setTimeout(() => el.classList.add('on'), delay * SPEED);
  el.clear = () => { clearTimeout(t); el.remove(); };
  return el;
}

/**
 * The instruction under a hold: gone while she holds, back if she lets go before it is done.
 * Pass `down` and `up` to hold() as onDown and onUp; call `clear` once the hold is done.
 */
export function holdHint(parent, text, delay) {
  let hl = hint(parent, text, delay);
  return {
    down: () => hl.clear(),
    up: () => { hl.clear(); hl = hint(parent, text, 1400); },
    clear: () => hl.clear(),
  };
}

/** Wait for a tap anywhere on the screen that isn't a control. */
export function tap(parent, { text = 'Tap to go on', delay = 2400 } = {}) {
  return new Promise((resolve) => {
    const hl = hint(parent, text, delay);
    const onUp = (e) => {
      if (e.target.closest('button, a, input, textarea, select')) return;
      parent.removeEventListener('pointerup', onUp);
      hl.clear();
      resolve();
    };
    setTimeout(() => parent.addEventListener('pointerup', onUp), 350);
  });
}

/** Resolve with the value of whichever button is pressed. */
export function choose(buttons) {
  return new Promise((resolve) => {
    for (const [btn, value] of buttons) btn.addEventListener('click', () => resolve(value), { once: true });
  });
}

export const clicked = (btn) => new Promise((r) => btn.addEventListener('click', () => r(), { once: true }));

/**
 * Press and hold. Resolves once held for `ms` in all. With `accumulate`, letting go keeps the
 * progress (for burning); otherwise it starts again.
 */
export function hold(el, { ms = 800, accumulate = false, onProgress = () => {}, onDown = () => {}, onUp = () => {} } = {}) {
  return new Promise((resolve) => {
    let held = 0;
    let last = 0;
    let down = false;
    let raf = 0;
    let done = false;
    el.addEventListener('contextmenu', (e) => e.preventDefault());
    const finish = () => {
      removeEventListener('blur', stop);
      done = true;
      down = false;
      cancelAnimationFrame(raf);
      el.removeEventListener('pointerdown', start);
      onProgress(1);
      resolve();
    };
    const tick = (t) => {
      if (!down || done) return;
      held += t - last;
      last = t;
      const p = Math.min(1, held / ms);
      onProgress(p);
      if (p >= 1) return finish();
      raf = requestAnimationFrame(tick);
    };
    const start = (e) => {
      if (done) return;
      e.preventDefault();
      if (e.pointerId != null) el.setPointerCapture?.(e.pointerId);
      onDown();
      if (FAST) return finish();
      down = true;
      last = performance.now();
      raf = requestAnimationFrame(tick);
    };
    const stop = () => {
      if (!down || done) return;
      down = false;
      cancelAnimationFrame(raf);
      onUp();
      if (!accumulate) { held = 0; onProgress(0); }
    };
    el.addEventListener('pointerdown', start);
    el.addEventListener('pointerup', stop);
    el.addEventListener('pointercancel', stop);
    el.addEventListener('lostpointercapture', stop);
    // Space or Enter held down works the same, for keyboards and switch control.
    if (!el.hasAttribute('tabindex')) el.setAttribute('tabindex', '0');
    const isKey = (e) => e.key === ' ' || e.key === 'Enter';
    el.addEventListener('keydown', (e) => { if (isKey(e) && !e.repeat) { e.preventDefault(); start(e); } });
    el.addEventListener('keyup', (e) => { if (isKey(e)) stop(); });
    // A key held while focus or the window goes elsewhere never sends its keyup: count that as letting go.
    el.addEventListener('blur', stop);
    addEventListener('blur', stop);
  });
}

/** Where the centre of an element is on screen. */
export function centreOf(el) {
  const r = el.getBoundingClientRect();
  return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
}
