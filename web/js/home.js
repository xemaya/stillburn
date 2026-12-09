// The main screen: her guardian's card, tonight's line, the lamp if one is lit, and a quiet way in
// for when something is on her mind. Dust settles on the card's edges while she is away.

import { h, screen, say, wait } from './ui.js';
import { api, local } from './api.js';
import { civilOf, dayKey, parseDayKey, daysBetween, isFullMoon } from './rules.js';
import { GUARDIANS, HOME, LAMP } from './copy.js';
import { lineFor } from './lines.js';
import { dustOn, dustLevel } from './dust.js';
import { flare, flowers, sheen } from './fx.js';

const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/** After this many nights untended, the lamp ends on its own. */
const BURNS_DOWN = 3;

/**
 * Where the lamp stands tonight. null: no lamp, or it has ended. Otherwise { due, night } and at most one of
 * seventh (the vow is asked), returnVow (the day after "It has"), burned (it went out while she was away).
 */
export function lampState(lamp, today) {
  if (!lamp || lamp.settled || lamp.vow === 'no') return null;
  const last = parseDayKey(lamp.lastDay);
  const gap = last ? daysBetween(last, today) : 0;
  if (lamp.vow === 'yes') {
    const vowed = parseDayKey(lamp.vowDay || lamp.lastDay);
    return vowed && daysBetween(vowed, today) > 0 ? { due: true, night: 7, returnVow: true } : { due: false, night: 7 };
  }
  if (lamp.night >= 7) return { due: true, night: lamp.night, seventh: true };
  if (gap > BURNS_DOWN) return { burned: true };
  return { due: gap > 0, night: lamp.night };
}

/** How thick the dust is tonight. */
function dustTonight(saved, today) {
  const key = dayKey(today);
  // Back again the same day: whatever she left on it is still there.
  if (saved.seen === key) return saved.dust || 0;
  const last = parseDayKey(saved.seen) || parseDayKey(saved.lamp?.lastDay);
  return last ? dustLevel(daysBetween(last, today)) : 0;
}

/** Show the main screen. Resolves with what she chose: 'ask' or 'tend'. */
export async function home() {
  const saved = local.get();
  const key = saved.chart.guardian;
  const g = GUARDIANS[key];
  const now = new Date();
  const today = civilOf(now);
  const todayKey = dayKey(today);
  const level = dustTonight(saved, today);
  const first = !saved.homeSeen;
  let lamp = lampState(saved.lamp, today);
  // A lamp left more than three nights goes out on its own: said once, without blame, then gone.
  const burned = lamp?.burned;
  if (burned) {
    local.set({ lamp: { ...saved.lamp, settled: 'burned' } });
    api.event('burned');
    lamp = null;
  }
  const full = isFullMoon(now);
  // Flowers at the full moon fall once that day, not on every return to this screen.
  const moonFlowers = full && saved.flowersDay !== todayKey;
  local.set({ seen: todayKey, dust: level, homeSeen: true });

  const el = await screen('home');
  const weekday = WEEKDAYS[new Date(Date.UTC(today.y, today.m - 1, today.d)).getUTCDay()];
  el.append(h('div.meta', {}, [weekday, `${MONTHS[today.m - 1]} ${today.d}`, full && HOME.fullMoon].filter(Boolean).join(' · ')));
  const src = `/img/plates/${key}.png`;
  const img = h('img', { src, alt: g.name, draggable: 'false' });
  const card = h('div.plate.home-card', {}, h('div.plate-in', {}, h('img.glow', { src, alt: '', 'aria-hidden': 'true' }), img));
  const name = h('div.card-name', {}, g.name);
  const words = h('div.home-words', { 'aria-live': 'polite' });
  el.append(card, name, words);

  // The lamp row says only where the lamp stands. Her matter is never on this screen.
  let lampRow = null;
  if (lamp) {
    const orb = h(`div.orb${lamp.due && !lamp.returnVow ? '.out' : '.flicker'}`, { style: { '--s': '0.8' } });
    const label = lamp.returnVow ? HOME.returnVow : lamp.seventh ? HOME.seventh : lamp.due ? HOME.tend : LAMP.meta(lamp.night);
    const text = h('span.lamp-text', {}, h('span.meta', {}, label), lamp.due ? null : h('span.lamp-for', {}, HOME.lit));
    lampRow = h(lamp.due ? 'button.lamp-row.due' : 'div.lamp-row', {}, h('span.lamp-orb', {}, orb), text);
    el.append(lampRow);
  }
  const ask = h('button.ask.fade', {}, HOME.ask);
  el.append(ask);

  let left = false;
  let field = null;
  const choice = new Promise((resolve) => {
    ask.addEventListener('click', () => resolve('ask'), { once: true });
    if (lamp?.due) lampRow.addEventListener('click', () => resolve('tend'), { once: true });
  });
  api.event('home', { dust: level, lamp: lamp ? (lamp.due ? 'due' : 'lit') : burned ? 'burned' : 'none' });

  (async () => {
    await img.decode().catch(() => {});
    await wait(700);
    if (left) return;
    ask.classList.add('on');
    const surface = document.getElementById('stage');
    const lineNow = level <= 1;
    // A few specks after a night or two: the line is there at once, and the specks fall at a touch or on their own.
    if (level && !lineNow) {
      // Thicker dust: the line waits under it, and its place says how, until she has learned it.
      const hl = h('div.hint.inline', {}, HOME.dustHint);
      words.append(hl);
      // Once she has cleared it before, there is no hint at all.
      const shown = saved.dustLearned ? 0 : setTimeout(() => hl.classList.add('on'), 1800);
      field = dustOn(card, surface, level, { onTap: ({ x, y }) => flare(x, y, { r: 16, ms: 600 }) });
      await field.done;
      clearTimeout(shown);
      hl.remove();
      local.set({ dust: 0, dustLearned: true });
      api.event('dust', { level });
      sheen(card.getBoundingClientRect(), { art: img });
      await wait(700);
    } else if (level) {
      field = dustOn(card, surface, level, { drift: 5000, onTap: ({ x, y }) => flare(x, y, { r: 12, ms: 500 }) });
      field.done.then(() => { local.set({ dust: 0 }); if (!left) sheen(card.getBoundingClientRect(), { art: img }); });
    }
    if (left) return;
    if (level >= 3 || burned) words.append(h('div.note.fade.on', {}, burned ? LAMP.burned : HOME.away));
    const v = say(words, lineFor(key, today), { cls: 'voice small line', stagger: 1100 });
    await v.done;
    if (first) {
      const n = h('div.note.fade', {}, HOME.first);
      words.append(n);
      await wait(60);
      n.classList.add('on');
    }
    // Flowers fall after a long absence and at the full moon.
    if (!left && (level >= 3 || moonFlowers)) {
      flowers({ avoid: card, n: 44 });
      if (moonFlowers) local.set({ flowersDay: todayKey });
    }
  })();

  const pick = await choice;
  left = true;
  // Leaving before it has all fallen: what she knocked off stays off.
  if (field) {
    const rest = field.left();
    if (rest < 1) local.set({ dust: rest > 0 ? Math.max(1, Math.round(level * rest)) : 0 });
    field.stop();
  }
  return pick;
}
