// Turning the sky, casting the lot, and the reading itself.
// The rules decide almost all of it (web/js/rules.js); the model fills two slots (server/src/oracle.js).

import { h, screen, say, tap, wait, hint, vanish, clicked } from './ui.js';
import { api } from './api.js';
import {
  BLOCK_NAMES, GRADES, KIND_NAMES, blockFor, chooseRemedy, civilOf, dayKey, mansionName, shadowOf, skeleton,
} from './rules.js';
import {
  BLOCK_LINES, GRADE_CLAUSES, GUARDIANS, LOTS, READING, REMEDIES, SPECIAL, TURN, WHY_NOW, loosenLine,
} from './copy.js';
import { flare, ring } from './fx.js';
import { hexagram } from './glyphs.js';

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/** Turn the sky, cast the lot, and read. Resolves with the reading once she chooses to clear it. */
export async function turnAndRead({ chart, warm, door, shadow, text, line }) {
  const sealed = civilOf(new Date());
  const sk = skeleton({ door, shadowKey: shadow, line, natal: chart.natal, sealed });
  const asked = api.reading({
    door, shadow, grade: sk.lot.grade, line, text, object: warm.object || null, still: sk.still,
  }).catch(() => null);

  await turnSky(sk, chart);

  let r = await Promise.race([asked, wait(16000).then(() => 'late')]);
  if (r === 'late') r = null;
  if (r?.crisis) return { crisis: true };
  if (!r) {
    const sh = shadowOf(door, shadow);
    r = { block: blockFor(sh, sk.lot.grade), focus: null, line: null, source: 'offline',
      ...chooseRemedy({ candidates: sh.remedies, object: warm.object, pick: null, still: sk.still }) };
  }
  api.event('reading', { source: r.source, grade: sk.lot.grade, lot: sk.lot.number });
  const reading = compose({ sk, r, chart, warm, sealed, line });
  await showReading(reading);
  return reading;
}

async function turnSky(sk, chart) {
  const el = await screen();
  const v = say(el, TURN.prompt);
  const r = ring({ natal: chart.natal });
  r.rotateTo(chart.natal);
  r.el.classList.add('fade');
  el.append(r.el);
  await v.done;
  r.el.classList.add('on');
  const swipe = hint(el, TURN.hint, 1800);
  const velocity = await r.drag();
  swipe.clear();
  api.event('turn');
  await r.spin(sk.tonight, velocity);
  r.light(sk.tonight);
  const p = r.pointOf(sk.tonight);
  flare(p.x, p.y, { r: 30 });
  vanish(v, 500);
  const tonight = say(el, `${TURN.tonight(sk.tonight)} ${TURN.forYou(sk.kind)}`, { cls: 'voice small', before: r.el, stagger: 1300 });
  await tonight.done;

  // The lot forms in the middle of the sky, bottom line first.
  const hex = hexagram(sk.lot);
  r.center.append(hex);
  for (const ln of hex.children) {
    await wait(420);
    ln.classList.add('on');
  }
  await wait(500);
  const [name] = LOTS[sk.lot.number];
  const caption = h('div.fade', {},
    h('div.meta', {}, `Lot ${sk.lot.number} · ${name}`),
    h('div.meta', {}, TURN.cast));
  el.append(caption);
  await wait(60);
  caption.classList.add('on');
  await wait(1400);
  await tap(el, { delay: 1200 });
}

/** Put the reading together: the rules' parts, the model's two slots, the guardian's word. */
export function compose({ sk, r, chart, warm, sealed, line }) {
  const block = r.block || sk.block;
  const [lotName, poem1, poem2] = LOTS[sk.lot.number];
  const g = GUARDIANS[chart.guardian];
  return {
    sealedDay: dayKey(sealed),
    dateLabel: `${MONTHS[sealed.m - 1]} ${sealed.d}`,
    line,
    lot: { ...sk.lot, name: lotName, poem: [poem1, poem2], gradeName: GRADES[sk.lot.grade], clause: GRADE_CLAUSES[sk.lot.grade] },
    block,
    blockName: BLOCK_NAMES[block] + (r.focus ? ` ${r.focus}` : ''),
    verdict: [BLOCK_LINES[block], WHY_NOW[sk.kind], r.line].filter(Boolean),
    special: sk.special && sk.special !== 'still' ? SPECIAL[sk.special] : null,
    still: sk.still,
    loosen: sk.loosen,
    loosenText: loosenLine(sk.loosen),
    remedy: r.remedy,
    foretold: r.foretold && warm.object ? READING.foretold(warm.object) : null,
    guardianLine: g.stand.replace('{block}', BLOCK_NAMES[block]),
    bija: g.bija,
    byChart: READING.byChart(chart.natal, sk.tonight, sk.kind),
    door: sk.door,
    shadow: sk.shadow,
    source: r.source,
  };
}

const cap = (s) => s[0].toUpperCase() + s.slice(1);

export async function showReading(rd, { review = false } = {}) {
  const el = await screen('scroll', 'reading');
  const parts = [];
  const add = (node) => { el.append(node); parts.push(node); return node; };

  add(h('div.meta', {}, `${READING.meta} · ${rd.dateLabel}`));
  add(h('div.lotline', {},
    hexagram(rd.lot, { small: true, shown: true }),
    h('div', {},
      h('div.meta', {}, `Lot ${rd.lot.number} · ${rd.lot.name}`),
      h('div.meta.red', {}, rd.lot.gradeName),
      h('div.note', {}, rd.lot.clause))));
  add(h('p.poem', {}, rd.lot.poem[0], h('br'), rd.lot.poem[1]));
  add(h('div.rule'));
  add(h('h1.blockname', {}, cap(rd.blockName)));
  add(h('p.verdict', {}, ...rd.verdict.map((s) => h('span', {}, s))));
  if (rd.special) add(h('p.special', {}, rd.special));
  add(h('div.meta', {}, READING.gives));
  add(h('p.gives', {}, rd.loosenText));
  add(h('div.rule'));
  add(h('div.bija-mark', {}, rd.bija));
  add(h('p.guardian', {}, rd.guardianLine));
  if (rd.still) add(h('p.special', {}, `${SPECIAL.still} ${READING.still}`));
  if (rd.foretold) add(h('p.foretold', {}, rd.foretold));
  const go = review ? null : add(h('button.btn', {}, REMEDIES[rd.remedy].verb));
  add(h('div.meta', { style: { marginTop: '6px', fontSize: '9px' } }, rd.byChart));
  add(h('div', { style: { height: '20px' } }));

  for (const p of parts) {
    await wait(p.tagName === 'DIV' && p.classList.contains('meta') ? 250 : 650);
    p.classList.add('on');
  }
  if (go) await clicked(go);
}
