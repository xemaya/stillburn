import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { startServer } from './helpers/server.js';
import { addDays, civilOf, dayKey } from '../../web/js/rules.js';

// The lamp waits for her through missed nights, however many (web/js/home.js lampState). It stops waiting
// only when another lamp is lit after LAPSE_DAYS untended: then it is closed as lapsed and tends no more.

let s;
before(async () => { s = await startServer({ env: { PREVIEW_FREE_LAMPS: '1' } }); });
after(() => s.close());

const now = civilOf(new Date(), 0);
const on = (n) => dayKey(addDays(now, n));
const body = { sealedDay: on(0), door: 'love', shadow: 'left', block: 'hollow', remedy: 'sendoff', lot: 3, grade: 'even', loosenNight: 5 };

/** A lamp lit today, then moved back as if lit `ago` days ago (the server checks the lighting day against now). */
async function litAgo(cookie, ago) {
  const { body: { id } } = await s.call('/api/lamp', { body, cookie });
  s.store.db.prepare('UPDATE lamps SET sealed_day = ? WHERE id = ?').run(on(-ago), id);
  s.store.db.prepare('UPDATE tends SET day = ? WHERE lamp_id = ?').run(on(-ago), id);
  return id;
}
const tend = (cookie, id, n) => s.call('/api/lamp/tend', { body: { id, day: on(n) }, cookie });

test('a lamp tended every few days is still tended past two weeks, and closes on its seventh night', async () => {
  const cookie = await s.join();
  const id = await litAgo(cookie, 16);
  const nights = [];
  for (const n of [-13, -10, -7, -4, -1, 0]) {
    const r = await tend(cookie, id, n);
    assert.equal(r.status, 200);
    nights.push(r.body.night);
  }
  assert.deepEqual(nights, [2, 3, 4, 5, 6, 7]);
  const c = await s.call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(0) }, cookie });
  assert.deepEqual([c.status, c.body], [200, { status: 'tied' }]);
});

test('the vow is returned however long after the seventh night she comes back', async () => {
  const cookie = await s.join();
  const id = await litAgo(cookie, 60);
  for (let n = -59; n <= -54; n++) await tend(cookie, id, n);
  const c = await s.call('/api/lamp/close', { body: { id, outcome: 'returned', day: on(0) }, cookie });
  assert.deepEqual([c.status, c.body], [200, { status: 'returned' }]);
});

test('a lamp left untended past the lapse, once another is lit, is closed as lapsed and tends no more', async () => {
  const cookie = await s.join();
  const old = await litAgo(cookie, 30);
  await tend(cookie, old, -28);
  // Still lit: it waits, and blocks another until it has gone untended for LAPSE_DAYS.
  assert.equal((await tend(cookie, old, -27)).status, 200);
  assert.equal((await s.call('/api/lamp/gift', { body: {}, cookie })).body.given, true);
  const next = await s.call('/api/lamp', { body, cookie });
  assert.equal(next.status, 201);
  const row = s.store.db.prepare('SELECT status FROM lamps WHERE id = ?').get(old);
  assert.equal(row.status, 'lapsed');
  const r = await tend(cookie, old, 0);
  assert.deepEqual([r.status, r.body], [409, { error: 'lapsed' }]);
});
