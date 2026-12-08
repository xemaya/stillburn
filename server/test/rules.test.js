import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as R from '../../web/js/rules.js';
import { LOTS, SHADOW_LINES, STARTERS, RESTATE_FALLBACK, BLOCK_LINES, GUARDIANS, WHY_NOW } from '../../web/js/copy.js';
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
