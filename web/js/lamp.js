// The lamp: the first night, the nights after (reached from the main screen), and the page for when a lamp is not enough.

import { h, screen, say, tap, wait, holdHint, hold, vanish, choose, centreOf } from './ui.js';
import { api, local } from './api.js';
import { civilOf, daysBetween, dayKey, parseDayKey } from './rules.js';
import { LAMP, NIGHTLY, READING, CRISIS, VOW } from './copy.js';
import { flare, flowers } from './fx.js';

function lampView(el, night, { lit = true } = {}) {
  const orb = h(`div.orb${lit ? '.flicker' : '.out'}`, { style: { '--s': '1.7' } });
  const hit = h('div.orb-hit', { role: 'button', 'aria-label': 'The lamp' }, orb);
  const meta = h('div.meta', {}, LAMP.meta(night));
  const nights = h('div.nights', {}, ...Array.from({ length: 7 }, (_, i) => h(`i${i < night ? '.lit' : ''}`)));
  el.append(hit, meta, nights);
  return { orb, hit, meta, nights };
}

/** Light the first lamp, and keep it. */
export async function firstLamp({ reading, warm }) {
  const el = await screen();
  lampView(el, 1);
  let id = null;
  try {
    const res = await api.lamp({
      sealedDay: reading.sealedDay, door: reading.door, shadow: reading.shadow, block: reading.block,
      remedy: reading.remedy, lot: reading.lot.number, grade: reading.lot.grade, loosenNight: reading.loosen.night,
    });
    id = res.id;
  } catch { /* kept on this phone even if the server missed it */ }
  local.set({ lamp: { id, night: 1, lastDay: reading.sealedDay, lastAt: Date.now(), reading } });
  api.event('lamp', { night: 1 });
  const words = [LAMP.first];
  if (warm.object === 'lamp' && reading.remedy !== 'lamp') words.push(READING.foretold('lamp'));
  const v = say(el, words.join(' '), { cls: 'voice small', stagger: 1400 });
  await v.done;
  await tap(el, { text: 'Rest' });
}

// Minutes since six in the evening, so that one in the morning counts as later than eleven at night.
const evening = (d) => (d.getHours() * 60 + d.getMinutes() - 18 * 60 + 1440) % 1440;

/** On the seventh night: has it given? */
async function vow(el, lamp) {
  const q = say(el, NIGHTLY.seventh, { cls: 'voice small' });
  await q.done;
  const yes = h('button.btn', {}, NIGHTLY.yes);
  const no = h('button.btn.quiet', {}, NIGHTLY.notYet);
  const row = h('div.row', {}, yes, no);
  el.append(row);
  const gave = await choose([[yes, true], [no, false]]);
  await vanish(row, 400);
  api.event('vow', { answer: gave ? 'yes' : 'no' });
  // "Not yet" closes the lamp tonight; "It has" leaves one more visit, to return the vow.
  local.set({ lamp: { ...lamp, vow: gave ? 'yes' : 'no', vowDay: dayKey(civilOf()), settled: gave ? null : 'tied' } });
  const a = say(el, gave ? NIGHTLY.saidYes : NIGHTLY.saidNo, { cls: 'voice small' });
  await a.done;
  await tap(el, { text: 'Rest' });
}

/** The day after "It has": hold the lamp once more and let it go out. */
async function returnVow(lamp) {
  const el = await screen();
  const view = lampView(el, 7);
  const v = say(el, VOW.say, { cls: 'voice small' });
  await v.done;
  const hl = holdHint(el, VOW.hint, 1000);
  await hold(view.hit, { ms: 1600, onDown: hl.down, onUp: hl.up, onProgress: (p) => view.orb.style.setProperty('--s', (1.7 * (1 - p * 0.6)).toFixed(2)) });
  hl.clear();
  view.orb.classList.remove('flicker');
  view.orb.classList.add('out');
  local.set({ lamp: { ...lamp, settled: 'returned' } });
  api.event('returned');
  await vanish(v, 500);
  flowers({ n: 40 });
  const a = say(el, VOW.after, { cls: 'voice small' });
  await a.done;
  await tap(el, { text: 'Rest' });
}

/** Tending the lamp, from the main screen: one line about tonight, then hold it until it is bright. */
export async function nightly(lamp) {
  const now = new Date();
  const today = civilOf(now);
  const last = parseDayKey(lamp.lastDay);
  if (lamp.vow === 'yes' && !lamp.settled) return returnVow(lamp);
  if (lamp.night >= 7 && !lamp.vow) {
    const el = await screen();
    lampView(el, lamp.night);
    return vow(el, lamp);
  }
  if (!last || daysBetween(last, today) <= 0 || lamp.night >= 7) return;

  const gap = daysBetween(last, today);
  const diff = evening(now) - evening(new Date(lamp.lastAt || now));
  const opener = gap > 1 ? NIGHTLY.missed : Math.abs(diff) <= 30 ? NIGHTLY.same : diff < 0 ? NIGHTLY.earlier : NIGHTLY.later;

  const el = await screen();
  const view = lampView(el, lamp.night, { lit: false });
  const v = say(el, opener, { cls: 'voice small' });
  await v.done;
  await wait(500);
  const t = say(el, LAMP.tend, { cls: 'voice small' });
  await t.done;
  const hl = holdHint(el, LAMP.tendHint, 1000);
  await hold(view.hit, { ms: 1400, onDown: hl.down, onUp: hl.up, onProgress: (p) => view.orb.style.setProperty('--s', (1.7 + p).toFixed(2)) });
  hl.clear();
  view.orb.classList.remove('out');
  view.orb.classList.add('flicker');
  const c = centreOf(view.hit);
  flare(c.x, c.y, { r: 60 });

  let night = lamp.night + 1;
  try {
    if (lamp.id) night = (await api.tend({ id: lamp.id, day: dayKey(today) })).night;
  } catch { /* keep the count here */ }
  const next = { ...lamp, night, lastDay: dayKey(today), lastAt: now.getTime() };
  local.set({ lamp: next });
  api.event('tend', { night });
  view.meta.textContent = LAMP.meta(night);
  [...view.nights.children].forEach((d, i) => d.classList.toggle('lit', i < night));
  await Promise.all([vanish(v), vanish(t)]);
  // Her matter is named here, once the lamp is bright, not on the main screen for anyone to read.
  const held = [lamp.reading?.line, ...(lamp.also || [])].filter(Boolean);
  if (held.length) {
    const m = h('div.note.fade', { style: { maxWidth: '20em' } }, ...held.map((l) => h('div', {}, l)));
    el.append(m);
    await wait(60);
    m.classList.add('on');
  }

  const loosen = lamp.reading?.loosen?.night || 5;
  if (night >= 7) return vow(el, next);
  const word = night < loosen ? NIGHTLY.before : night === loosen ? NIGHTLY.on : NIGHTLY.after;
  const w = say(el, word);
  await w.done;
  await tap(el, { text: 'Rest' });
}

/** When the words are heavier than a lamp can hold. */
export async function crisis() {
  const el = await screen('top', 'help');
  el.append(h('h1', {}, CRISIS.title), h('p', {}, CRISIS.body));
  const links = {
    'Call or text 988': 'tel:988',
    'Text HOME to 741741': 'sms:741741&body=HOME',
    'Call Samaritans on 116 123': 'tel:116123',
    'Text SHOUT to 85258': 'sms:85258&body=SHOUT',
  };
  for (const [where, what] of CRISIS.lines) el.append(h('a', { href: links[what] }, what, h('span', {}, where)));
  el.append(h('p', {}, CRISIS.danger));
  const back = h('button.btn.quiet', {}, CRISIS.back);
  el.append(back);
  await new Promise((r) => back.addEventListener('click', r, { once: true }));
}
