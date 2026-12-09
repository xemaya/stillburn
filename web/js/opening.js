// The opening: the door, the warm-up (the hour, the breath, the object) and inviting the guardian
// (the birth night, its appearing, the name, the seal). docs/review-2026-12-08/09-the-opening.md

import { h, screen, say, tap, wait, hint, vanish, clicked, hold, centreOf } from './ui.js';
import { api } from './api.js';
import { civilOf, holidayOf, isFullMoon, moonPhase, chartOf, dayKey, mansionName, MANSION_STARS } from './rules.js';
import {
  arrivalLine, arrivalMeta, BREATH, BREATH_PROMPT, breathOf, TAKE_PROMPT, OBJECTS, hesitationLine, WARM_CLOSE,
  INVITE, GUARDIANS, GATE,
} from './copy.js';
import { seal } from './glyphs.js';
import { appearLight, dissolveToPoint, flare, flowers, preloadLight, ring } from './fx.js';

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

// ---------------------------------------------------------------- the door

export async function gate(code) {
  if (code) {
    try { return await api.session(code); } catch { /* fall through and show the door */ }
  }
  const el = await screen();
  el.append(h('div.meta', {}, 'Stillburn'));
  const v = say(el, GATE.line);
  const input = h('input.code', {
    placeholder: GATE.placeholder, autocomplete: 'off', autocapitalize: 'characters', spellcheck: 'false',
    maxlength: '12', 'aria-label': GATE.placeholder,
  });
  if (code) input.value = code;
  const msg = h('div.note', {}, ' ');
  const btn = h('button.btn', {}, GATE.enter);
  el.append(input, msg, btn);
  await v.done;
  return new Promise((resolve) => {
    const go = async () => {
      btn.disabled = true;
      try {
        resolve(await api.session(input.value));
      } catch (e) {
        msg.textContent = e.status === 429 ? GATE.busy : GATE.wrong;
        btn.disabled = false;
      }
    };
    btn.addEventListener('click', go);
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') go(); });
  });
}

// ---------------------------------------------------------------- beat 1: the hour she came

export async function arrival() {
  const now = new Date();
  const weekday = now.getDay();
  const el = await screen();
  const meta = h('div.meta.fade', {}, arrivalMeta({ date: now, weekday, phase: moonPhase(now) }));
  el.append(meta);
  await wait(700);
  meta.classList.add('on');
  await wait(1200);
  const v = say(el, arrivalLine({ date: now, holiday: holidayOf(civilOf(now)), fullMoon: isFullMoon(now), weekday }));
  await v.done;
  await tap(el);
  api.event('arrive', { hour: now.getHours() });
}

// ---------------------------------------------------------------- beat 2: the breath

export async function breath() {
  const el = await screen();
  const prompt = say(el, BREATH_PROMPT, { cls: 'voice small' });
  const orb = h('div.orb.idle');
  const halo = h('div.halo');
  const hit = h('div.orb-hit', { role: 'button', 'aria-label': 'The light' }, halo, orb);
  el.append(hit);
  await prompt.done;
  const nudge = hint(el, 'Press and hold the light', 5000);

  const ms = await new Promise((resolve) => {
    let t0 = 0;
    let raf = 0;
    const grow = () => {
      const t = (performance.now() - t0) / 1000;
      orb.style.setProperty('--s', (1 + 3.4 * (1 - Math.exp(-t / 3.4))).toFixed(3));
      halo.style.setProperty('--h', (0.18 + 0.82 * (1 - Math.exp(-t / 2.8))).toFixed(3));
      halo.style.setProperty('--ho', Math.min(0.8, t / 2).toFixed(3));
      raf = requestAnimationFrame(grow);
    };
    hit.addEventListener('contextmenu', (e) => e.preventDefault());
    hit.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      hit.setPointerCapture?.(e.pointerId);
      nudge.clear();
      orb.classList.remove('idle');
      prompt.classList.add('dim');
      t0 = performance.now();
      raf = requestAnimationFrame(grow);
    });
    const up = () => {
      if (!t0) return;
      cancelAnimationFrame(raf);
      const held = performance.now() - t0;
      t0 = 0;
      resolve(held);
    };
    hit.addEventListener('pointerup', up);
    hit.addEventListener('pointercancel', up);
  });

  orb.style.transition = 'transform 1.6s cubic-bezier(.2,.8,.2,1)';
  orb.style.setProperty('--s', '1.5');
  halo.style.transition = 'opacity 1.4s ease';
  halo.style.setProperty('--ho', '0');
  await vanish(prompt, 500);
  const b = breathOf(ms);
  api.event('breath', { bucket: b.key });
  const v = say(el, b.line, { before: hit });
  await v.done;
  await tap(el);
  return { ms: Math.round(ms), bucket: b.key };
}

// ---------------------------------------------------------------- beat 3: take one

export async function take() {
  const el = await screen();
  const prompt = say(el, TAKE_PROMPT);
  const grid = h('div.objects.fade');
  const keys = ['lamp', 'key', 'thread', 'paper'];
  const btns = keys.map((k, i) => {
    const b = h('button.obj', { 'aria-label': OBJECTS[k].name, style: { animationDelay: `${-i * 1.7}s` } },
      h('img', { src: `/img/objects/${k}.png`, alt: '', draggable: 'false' }));
    grid.append(b);
    return [b, k];
  });
  const label = h('div.meta', {}, ' ');
  const keep = h('button.btn.fade', {}, 'Take it');
  el.append(grid, label, keep);
  await prompt.done;
  grid.classList.add('on');
  const t0 = performance.now();

  const pick = await new Promise((resolve) => {
    let first = null;
    let firstMs = 0;
    let lifted = null;
    for (const [b, k] of btns) {
      b.addEventListener('click', () => {
        if (!first) { first = k; firstMs = performance.now() - t0; }
        lifted = k;
        for (const [o] of btns) o.classList.toggle('lifted', o === b);
        grid.classList.add('has-lift');
        label.textContent = OBJECTS[k].name;
        keep.classList.add('on');
      });
    }
    keep.addEventListener('click', () => lifted && resolve({ object: lifted, first, ms: Math.round(firstMs), switched: first !== lifted }));
  });

  grid.classList.add('taken');
  await vanish(keep, 300);
  await vanish(prompt, 300);
  label.textContent = ' ';
  api.event('take', { object: pick.object, switched: pick.switched });
  const extra = hesitationLine({ ms: pick.ms, first: pick.first, taken: pick.object });
  const v = say(el, OBJECTS[pick.object].line + (extra ? ` ${extra}` : ''), { cls: 'voice small', stagger: 1300 });
  await v.done;
  await tap(el);
  return pick;
}

export async function warmClose() {
  const el = await screen();
  const v = say(el, WARM_CLOSE, { stagger: 1400 });
  await v.done;
  await tap(el);
}

// ---------------------------------------------------------------- the birth night

export async function birth() {
  const el = await screen();
  const v = say(el, INVITE.birth, { cls: 'voice small' });
  const select = (cls, label, options) => {
    const s = h(`select.${cls}.unset`, { 'aria-label': label });
    s.append(h('option', { value: '', disabled: true, selected: true }, label));
    for (const [value, text] of options) s.append(h('option', { value }, text));
    return s;
  };
  const month = select('month', 'Month', MONTHS.map((m, i) => [i + 1, m]));
  const day = select('day', 'Day', Array.from({ length: 31 }, (_, i) => [i + 1, i + 1]));
  const top = new Date().getFullYear() - 13;
  const year = select('year', 'Year', Array.from({ length: top - 1930 + 1 }, (_, i) => [top - i, top - i]));
  const box = h('div.datebox.fade', {}, month, day, year);
  const note = h('div.note.fade', {}, INVITE.birthNote);
  const give = h('button.btn.fade', { disabled: true }, INVITE.give);
  el.append(box, note, give);
  await v.done;
  for (const x of [box, note, give]) x.classList.add('on');

  const valid = () => {
    const y = +year.value;
    const m = +month.value;
    const d = +day.value;
    if (!y || !m || !d) return null;
    return new Date(Date.UTC(y, m - 1, d)).getUTCMonth() === m - 1 ? { y, m, d } : null;
  };
  for (const s of [month, day, year]) {
    s.addEventListener('change', () => {
      s.classList.toggle('unset', !s.value);
      give.disabled = !valid();
    });
  }
  await clicked(give);
  const date = valid();
  const chart = chartOf(date);
  preloadLight(chart.guardian);
  api.event('birth');

  // The date turns to light and rises into her star on the ring.
  const big = h('div.date-big', {}, `${MONTHS[date.m - 1]} ${date.d} ${date.y}`);
  box.replaceWith(big);
  await Promise.all([vanish(note, 300), vanish(give, 300), vanish(v, 500)]);
  const r = ring({ natal: chart.natal, small: true, labels: false });
  r.rotateTo(chart.natal);
  r.el.classList.add('fade');
  el.insertBefore(r.el, big);
  await wait(80);
  r.el.classList.add('on');
  await wait(1000);
  await dissolveToPoint(big, r.pointOf(chart.natal));
  const p = r.pointOf(chart.natal);
  flare(p.x, p.y, { r: 36 });
  big.remove();
  const label = h('div.fade', {},
    h('div.meta', {}, INVITE.yourStar),
    h('h2.title', {}, mansionName(chart.natal)),
    h('div.note', {}, MANSION_STARS[chart.natal]));
  el.append(label);
  await wait(60);
  label.classList.add('on');
  await wait(1200);
  await tap(el);
  return { birth: dayKey(date), ...chart };
}

// ---------------------------------------------------------------- inviting the guardian

export async function inviteGuardian(chart, warm) {
  const g = GUARDIANS[chart.guardian];
  preloadLight(chart.guardian);
  const el = await screen('plate-screen');
  const slot = h('div.slot');
  const src = `/img/plates/${chart.guardian}.png`;
  const img = h('img', { src, alt: '', draggable: 'false' });
  const inner = h('div.plate-in', {}, h('img.glow', { src, alt: '', 'aria-hidden': 'true' }), img);
  const plate = h('div.plate.unseen', {}, inner);
  el.append(slot, plate);
  await img.decode().catch(() => {});

  // It appears: its light seeps out of the card's own engraving (js/lights), and it is there.
  let line = say(slot, INVITE.waiting, { cls: 'voice small' });
  await line.done;
  await wait(700);
  const r = plate.getBoundingClientRect();
  const [[lx, ly], [rx, ry]] = g.eyes;
  const brow = { x: r.left + (r.width * (lx + rx)) / 200, y: r.top + (r.height * ((ly + ry) / 2 - 2.6)) / 100 };
  api.event('appear');
  const light = appearLight(chart.guardian, brow, r);
  await wait(900);
  plate.classList.add('appearing');
  // The light resolves by the clock; this is only a backstop so the first run can never stall here.
  await Promise.race([light, new Promise((r) => setTimeout(r, 9000))]); // real seconds, not wait(): never cut the light short
  plate.classList.add('awake');
  // Flowers fall once it is there: nothing from outside competes with its own light while it comes.
  const rain = flowers({ avoid: plate });
  await wait(600);

  // Its name, then its first words: who was watching, what it saw, what it is.
  await vanish(line, 400);
  const name = h('div.fade', {}, h('h1.title', {}, g.name), h('div.deva', {}, g.deva));
  slot.append(name);
  rain.avoid(name); // the flowers part around its name and words too, so nothing falls on what is being read
  await wait(60);
  name.classList.add('on');
  await wait(1800);
  plate.classList.add('small');
  await wait(900);
  const saw = (BREATH.find((b) => b.key === warm?.bucket) || BREATH[1]).callback;
  const words = say(el, `${INVITE.watching} ${saw} ${g.own}`, { cls: 'voice small', stagger: 1500 });
  rain.avoid(words);
  await words.done;
  await tap(el);

  // The seal. The flowers were for its appearing; they settle now.
  rain.stop();
  await Promise.all([vanish(plate, 600), vanish(words, 600), vanish(name, 600)]);
  slot.style.minHeight = '0';
  const s = seal(g.bija);
  el.style.justifyContent = 'center';
  line = say(el, INVITE.seal, { cls: 'voice small' });
  el.append(s);
  await line.done;
  const sealHint = hint(el, INVITE.sealHint, 1200);
  await hold(s, { ms: 900, onProgress: (p) => s.setProgress(p) });
  sealHint.clear();
  s.classList.add('stamped');
  const c = centreOf(s);
  flare(c.x, c.y, { r: 70, color: '#C8372D', ms: 900 });
  api.event('seal');
  await wait(1800);
}
