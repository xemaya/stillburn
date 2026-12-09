// The clearing: six ways to break it, each a small act done on the spot.
// Burn, seal, untie (it comes loose at its heart), lamp, send-off (like an old guest), call back.

import { h, screen, say, tap, wait, hint, holdHint, hold, vanish, centreOf, FAST } from './ui.js';
import { api } from './api.js';
import { REMEDIES, GUARDIANS } from './copy.js';
import { embers, flare, knot, scattered } from './fx.js';
import { seal } from './glyphs.js';

export async function clearing(remedy, { line, guardian }) {
  const R = REMEDIES[remedy];
  const el = await screen();
  const v = say(el, R.say, { cls: 'voice small' });
  const act = ACTS[remedy];
  await act(el, { line, guardian, ready: v.done, hintText: R.hint });
  api.event('clear', { remedy });
  await vanish(v, 500);
  const after = say(el, R.after);
  await after.done;
  await tap(el);
}

/**
 * Once more, smaller (doc 12 §7): on a later night when it pressed, and the night is not a still one,
 * the same act again with half the hold. It counts as part of the night, not as a new clearing.
 */
export async function clearAgain(remedy, { line, guardian, intro }) {
  const R = REMEDIES[remedy];
  const el = await screen();
  const v = say(el, intro, { cls: 'voice small' });
  await ACTS[remedy](el, { line, guardian, ready: v.done, hintText: R.hint, k: 0.5 });
  await vanish(v, 500);
  await say(el, R.after, { cls: 'voice small' }).done;
  await wait(1200);
}

// k shortens the holds, for the smaller act on a later night.
const ACTS = {
  async burn(el, { line, ready, hintText, k = 1 }) {
    const paper = h('div.paperline', {}, line);
    el.append(paper);
    await ready;
    const hl = holdHint(el, hintText, 1400);
    let lastEmber = 0;
    await hold(paper, {
      ms: 2800 * k,
      accumulate: true,
      onDown: hl.down,
      onUp: hl.up,
      onProgress: (p) => {
        paper.style.setProperty('--burn', p.toFixed(3));
        const now = performance.now();
        if (p > 0 && p < 1 && now - lastEmber > 45) {
          lastEmber = now;
          const r = paper.getBoundingClientRect();
          embers(r.left + 8, r.right - 8, r.bottom - p * r.height, 5);
        }
      },
    });
    hl.clear();
    await wait(900);
    paper.remove();
  },

  async seal(el, { line, guardian, ready, hintText }) {
    const paper = h('div.paperline', { style: { cursor: 'default' } }, line);
    const s = seal(GUARDIANS[guardian].bija);
    const holder = h('div', {}, s);
    el.append(paper, holder);
    await ready;
    const hl = holdHint(el, hintText, 1200);
    await hold(s, { ms: 900, onDown: hl.down, onUp: hl.up, onProgress: (p) => s.setProgress(p) });
    hl.clear();
    const from = centreOf(s);
    const to = centreOf(paper);
    holder.style.transition = 'transform .5s cubic-bezier(.4,0,.2,1)';
    holder.style.transform = `translate(${to.x - from.x}px, ${to.y - from.y}px) scale(.8)`;
    await wait(480);
    s.classList.add('stamped');
    flare(to.x, to.y, { r: 70, color: '#C8372D', ms: 900 });
    await wait(1200);
    paper.style.transition = 'opacity 1s';
    paper.style.opacity = '.35';
  },

  async untie(el, { ready, hintText, k = 1 }) {
    const canvas = h('canvas.knot', { role: 'button', 'aria-label': 'The knot' });
    el.append(canvas);
    await wait(30);
    const tie = knot(canvas);
    await ready;
    const hl = holdHint(el, hintText, 1200);
    await hold(canvas, { ms: 2400 * k, accumulate: true, onDown: hl.down, onUp: hl.up, onProgress: (p) => tie.set(p) });
    hl.clear();
    canvas.style.transition = 'opacity 1.2s';
    canvas.style.opacity = '0';
    await wait(1000);
    canvas.remove();
  },

  async lamp(el, { ready, hintText }) {
    const orb = h('div.orb.out', { style: { '--s': '1.4' } });
    const hit = h('div.orb-hit', { role: 'button', 'aria-label': 'The lamp' }, orb);
    el.append(hit);
    await ready;
    const hl = hint(el, hintText, 1200);
    await new Promise((res) => hit.addEventListener('pointerdown', (e) => { e.preventDefault(); res(); }, { once: true }));
    hl.clear();
    orb.classList.remove('out');
    orb.classList.add('flicker');
    const c = centreOf(hit);
    flare(c.x, c.y, { r: 60 });
    await wait(1400);
  },

  async sendoff(el, { line, ready, hintText }) {
    const paper = h('div.paperline', {}, line);
    el.append(paper);
    await ready;
    const hl = holdHint(el, hintText, 1200);
    await new Promise((resolve) => {
      let y0 = null;
      let done = false;
      const finish = () => {
        if (done) return;
        done = true;
        resolve();
      };
      paper.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        paper.setPointerCapture?.(e.pointerId);
        y0 = e.clientY;
        hl.down();
        if (FAST) finish();
      });
      paper.addEventListener('pointermove', (e) => {
        if (y0 === null || done) return;
        const dy = Math.min(0, e.clientY - y0);
        paper.style.transform = `translateY(${dy}px)`;
        if (dy < -70) finish();
      });
      const up = () => {
        if (y0 !== null && !done) { paper.style.transform = ''; hl.up(); }
        y0 = null;
      };
      paper.addEventListener('pointerup', up);
      paper.addEventListener('pointercancel', up);
    });
    hl.clear();
    paper.style.transform = '';
    paper.classList.add('away');
    await wait(2200);
    paper.remove();
  },

  async callback(el, { ready, hintText, k = 1 }) {
    const core = h('div.orb', { style: { '--s': '.6', transition: 'transform .3s ease' } });
    const hit = h('div.gather', { role: 'button', 'aria-label': 'Call it back' }, core);
    el.append(hit);
    await ready;
    await wait(50);
    const lights = scattered(centreOf(hit));
    const hl = holdHint(el, hintText, 1200);
    const grow = setInterval(() => {
      core.style.setProperty('--s', (0.6 + (2.2 * lights.homeCount()) / lights.total).toFixed(2));
    }, 120);
    const held = hold(hit, {
      ms: 4200 * k,
      accumulate: true,
      onDown: () => { hl.down(); lights.pull(true); },
      onUp: () => { hl.up(); lights.pull(false); },
    });
    if (FAST) lights.pull(true);
    await Promise.race([lights.done, held]);
    hl.clear();
    lights.pull(true);
    await Promise.race([lights.done, wait(1500)]);
    clearInterval(grow);
    core.style.setProperty('--s', '2.8');
    const c = centreOf(hit);
    flare(c.x, c.y, { r: 70 });
    await wait(1200);
  },
};
