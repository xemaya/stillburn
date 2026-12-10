import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as R from '../../web/js/rules.js';
import {
  LOTS, SHADOW_LINES, STARTERS, RESTATE_FALLBACK, BLOCK_LINES, GUARDIANS, WHY_NOW, BETWEEN, NIGHTS, KEPT_FOR,
  NIGHT_ASK, NIGHT_REPLY, ANSWERS, TONIGHT, GIFT, NIGHTLY, tonightLine,
} from '../../web/js/copy.js';
import { flagsCrisis } from '../../web/js/safety.js';

const c = (y, m, d) => ({ y, m, d });

test('mansions match the iOS app', () => {
  assert.equal(R.MANSIONS[R.mansionOf(c(2026, 12, 8))], 'basket');
  assert.equal(R.MANSIONS[R.mansionOf(c(2026, 12, 9))], 'ladle');
});

test('guardian follows the lunar year, not the calendar year', () => {
  assert.equal(R.chartOf(c(1984, 6, 1)).guardian, 'sahasrabhuja'); // rat
  assert.equal(R.chartOf(c(2000, 1, 15)).guardian, 'manjushri'); // still the rabbit year
  assert.equal(R.chartOf(c(2000, 2, 10)).guardian, 'samantabhadra'); // dragon
});

test('the worked example from the research casts Rising, a tight knot', () => {
  const lot = R.castLot({ yearBranch: 7, lunarMonth: 10, lunarDay: 20, natal: 3, matter: 5 });
  assert.equal(lot.number, 46);
  assert.equal(lot.moving, 3);
  assert.equal(lot.grade, 'tight');
});

test('all 64 lots can be cast, and each has a face', () => {
  const seen = new Set();
  for (let s = 0; s < 8; s++) for (let m = 0; m < 8; m++) {
    seen.add(R.castLot({ yearBranch: s, lunarMonth: 0, lunarDay: 0, natal: 0, matter: m }).number);
  }
  assert.equal(seen.size, 64);
  for (let n = 1; n <= 64; n++) assert.equal(LOTS[n].length, 3, `lot ${n}`);
});

test('the same matter on the same night is the same lot', () => {
  const args = { sealed: c(2026, 12, 8), natal: 4, line: 'Someone above you keeps taking credit, and you have gone quiet.' };
  assert.deepEqual(R.lotFor(args), R.lotFor({ ...args }));
});

test('the loosening night always falls on nights 2 to 7', () => {
  for (let natal = 0; natal < 27; natal++) {
    for (let d = 0; d < 360; d += 7) {
      for (const cls of ['hand', 'self', 'season', 'tie']) {
        const r = R.loosenNight({ natal, sealed: R.addDays(c(2026, 1, 1), d), cls });
        assert.ok(r.night >= 2 && r.night <= 7);
      }
    }
  }
});

test('every shadow has its lines, and every remedy pair is known', () => {
  for (const door of R.DOORS) {
    for (const s of R.SHADOWS[door]) {
      const k = `${door}/${s.key}`;
      assert.ok(SHADOW_LINES[k], k);
      assert.ok(STARTERS[k], k);
      assert.ok(R.BLOCK_NAMES[s.block], k);
      assert.ok(RESTATE_FALLBACK[s.block], k);
      assert.ok(BLOCK_LINES[s.block], k);
      for (const r of s.remedies) assert.ok(R.REMEDY_KEYS.includes(r), `${k} ${r}`);
    }
  }
  assert.ok(RESTATE_FALLBACK.drinker && BLOCK_LINES.drinker);
  for (const k of R.GUARDIAN_KEYS) assert.ok(GUARDIANS[k], k);
  for (const k of Object.keys(R.KIND_NAMES)) assert.ok(WHY_NOW[k], k);
});

test('remedy: still nights only light the lamp; the object she took wins when it fits', () => {
  assert.deepEqual(R.chooseRemedy({ candidates: ['burn', 'seal'], object: 'key', pick: 'burn', still: false }),
    { remedy: 'seal', foretold: true });
  assert.deepEqual(R.chooseRemedy({ candidates: ['burn', 'seal'], object: 'thread', pick: 'burn', still: false }),
    { remedy: 'burn', foretold: false });
  assert.equal(R.chooseRemedy({ candidates: ['burn', 'seal'], object: 'key', pick: null, still: true }).remedy, 'lamp');
});

test('no Chinese characters anywhere in the copy', () => {
  const all = JSON.stringify({ LOTS, SHADOW_LINES, STARTERS, RESTATE_FALLBACK, BLOCK_LINES, GUARDIANS, WHY_NOW });
  assert.ok(!/[⺀-鿿]/.test(all));
});

test('crisis check catches the gaps the review found, and leaves everyday talk alone', () => {
  for (const t of ['honestly kms', 'i want to unalive myself', "I don't want to be here anymore",
    'i dont want to live like this', 'I want to die', 'thinking about suicide']) {
    assert.ok(flagsCrisis(t), t);
  }
  for (const t of ['my boss is killing me with these deadlines', 'I want to dye my hair', 'I want to live abroad',
    'the skms team', 'i almost died laughing']) {
    assert.ok(!flagsCrisis(t), t);
  }
});

test('the night to act on: always one of nights 2 to 7, never a still night, never one the act keeps off', () => {
  for (let natal = 0; natal < 27; natal++) {
    for (let d = 0; d < 400; d += 3) {
      const sealed = R.addDays(c(2026, 1, 1), d);
      const nights = R.lampNights({ natal, sealed });
      for (const [act, rule] of Object.entries(R.ACT_NIGHTS)) {
        const p = R.whenToAct({ natal, sealed, act });
        assert.ok(p, `${natal} ${d} ${act}`);
        assert.ok(p.night >= 2 && p.night <= 7);
        assert.ok(!p.still && !rule.avoid.includes(p.kind));
        // The sutra's own night, the earliest of them, whenever one is open.
        const best = nights.find((x) => !x.still && !rule.avoid.includes(x.kind) && rule.best.includes(x.kind));
        if (best) assert.equal(p.night, best.night);
        assert.equal(p.best, Boolean(best));
        for (const k of p.keepOff) assert.ok(k.night < p.night && (k.still || rule.avoid.includes(k.kind)));
      }
    }
  }
});

test('no unknown act gets a night', () => {
  assert.equal(R.whenToAct({ natal: 3, sealed: c(2026, 12, 9), act: 'jump' }), null);
});

test('between two stars: the six pairs of the sutra, and a current for each, worded for her side only', () => {
  const pairs = new Set();
  for (let a = 0; a < 27; a++) {
    for (let b = 0; b < 27; b++) {
      const p = R.betweenOf(a, b);
      // Seen from the other side, the pair turns round.
      assert.deepEqual(R.betweenOf(b, a), { x: p.y, y: p.x });
      pairs.add([p.x, p.y].sort().join('/'));
      const cur = R.currentOf(p);
      assert.ok(BETWEEN.current[cur] && BETWEEN.stand[cur], cur);
    }
  }
  assert.deepEqual([...pairs].sort(),
    ['bloom/kin', 'breaking/ease', 'ebb/friend', 'echo/seed', 'edge/ripen', 'origin/origin']);
  assert.equal(R.currentOf({ x: 'bloom', y: 'kin' }), 'both');
  assert.equal(R.currentOf({ x: 'ebb', y: 'friend' }), 'fromHer');
  assert.equal(R.currentOf({ x: 'friend', y: 'ebb' }), 'toHer');
  // Nothing in it says what they think or will do, or whether to stay or go.
  const words = JSON.stringify(BETWEEN);
  assert.ok(!/\b(he|she|they) (will|would|think|feel|want)|\b(stay with|leave (him|her|them)|break up|walk away|let (him|her|them) go)\b/i.test(words));
  assert.ok(!/[⺀-鿿]/.test(words + JSON.stringify(NIGHTS) + JSON.stringify(KEPT_FOR)));
});

test('later nights: counted by the calendar, with the night it gives, the night to act, and the eves', () => {
  const sealed = { y: 2026, m: 12, d: 9 };
  const day = (n) => R.addDays(sealed, n - 1);
  const t3 = R.tonightOf({ natal: 19, sealed, today: day(3), loosen: 5, actDay: R.dayKey(day(4)), markDay: R.dayKey(day(4)) });
  assert.equal(t3.night, 3);
  assert.equal(t3.phase, 'before');
  assert.ok(t3.actEve && t3.markEve && !t3.act && !t3.gives && !t3.markToday);
  assert.equal(t3.kind, R.kindOfNight(19, day(3)));
  const t4 = R.tonightOf({ natal: 19, sealed, today: day(4), loosen: 4, actDay: R.dayKey(day(4)) });
  assert.ok(t4.act && t4.gives && !t4.actEve);
  // The mark is carried on the night to act only if it was drawn for that night.
  assert.ok(!/mark/.test(tonightLine(t4, { act: 'leave' })));
  const t4m = R.tonightOf({ natal: 19, sealed, today: day(4), loosen: 7, actDay: R.dayKey(day(4)), markDay: R.dayKey(day(4)) });
  assert.equal(tonightLine(t4m, { act: 'leave' }), 'Tonight is the night to go. Carry the mark with you.');
  assert.equal(t4.phase, 'gives');
  assert.equal(R.tonightOf({ natal: 19, sealed, today: day(6), loosen: 4 }).phase, 'after');
  // Nothing to act on, no mark: no eve.
  const t5 = R.tonightOf({ natal: 19, sealed, today: day(5), loosen: 7 });
  assert.ok(!t5.act && !t5.actEve && !t5.markEve);
  // The seventh night can be the night to act; the lamp says so, and asks whether it gave the night after.
  const t7 = R.tonightOf({ natal: 19, sealed, today: day(7), loosen: 5, actDay: R.dayKey(day(7)), markDay: R.dayKey(day(7)) });
  assert.ok(t7.night === 7 && t7.act && t7.markToday && t7.phase === 'after');
  assert.equal(tonightLine(t7, { act: 'speak' }), 'Tonight is the night to say it. Carry the mark with you.');
  assert.ok(NIGHTLY.tellMe && NIGHTLY.seventhPast.endsWith('Has it given?'));
});

test('later nights: every block has a question and three answers; every class and answer a word back', () => {
  for (const b of Object.keys(R.BLOCK_NAMES)) {
    const q = NIGHT_ASK[b];
    assert.ok(q && q.length === 4 && q[0].endsWith('?'), b);
    assert.ok(q.slice(1).every((a) => a.length <= 18), b);
  }
  const classes = new Set(Object.values(R.SHADOWS).flat().map((s) => s.cls));
  for (const c of classes) for (const a of ANSWERS) assert.ok(NIGHT_REPLY[c]?.[a], `${c}/${a}`);
  // What tonight is, for every kind and every flag: always something, never a should, never Chinese.
  const lines = [];
  for (const kind of Object.keys(R.KIND_NAMES)) {
    for (const still of [false, true]) {
      for (const gives of [false, true]) {
        for (const act of [false, true]) {
          for (const special of [null, 'diamond', 'sweetdew']) {
            const t = { kind, still, gives, act, special, actEve: !act, markEve: true, markToday: act };
            const line = tonightLine(t, { act: 'speak' });
            assert.ok(line.length > 10, JSON.stringify(t));
            lines.push(line);
          }
        }
      }
    }
  }
  const all = JSON.stringify([NIGHT_ASK, NIGHT_REPLY, TONIGHT.still, GIFT, NIGHTLY]) + lines.join(' ');
  assert.ok(!/[⺀-鿿]/.test(all));
  assert.ok(!/\bshould\b|\bundefined\b/i.test(all));
});
