// The asking: a door, a shadow, her words, and the line she recognises.
// docs/review-2026-12-08/08-the-asking.md: we state, she recognises.

import { h, screen, say, tap, wait, vanish, choose, clicked, centreOf } from './ui.js';
import { api } from './api.js';
import { DOORS, DOOR_NAMES, SHADOWS, addDays, betweenOf, civilOf, dayKey, mansionOf, shadowOf, weekdayOf } from './rules.js';
import {
  ACT_VERBS, ASK, BETWEEN, DECLINE, GUARDIANS, PLAN, RESTATE_FALLBACK, SHADOW_LINES, STARTERS,
} from './copy.js';
import { flagsCrisis } from './safety.js';
import { declineOf } from './bounds.js';
import { hexagram, seal } from './glyphs.js';
import { dissolveToPoint, flare } from './fx.js';
import { keepingEntry } from './keeping.js';

// What the guardian brings when the model has said nothing: the lot, the clearing, the lamp.
export const PLAIN_PLAN = Object.freeze({ route: 'knot', act: null, occasion: false, occasionInDays: null });
const ROUTES = ['knot', 'when', 'between'];

function planFrom(r) {
  if (!ROUTES.includes(r.route)) return null;
  const act = r.route === 'when' && ACT_VERBS[r.act] ? r.act : null;
  const n = r.occasionInDays;
  return {
    route: r.route === 'when' && !act ? 'knot' : r.route,
    act,
    occasion: r.occasion === true,
    occasionInDays: r.occasion === true && Number.isInteger(n) && n >= 0 && n <= 30 ? n : null,
  };
}

/** A quiet way back to the main screen, for every step before her words are given. */
function notNow(el, where) {
  const b = h('button.btn.quiet.fade', {}, ASK.notNow);
  el.append(b);
  return [b, null, where];
}

/**
 * The four doors, with what the asking is for above them. `note`, under them: no lamp left, so she
 * knows before she tells anything (doc 07 §9.1). Resolves null if she goes back to the main screen.
 */
export async function doors(guess, { note = null } = {}) {
  const el = await screen();
  keepingEntry(el);
  const v = say(el, ASK.bring);
  const what = h('div.note.fade', {}, ASK.what);
  const row = h('div.doors.fade');
  const btns = DOORS.map((d) => {
    const b = h(`button.door${d === guess ? '.lit' : ''}`, { 'aria-label': DOOR_NAMES[d] },
      h('span.frame'), h('span.label', {}, DOOR_NAMES[d]));
    row.append(b);
    return [b, d];
  });
  el.append(what, row);
  const said = note ? h('div.note.plain.fade.doors-note', {}, note) : null;
  if (said) el.append(said);
  const [away] = notNow(el);
  await v.done;
  for (const x of [what, row, said, away]) x?.classList.add('on');
  const door = await choose([...btns, [away, null]]);
  if (!door) { api.event('notnow', { where: 'door' }); return null; }
  await Promise.all([vanish(away, 300), vanish(what, 300)]);
  btns.find(([, d]) => d === door)[0].classList.add('open');
  row.classList.add('chosen');
  api.event('door', { door, hit: door === guess });
  await Promise.all([vanish(v, 400), said && vanish(said, 400)]);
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

/** Her words. With ai, they will go to the model once she gives them; without, they stay here. */
export async function tell(door, shadow, { ai = false } = {}) {
  const el = await screen('top');
  el.append(h('div.anchor', {}, shadowOf(door, shadow).label));
  const v = say(el, ASK.tell, { cls: 'voice small' });
  const starter = `${STARTERS[`${door}/${shadow}`]} `;
  const ta = h('textarea.tell', { rows: '4', maxlength: '600', 'aria-label': 'Tell it', autocapitalize: 'sentences' });
  ta.value = starter;
  // That an AI reads it is a disclosure, so it is not faint.
  const note = h(ai ? 'div.note.plain' : 'div.note', {}, ai ? ASK.tellNote : ASK.tellNoteLocal);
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
  if (flagsCrisis(text)) return { crisis: true, local: true };
  const no = declineOf(text);
  if (no) return { decline: no, local: true };
  return { text };
}

async function listening() {
  const el = await screen();
  el.append(h('div.meta', {}, ASK.listening), h('div.orb-hit', {}, h('div.orb.idle')));
  return el;
}

/**
 * Say it back until she recognises it: at most one question, and after two misses she says it herself.
 * Resolves with the line, the guardian's plan for it (doc 12 §4) and the matter's id on the server.
 * Without ai her words are not sent: the prewritten line for the block, and the plain plan.
 */
export async function confirm({ door, shadow, text, guardian, ai = false }) {
  const rejected = [];
  let probe = null;
  let attempt = 0;
  let matter = null;
  let plan = PLAIN_PLAN;
  // Her calendar night, for "on Friday": after midnight it is still the night she began.
  const today = dayKey(civilOf(new Date()));
  for (;;) {
    attempt++;
    await listening();
    const t0 = performance.now();
    let r = { line: RESTATE_FALLBACK[shadowOf(door, shadow).block], source: ai ? 'template' : 'local' };
    if (ai) {
      try {
        r = await api.restate({ door, shadow, text, probe, rejected, matter, today });
      } catch { /* the prewritten line */ }
    }
    await wait(Math.max(0, 1800 - (performance.now() - t0)));
    if (r.matter) matter = r.matter;
    if (r.crisis) return { crisis: true };
    if (r.decline) return { decline: r.decline };
    plan = planFrom(r) || plan;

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
    if (await choose([[yes, true], [no, false]])) {
      return { ...(await sealMatter(r.line, guardian, { attempt, edited: false })), plan, matter };
    }

    rejected.push(r.line);
    if (rejected.length >= 2 || r.source !== 'model') {
      const edited = await sayItYourWay(r.line);
      // Her own words now: the same checks as when she first told it.
      if (flagsCrisis(edited)) return { crisis: true, local: true };
      const no = declineOf(edited);
      if (no) return { decline: no, local: true };
      return { ...(await sealMatter(edited, guardian, { attempt, edited: true })), plan, matter };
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

/** Not this one, gently. Nothing is cast, lit or sold, and nothing is used up. Doc 12 §10. */
export async function declined(kind) {
  const el = await screen();
  el.append(h('div.meta', {}, DECLINE.meta));
  const v = say(el, DECLINE[kind] || DECLINE.health, { cls: 'voice small' });
  await v.done;
  await wait(900);
  const a = say(el, DECLINE.after, { cls: 'voice small' });
  await a.done;
  const again = h('button.btn', {}, DECLINE.again);
  el.append(again);
  await clicked(again);
}

const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/** When the mark is for, in her words: "For Sunday", "For the night you go". Null when there is no mark. */
export function markFor(plan, sealed) {
  if (plan.occasion) {
    const d = plan.occasionInDays;
    if (d === 0) return 'For today';
    if (d === 1) return 'For tomorrow';
    if (d >= 2 && d <= 6) return `For ${DAY_NAMES[weekdayOf(addDays(sealed, d))]}`;
    return 'For the day you walk in';
  }
  if (plan.route === 'when') return `For the night you ${ACT_VERBS[plan.act]}`;
  return null;
}

const STARS_SVG = `<svg viewBox="0 0 64 64" fill="none" stroke="currentColor" stroke-width="1.25" stroke-linecap="round">
  <circle cx="32" cy="32" r="21" opacity=".55"/><circle cx="32" cy="11" r="3.2" fill="currentColor"/>
  <circle cx="50.2" cy="42.5" r="2" fill="currentColor" opacity=".7"/><circle cx="13.8" cy="42.5" r="2" fill="currentColor" opacity=".7"/></svg>`;

/** Before the sky turns, the guardian lays out what it will bring, one tool to a line. Doc 12 §6.3. */
export async function planAhead({ plan, guardian, sealed }) {
  const el = await screen();
  el.append(h('div.meta', {}, PLAN.meta));
  // Pictures only: the words beside them say it, so a screen reader skips them (no "Lot 0").
  const icon = (node) => h('div.ic', { 'aria-hidden': 'true' }, node);
  const svg = (markup) => h('div.ic', { 'aria-hidden': 'true', svg: markup });
  const lot = hexagram({ number: 0, lines: [1, 0, 1, 1, 0, 1], moving: 0 }, { small: true, shown: true });
  const rows = [[icon(lot), PLAN.lot]];
  if (plan.route === 'when') rows.push([svg(STARS_SVG), PLAN.when(plan.act)]);
  if (plan.route === 'between') rows.push([svg(STARS_SVG), PLAN.between]);
  const day = markFor(plan, sealed);
  if (day) {
    const s = seal(GUARDIANS[guardian].bija, { small: true });
    s.classList.add('stamped');
    rows.push([icon(s), PLAN.mark(day)]);
  }
  rows.push([icon(h('img', { src: '/img/objects/lamp.png', alt: '', draggable: 'false' })), PLAN.lamp]);
  const list = h('div.plan');
  el.append(list);
  for (const [ic, text] of rows) {
    const row = h('div.plan-row', {}, ic, h('p', {}, text));
    list.append(row);
    await wait(60);
    row.classList.add('on');
    await wait(1500);
  }
  api.event('plan', { route: plan.route, act: plan.act || 'none', occasion: plan.occasion });
  await tap(el, { delay: 600 });
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
  'November', 'December'];

/**
 * Their birthday, for the current between two stars (doc 12 §5). It is read once, turned into their
 * star, and dropped: only the pair of kinds goes on. Resolves with { x, y }, or null if she doesn't know.
 */
export async function theirStar(natal) {
  const el = await screen();
  const v = say(el, BETWEEN.ask, { cls: 'voice small' });
  const select = (cls, label, options) => {
    const s = h(`select.${cls}.unset`, { 'aria-label': label });
    s.append(h('option', { value: '', disabled: true, selected: true }, label));
    for (const [value, text] of options) s.append(h('option', { value }, text));
    return s;
  };
  const top = new Date().getFullYear();
  const month = select('month', 'Month', MONTHS.map((m, i) => [i + 1, m]));
  const day = select('day', 'Day', Array.from({ length: 31 }, (_, i) => [i + 1, i + 1]));
  const year = select('year', 'Year', Array.from({ length: top - 1920 + 1 }, (_, i) => [top - i, top - i]));
  const box = h('div.datebox.fade', {}, month, day, year);
  const note = h('div.note.fade', {}, BETWEEN.note);
  const go = h('button.btn', { disabled: true }, BETWEEN.reckon);
  const no = h('button.btn.quiet', {}, BETWEEN.dontKnow);
  const row = h('div.row.fade', {}, go, no);
  el.append(box, note, row);
  await v.done;
  for (const x of [box, note, row]) x.classList.add('on');

  const valid = () => {
    const [y, m, d] = [+year.value, +month.value, +day.value];
    if (!y || !m || !d) return null;
    return new Date(Date.UTC(y, m - 1, d)).getUTCMonth() === m - 1 ? { y, m, d } : null;
  };
  for (const s of [month, day, year]) {
    s.addEventListener('change', () => {
      s.classList.toggle('unset', !s.value);
      go.disabled = !valid();
    });
  }
  const known = await choose([[go, true], [no, false]]);
  api.event('between', { given: known });
  if (!known) {
    await Promise.all([vanish(box, 300), vanish(note, 300), vanish(row, 300), vanish(v, 400)]);
    const u = say(el, BETWEEN.unknown, { cls: 'voice small' });
    await u.done;
    await wait(1200);
    return null;
  }

  // Their star is all that is kept. The date turns to light and is gone.
  let date = valid();
  const theirs = mansionOf(date);
  const big = h('div.date-big', {}, `${MONTHS[date.m - 1].slice(0, 3)} ${date.d} ${date.y}`);
  date = null;
  for (const s of [month, day, year]) s.value = '';
  box.replaceWith(big);
  await Promise.all([vanish(note, 300), vanish(row, 300), vanish(v, 400)]);
  await wait(500);
  const c = centreOf(el);
  await dissolveToPoint(big, c);
  flare(c.x, c.y, { r: 30 });
  big.remove();
  const t = say(el, BETWEEN.theirs(theirs), { cls: 'voice small' });
  await t.done;
  await wait(1400);
  return betweenOf(natal, theirs);
}
