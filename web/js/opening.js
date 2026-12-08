// The opening: the door, the warm-up (the hour, the breath, the object) and inviting the guardian
// (the birth night, the haze, the eyes, the name, the seal). docs/review-2026-12-08/09-the-opening.md

import { h, screen, say, tap, wait, hint, vanish, clicked, hold, centreOf } from './ui.js';
import { api } from './api.js';
import { civilOf, holidayOf, isFullMoon, moonPhase, chartOf, dayKey, mansionName, MANSION_STARS } from './rules.js';
import {
  arrivalLine, arrivalMeta, BREATH, BREATH_PROMPT, breathOf, TAKE_PROMPT, OBJECTS, hesitationLine, WARM_CLOSE,
  INVITE, GUARDIANS, GATE,
} from './copy.js';
import { OBJECT_SVG, seal } from './glyphs.js';
import { dissolveToPoint, flare, haze, ring } from './fx.js';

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
    const b = h('button.obj', { 'aria-label': OBJECTS[k].name, svg: OBJECT_SVG[k], style: { animationDelay: `${-i * 1.7}s` } });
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
  const el = await screen('plate-screen');
  const slot = h('div.slot');
  const img = h('img', { src: `/assets/plates/${chart.guardian}.jpg`, alt: '', draggable: 'false' });
  const inner = h('div.plate-in', {}, img);
  const plate = h('div.plate', {}, inner);
  const cover = h('canvas.haze', { 'aria-label': 'Haze' });
  plate.append(cover);
  el.append(slot, plate);
  await img.decode().catch(() => {});

  // Wipe away the haze.
  let line = say(slot, INVITE.wipe, { cls: 'voice small' });
  await line.done;
  const wipeHint = hint(el, INVITE.wipeHint, 1600);
  await haze(cover, 0.55);
  wipeHint.clear();
  cover.remove();
  api.event('wipe');

  // Open its eyes. First move in on the face, so the eyes are big enough to touch on a phone.
  await vanish(line, 400);
  const face = { x: (g.eyes[0][0] + g.eyes[1][0]) / 2, y: (g.eyes[0][1] + g.eyes[1][1]) / 2 };
  const zoom = 2.8;
  inner.style.transformOrigin = `${face.x}% ${face.y}%`;
  plate.style.setProperty('--zoom', zoom);
  plate.classList.add('closeup');
  line = say(slot, INVITE.eyes, { cls: 'voice small' });
  await Promise.all([line.done, wait(1500)]);
  const eyeHint = hint(el, INVITE.eyesHint, 1400);
  // Where each eye sits once the image is scaled about the face.
  const eyes = g.eyes.map(([x, y]) => {
    const left = face.x + (x - face.x) * zoom;
    const top = face.y + (y - face.y) * zoom;
    const e = h('div.eye', { role: 'button', 'aria-label': 'Eye', style: { left: `${left}%`, top: `${top}%` } }, h('i'));
    plate.append(e);
    return e;
  });
  await new Promise((resolve) => {
    const open = (e) => {
      if (!e || e.classList.contains('done')) return;
      e.classList.add('done');
      const c = centreOf(e);
      flare(c.x, c.y, { r: 18, color: '#FF8E7E', ms: 800 });
      if (eyes.every((x) => x.classList.contains('done'))) {
        plate.removeEventListener('pointerdown', down);
        resolve();
      }
    };
    // A touch opens whichever unopened eye is nearest, so the two never compete for one finger.
    const down = (ev) => {
      ev.preventDefault();
      let best = null;
      let bestD = Infinity;
      for (const e of eyes) {
        if (e.classList.contains('done')) continue;
        const c = centreOf(e);
        const d = Math.hypot(c.x - ev.clientX, c.y - ev.clientY);
        if (d < bestD) { bestD = d; best = e; }
      }
      if (bestD <= 64) open(best);
    };
    plate.addEventListener('pointerdown', down);
    for (const e of eyes) e.addEventListener('click', () => open(e)); // assistive technology
  });
  eyeHint.clear();
  api.event('eyes');
  await wait(600);
  plate.classList.add('awake');
  eyes.forEach((e) => e.classList.add('glint'));
  await wait(2000);
  eyes.forEach((e) => e.remove());
  plate.classList.remove('closeup');
  await wait(1500);

  // Its name, then its first words: who was watching, what it saw, what it is.
  await vanish(line, 400);
  const name = h('div.fade', {}, h('h1.title', {}, g.name), h('div.deva', {}, g.deva));
  slot.append(name);
  await wait(60);
  name.classList.add('on');
  await wait(1800);
  plate.classList.add('small');
  await wait(900);
  const saw = (BREATH.find((b) => b.key === warm?.bucket) || BREATH[1]).callback;
  const words = say(el, `${INVITE.watching} ${saw} ${g.own}`, { cls: 'voice small', stagger: 1500 });
  await words.done;
  await tap(el);

  // The seal.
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
