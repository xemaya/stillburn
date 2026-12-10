// The lamp: the first night, the nights after, returning the vow.

import { h, screen, say, tap, wait, holdHint, hold, vanish, choose, clicked, centreOf } from './ui.js';
import { api, account, local } from './api.js';
import { civilOf, daysBetween, dayKey, parseDayKey, shadowOf, tonightOf } from './rules.js';
import {
  ANSWERS, GIFT, GUARDIANS, LAMP, MARK, NIGHT_ASK, NIGHT_REPLY, NIGHTLY, PAYWALL, READING, VOW, tonightLine,
} from './copy.js';
import { flagsCrisis } from './safety.js';
import { crisis } from './help.js';
import { keepingEntry } from './keeping.js';
import { dissolveToPoint, flare } from './fx.js';
import { clearAgain } from './clearing.js';
import { seal } from './glyphs.js';
import { packs as packList } from './paywall.js';
import { markOfLamp, showMark } from './mark.js';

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
      matter: reading.matter,
    });
    id = res.id;
  } catch { /* kept on this phone even if the server missed it */ }
  // The lamp she took in the warm-up foretold this one: said of her first lamp only.
  const first = !(local.get().past || []).length;
  local.set({ lamp: { id, night: 1, lastDay: reading.sealedDay, lastAt: Date.now(), reading } });
  api.event('lamp', { night: 1 });
  const words = [LAMP.first];
  if (first && warm.object === 'lamp' && reading.remedy !== 'lamp') words.push(READING.foretold('lamp'));
  const v = say(el, words.join(' '), { cls: 'voice small', stagger: 1400 });
  await v.done;
  await tap(el, { text: 'Rest' });
  return resting(local.get().lamp);
}

/** The lamp, lit, until tomorrow night. */
export async function resting(lamp) {
  const el = await screen();
  keepingEntry(el);
  lampView(el, lamp.night);
  const words = lamp.night < 7 || !lamp.vow ? LAMP.resting : lamp.vow === 'yes' ? NIGHTLY.saidYes : NIGHTLY.saidNo;
  el.append(h('p.voice.small', {}, words));
  el.append(h('div.note', { style: { maxWidth: '18em' } }, lamp.reading?.line || ''));
  // The mark given with this lamp, to see again or keep, until the lamp closes.
  const mark = markOfLamp(lamp, local.get().chart);
  if (mark) {
    const again = h('button.btn.quiet', { type: 'button' }, MARK.again(mark.label));
    again.addEventListener('click', () => showMark(mark));
    el.append(again);
  }
  return new Promise(() => {});
}

// Minutes since six in the evening, so that one in the morning counts as later than eleven at night.
const evening = (d) => (d.getHours() * 60 + d.getMinutes() - 18 * 60 + 1440) % 1440;

/**
 * Coming back on a later night (doc 12 §7). Nights 2 to 6: a line about tonight, one question about
 * the block, a word back and what kind of night it is, perhaps the act again, one thing given to the
 * lamp, and the lamp tended. Night 7 asks whether it has given, or, when it is the night to act, says
 * so and asks on the night after. No model at night.
 * After the seventh night the lamp closes, and this resolves so she can bring something else.
 */
export async function nightly(lamp) {
  const now = new Date();
  const today = civilOf(now);
  const last = parseDayKey(lamp.lastDay);
  if (!last || daysBetween(last, today) <= 0) return resting(lamp);
  if (lamp.night >= 7 && lamp.vow === 'yes') return returnVow(lamp, today);
  if (lamp.night >= 7 && lamp.vow === 'no') return letGo(lamp);

  const gap = daysBetween(last, today);
  const diff = evening(now) - evening(new Date(lamp.lastAt || now));
  const opener = gap > 1 ? NIGHTLY.missed : Math.abs(diff) <= 30 ? NIGHTLY.same : diff < 0 ? NIGHTLY.earlier : NIGHTLY.later;
  const rd = lamp.reading || {};
  const { chart } = local.get();
  const sealed = parseDayKey(rd.sealedDay);
  const loosen = rd.loosen?.night || 5;
  const t = chart && sealed ? tonightOf({
    natal: chart.natal, sealed, today, loosen, actDay: rd.when?.day || null, markDay: rd.mark?.day || null,
  }) : null;

  let room = await lampRoom(lamp.night, { lit: lamp.night >= 7 });
  await speak(room, opener);
  await wait(900);
  // The seventh night was tended, and she has not said yet whether it gave.
  if (lamp.night >= 7) return seventh(room, { ...lamp, lastDay: dayKey(today), lastAt: now.getTime() }, today, { past: true });

  if (lamp.night + 1 < 7 && t && NIGHT_ASK[rd.block]) {
    const answer = await askAbout(room, NIGHT_ASK[rd.block]);
    const cls = shadowOf(rd.door, rd.shadow)?.cls || 'season';
    await speak(room, NIGHT_REPLY[cls][answer], tonightLine(t, { act: rd.when?.act }));
    await tap(room.el, { delay: 1400 });
    let again = false;
    if (answer === 'worse' && !t.still && rd.remedy && rd.remedy !== 'lamp') {
      await clearAgain(rd.remedy, { line: rd.line || '', guardian: chart.guardian, intro: NIGHTLY.again });
      again = true;
      room = await lampRoom(lamp.night);
    }
    const gave = await giveToLamp(room);
    api.event('night', { answer, again, gave: gave === true });
    if (gave === 'crisis') {
      api.event('crisis', { where: 'phone' });
      await crisis();
      room = await lampRoom(lamp.night);
    }
  }

  // The seventh night is the night to act: she is told so, and whether it gave is asked on the night
  // after, once she has done it, not before.
  const actTonight = lamp.night + 1 >= 7 && !!t?.act && !!rd.when?.act;
  if (actTonight) {
    await speak(room, tonightLine(t, { act: rd.when.act }));
    await tap(room.el, { delay: 1400 });
  }

  const next = await tend(room, lamp, today, now);
  if (next.night >= 7 && !actTonight) return seventh(room, next, today);
  const phase = t ? t.phase : next.night < loosen ? 'before' : next.night === loosen ? 'gives' : 'after';
  await speak(room, actTonight ? NIGHTLY.tellMe : NIGHTLY[phase]);
  await tap(room.el, { text: 'Rest' });
  return resting(next);
}

/**
 * The seventh night: has it given? "It has": the vow is returned on a night after this one. "Not yet":
 * a free closing, the lamp tied and left with the guardian. No shop and no next lamp here (doc 10 §8).
 * past: asked on a night after the seventh.
 */
async function seventh(room, lamp, today, { past = false } = {}) {
  await speak(room, past ? NIGHTLY.seventhPast : NIGHTLY.seventh);
  const yes = h('button.btn', {}, NIGHTLY.yes);
  const no = h('button.btn.quiet', {}, NIGHTLY.notYet);
  room.below.append(h('div.row', {}, yes, no));
  const gave = await choose([[yes, true], [no, false]]);
  api.event('vow', { answer: gave ? 'yes' : 'no' });
  const kept = { ...lamp, vow: gave ? 'yes' : 'no' };
  local.set({ lamp: kept });
  if (!gave) closeLamp(kept, 'tied', today);
  await speak(room, gave ? NIGHTLY.saidYes : NIGHTLY.saidNo);
  await tap(room.el, { text: 'Rest' });
  return resting(kept);
}

/**
 * The night after "It has" (doc 07 §9.1, doc 12 §6). She holds the lamp one last time; it turns to gold,
 * her matter goes into it, and the guardian's seal closes over it. Then, and only then, the shop.
 */
async function returnVow(lamp, today) {
  const { chart } = local.get();
  const room = await lampRoom(7, { lit: true });
  const { el, view } = room;
  await speak(room, VOW.open);
  await wait(900);
  await speak(room, VOW.hold);
  const hl = holdHint(el, VOW.hint, 1000);
  await hold(view.hit, { ms: 2400, onDown: hl.down, onUp: hl.up, onProgress: (p) => view.orb.style.setProperty('--s', (1.7 + p * 0.8).toFixed(2)) });
  hl.clear();
  view.orb.classList.add('gold');
  view.nights.classList.add('gold');
  const c = centreOf(view.hit);
  flare(c.x, c.y, { r: 70, color: '#F4CF7E' });
  await Promise.all([...room.slot.children].map((x) => vanish(x, 400)));

  // Her matter, as she confirmed it, goes into the lamp.
  const words = wrap(lamp.reading?.line || '', 26).filter(Boolean);
  if (words.length) {
    const lines = words.map((s) => h('div.giftline.dim', {}, s));
    const shown = h('div.giftwords.fade', {}, ...lines);
    room.slot.append(shown);
    await wait(60);
    shown.classList.add('on');
    await wait(2200);
    await Promise.all(lines.map((ln, i) => wait(i * 200).then(() => dissolveToPoint(ln, c, { color: '#F6D79A', ms: 2000 }))));
    shown.remove();
  }

  // The lamp goes up, and the guardian's seal closes over where it stood.
  const s = seal(GUARDIANS[chart?.guardian]?.bija || '', { small: true });
  s.removeAttribute('role');
  view.hit.append(h('div.vow-seal', {}, s));
  view.orb.classList.remove('flicker');
  view.orb.classList.add('away');
  await wait(1100);
  s.classList.add('stamped');
  flare(c.x, c.y, { r: 60, color: '#C8372D', ms: 900 });
  view.meta.textContent = VOW.meta;
  closeLamp(lamp, 'returned', today);
  archive(lamp, 'returned');
  await speak(room, VOW.taken);
  await tap(el);
  return shop();
}

/**
 * The shop, in the moment after a returned vow, and only then (doc 07 §9.1). In the app the packs are
 * bought here; in the web preview they are shown, and the next lamp is given when a new matter needs it.
 */
async function shop() {
  const el = await screen();
  el.append(h('div.meta', {}, VOW.shopMeta));
  await say(el, VOW.shop, { cls: 'voice small' }).done;
  const packs = packList();
  const preview = h('div.note.fade', {}, account.get()?.wallet?.gift ? VOW.preview : PAYWALL.previewOff);
  const bring = h('button.btn', {}, VOW.bring);
  const later = h('button.btn.quiet', {}, VOW.later);
  const row = h('div.row.fade', {}, bring, later);
  el.append(packs, preview, row);
  await wait(60);
  for (const x of [packs, preview, row]) x.classList.add('on');
  const choice = await choose([[bring, 'bring'], [later, 'later']]);
  api.event('shop', { choice });
  if (choice === 'later') await sanctuary();
}

/** No lamp burning: the guardian's seal, and one way in. */
export async function sanctuary() {
  const { chart } = local.get();
  const el = await screen();
  keepingEntry(el);
  if (chart) {
    const s = seal(GUARDIANS[chart.guardian].bija, { small: true });
    s.removeAttribute('role');
    s.classList.add('stamped');
    el.append(s);
  }
  await say(el, VOW.rest, { cls: 'voice small' }).done;
  const go = h('button.btn.quiet', {}, VOW.bring);
  el.append(go);
  await clicked(go);
}

/** Tied on the seventh night, and now a night later: it is over, and nothing is owed. */
async function letGo(lamp) {
  if (lamp.id) api.close({ id: lamp.id, outcome: 'tied', day: lamp.lastDay }).catch(() => {});
  archive(lamp, 'tied');
}

function closeLamp(lamp, outcome, today) {
  api.event('close', { outcome });
  if (lamp.id) api.close({ id: lamp.id, outcome, day: dayKey(today) }).catch(() => {});
}

/** The lamp leaves this phone. Her words go with it; only the day and how it ended stay. */
function archive(lamp, outcome) {
  const past = local.get().past || [];
  local.set({ lamp: null, past: [...past, { day: lamp.reading?.sealedDay || lamp.lastDay, outcome }] });
}

/** A later night's screen: the lamp, its seven nights, and below them one place for words. */
async function lampRoom(night, { lit = false } = {}) {
  const el = await screen('night');
  const view = lampView(el, night, { lit });
  const slot = h('div.slot.talk');
  const below = h('div.below');
  el.append(slot, below);
  return { el, view, slot, below };
}

/** Clear what is under the lamp, then say these lines, one after the other. */
async function speak(room, ...lines) {
  await Promise.all([...room.slot.children, ...room.below.children].map((c) => vanish(c, 400)));
  for (const [i, text] of lines.filter(Boolean).entries()) {
    if (i) await wait(700);
    await say(room.slot, text, { cls: 'voice small', stagger: 1100 }).done;
  }
}

/** One question about the block, three answers. Resolves with worse, better or same. */
async function askAbout(room, [question, ...answers]) {
  await speak(room, question);
  const buttons = answers.map((a) => h('button.btn', {}, a));
  const stack = h('div.answers.fade', {}, ...buttons);
  room.below.append(stack);
  await wait(60);
  stack.classList.add('on');
  return choose(buttons.map((b, i) => [b, ANSWERS[i]]));
}

/**
 * One thing from today, given to the lamp. The words burn into it here: they are never sent or kept,
 * and are only checked on this phone for a crisis. Resolves true, false, or 'crisis'.
 */
async function giveToLamp(room) {
  await speak(room, GIFT.ask);
  const input = h('input.gift', {
    type: 'text', maxlength: '90', placeholder: GIFT.placeholder, 'aria-label': GIFT.placeholder,
    autocapitalize: 'sentences', autocomplete: 'off', enterkeyhint: 'done',
  });
  const give = h('button.btn', { disabled: true }, GIFT.give);
  const skip = h('button.btn.quiet', {}, GIFT.skip);
  const box = h('div.giftbox.fade', {}, input, h('div.note', {}, GIFT.note), h('div.row', {}, give, skip));
  room.below.append(box);
  await wait(60);
  box.classList.add('on');
  input.addEventListener('input', () => { give.disabled = !input.value.trim(); });
  input.addEventListener('keydown', (e) => { if (e.key === 'Enter' && input.value.trim()) give.click(); });

  const given = await choose([[give, true], [skip, false]]);
  let words = given ? input.value.trim() : '';
  input.value = '';
  input.blur();
  if (!given) return false;
  if (flagsCrisis(words)) return 'crisis';

  // The words, a line at a time, rise into the lamp, and are gone.
  const lines = wrap(words, 24).map((s) => h('div.giftline', {}, s));
  words = '';
  const shown = h('div.giftwords', {}, ...lines);
  box.replaceWith(shown);
  await Promise.all([...room.slot.children].map((c) => vanish(c, 400)));
  await wait(400);
  const c = centreOf(room.view.hit);
  await Promise.all(lines.map((ln, i) => wait(i * 220).then(() => dissolveToPoint(ln, c, { ms: 1900 }))));
  flare(c.x, c.y, { r: 44, color: '#F6C9A8' });
  shown.remove();
  await speak(room, GIFT.given);
  await wait(1000);
  return true;
}

/** Break words into lines of about n characters, at the spaces. */
function wrap(text, n) {
  const out = [];
  let line = '';
  for (const w of text.split(/\s+/)) {
    if (line && line.length + 1 + w.length > n) {
      out.push(line);
      line = w;
    } else line = line ? `${line} ${w}` : w;
  }
  if (line) out.push(line);
  return out;
}

/** Hold the lamp until it's bright again, and count the night. Resolves with the lamp as kept. */
async function tend(room, lamp, today, now) {
  await speak(room, LAMP.tend);
  const { el, view } = room;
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
  return next;
}

