// The asking: a door, a shadow, her words, and the line she recognises.
// docs/review-2026-12-08/08-the-asking.md: we state, she recognises.

import { h, screen, say, tap, wait, vanish, choose, clicked, centreOf } from './ui.js';
import { api } from './api.js';
import { DOORS, DOOR_NAMES, SHADOWS, shadowOf } from './rules.js';
import { ASK, SHADOW_LINES, STARTERS, RESTATE_FALLBACK, GUARDIANS } from './copy.js';
import { flagsCrisis } from './safety.js';
import { seal } from './glyphs.js';
import { flare } from './fx.js';

/** A quiet way back to the main screen, for every step before her words are given. */
function notNow(el, where) {
  const b = h('button.btn.quiet.fade', {}, ASK.notNow);
  el.append(b);
  return [b, null, where];
}

export async function doors(guess, { note = ASK.what } = {}) {
  const el = await screen();
  const v = say(el, ASK.bring);
  const what = h('div.note.fade', {}, note);
  const row = h('div.doors.fade');
  const btns = DOORS.map((d) => {
    const b = h(`button.door${d === guess ? '.lit' : ''}`, { 'aria-label': DOOR_NAMES[d] },
      h('span.frame'), h('span.label', {}, DOOR_NAMES[d]));
    row.append(b);
    return [b, d];
  });
  el.append(what, row);
  const [away] = notNow(el);
  await v.done;
  for (const x of [what, row, away]) x.classList.add('on');
  const door = await choose([...btns, [away, null]]);
  if (!door) { api.event('notnow', { where: 'door' }); return null; }
  await Promise.all([vanish(away, 300), vanish(what, 300)]);
  btns.find(([, d]) => d === door)[0].classList.add('open');
  row.classList.add('chosen');
  api.event('door', { door, hit: door === guess });
  await vanish(v, 400);
  const r = say(el, door === guess ? ASK.hit : ASK.miss, { cls: 'voice small', before: row });
  await r.done;
  await wait(900);
  return door;
}

export async function shadows(door) {
  const el = await screen('top');
  el.append(h('div.meta', {}, DOOR_NAMES[door]));
  const v = say(el, ASK.shadow, { cls: 'voice small' });
  const list = h('div.cards.fade');
  const btns = SHADOWS[door].map((s) => {
    const b = h('button.card', {}, s.label);
    list.append(b);
    return [b, s.key];
  });
  el.append(list);
  const [away] = notNow(el);
  await v.done;
  list.classList.add('on');
  away.classList.add('on');
  const key = await choose([...btns, [away, null]]);
  if (!key) { api.event('notnow', { where: 'shadow' }); return null; }
  away.remove();
  const chosen = btns.find(([, k]) => k === key)[0];
  chosen.classList.add('on');
  list.classList.add('chosen');
  api.event('shadow', { door, shadow: key });
  await vanish(v, 400);
  for (const [b] of btns) if (b !== chosen) b.style.display = 'none';
  const line = say(el, SHADOW_LINES[`${door}/${key}`]);
  await line.done;
  await tap(el, { delay: 1600 });
  return key;
}

export async function tell(door, shadow) {
  const el = await screen('top');
  el.append(h('div.anchor', {}, shadowOf(door, shadow).label));
  const v = say(el, ASK.tell, { cls: 'voice small' });
  const starter = `${STARTERS[`${door}/${shadow}`]} `;
  const ta = h('textarea.tell', { rows: '4', maxlength: '600', 'aria-label': 'Tell it', autocapitalize: 'sentences' });
  ta.value = starter;
  const note = h('div.note', {}, ASK.tellNote);
  const give = h('button.btn', { disabled: true }, ASK.give);
  el.append(ta, note, give);
  const [away] = notNow(el);
  away.classList.add('on');
  await v.done;
  ta.focus();
  ta.setSelectionRange(ta.value.length, ta.value.length);
  const words = (s) => s.trim().split(/\s+/).filter(Boolean).length;
  const need = words(starter) + 2;
  ta.addEventListener('input', () => { give.disabled = words(ta.value) < need; });
  const went = await choose([[give, true], [away, false]]);
  if (!went) { api.event('notnow', { where: 'tell' }); return null; }
  away.remove();
  const text = ta.value.trim();
  api.event('tell', { words: words(text) });
  if (flagsCrisis(text)) return { crisis: true };
  return { text };
}

async function listening() {
  const el = await screen();
  el.append(h('div.meta', {}, ASK.listening), h('div.orb-hit', {}, h('div.orb.idle')));
  return el;
}

/** Say it back until she recognises it: at most one question, and after two misses she says it herself. */
export async function confirm({ door, shadow, text, guardian }) {
  const rejected = [];
  let probe = null;
  let attempt = 0;
  for (;;) {
    attempt++;
    await listening();
    const t0 = performance.now();
    let r;
    try {
      r = await api.restate({ door, shadow, text, probe, rejected });
    } catch {
      r = { line: RESTATE_FALLBACK[shadowOf(door, shadow).block], source: 'template' };
    }
    await wait(Math.max(0, 1800 - (performance.now() - t0)));
    if (r.crisis) return { crisis: true };

    if (r.needMore && r.probe) {
      const el = await screen('top');
      const q = say(el, r.probe.question, { cls: 'voice small' });
      const stack = h('div.stack.fade');
      const btns = r.probe.options.map((o) => [h('button.btn', {}, o), o]);
      const none = h('button.btn.quiet', {}, ASK.none);
      stack.append(...btns.map(([b]) => b), none);
      el.append(stack);
      await q.done;
      stack.classList.add('on');
      const answer = await choose([...btns, [none, 'None of these']]);
      probe = { question: r.probe.question, answer };
      continue;
    }

    api.event('restate', { source: r.source, attempt });
    const el = await screen('top');
    el.append(h('div.meta', {}, ASK.isThis));
    const m = say(el, r.line, { cls: 'matter', stagger: 0 });
    const yes = h('button.btn', {}, ASK.yes);
    const no = h('button.btn.quiet', {}, ASK.no);
    const row = h('div.row.fade', {}, yes, no);
    el.append(row);
    await m.done;
    row.classList.add('on');
    if (await choose([[yes, true], [no, false]])) return sealMatter(r.line, guardian, { attempt, edited: false });

    rejected.push(r.line);
    if (rejected.length >= 2 || r.source === 'template') {
      const edited = await sayItYourWay(r.line);
      return sealMatter(edited, guardian, { attempt, edited: true });
    }
  }
}

async function sayItYourWay(line) {
  const el = await screen('top');
  const v = say(el, ASK.yourWay, { cls: 'voice small' });
  const ta = h('textarea.tell', { rows: '3', maxlength: '240', 'aria-label': 'The matter' });
  ta.value = line;
  const yes = h('button.btn', {}, ASK.yes);
  el.append(ta, yes);
  await v.done;
  ta.addEventListener('input', () => { yes.disabled = ta.value.trim().split(/\s+/).length < 4; });
  await clicked(yes);
  return ta.value.trim().replace(/\s+/g, ' ');
}

/** The matter is named and sealed: from here it is the lamp's name. */
async function sealMatter(line, guardian, info) {
  api.event('confirm', { attempt: info.attempt, edited: info.edited });
  const el = await screen();
  el.append(h('div.meta', {}, 'The matter'));
  el.append(h('p.matter', {}, line));
  const s = seal(GUARDIANS[guardian].bija, { small: true });
  el.append(s);
  await wait(900);
  s.classList.add('stamped');
  const c = centreOf(s);
  flare(c.x, c.y, { r: 40, color: '#C8372D', ms: 800 });
  const v = say(el, ASK.sealed, { cls: 'voice small' });
  await v.done;
  await wait(700);
  return { line };
}
