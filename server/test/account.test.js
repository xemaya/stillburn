// The account, and what she agreed to: the notice before her words go to the model.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { openStore } from '../src/store.js';
import { startServer } from './helpers/server.js';

test('a new provider named on the notice asks her again; until she answers, the prewritten lines', async () => {
  const store = openStore(':memory:');
  const a = await startServer({ store, env: { LLM_PROVIDER_NAME: 'First Model Co' } });
  const cookie = await a.join();
  assert.equal((await a.call('/api/me', { method: 'GET', cookie })).body.ai.provider, 'First Model Co');
  await a.agree(cookie);
  assert.equal((await a.restate(cookie)).body.source, 'model');
  await a.close();

  // The same accounts, with the model now coming from someone else.
  const b = await startServer({ store, env: { LLM_PROVIDER_NAME: 'Second Model Co' } });
  const me = await b.call('/api/me', { method: 'GET', cookie });
  assert.equal(me.body.ai.provider, 'Second Model Co');
  assert.deepEqual([me.body.consent.provider, me.body.consent.current, me.body.consent.granted], ['First Model Co', false, false]);
  const before = b.llm.calls;
  assert.equal((await b.restate(cookie)).body.source, 'template');
  assert.equal(b.llm.calls, before);
  const again = await b.agree(cookie);
  assert.deepEqual([again.body.consent.provider, again.body.consent.granted], ['Second Model Co', true]);
  assert.equal((await b.restate(cookie)).body.source, 'model');
  await b.close();
  store.close();
});

test('she can take it back, and from then on the model is not asked', async () => {
  const s = await startServer();
  const cookie = await s.join();
  await s.agree(cookie);
  assert.equal((await s.restate(cookie)).body.source, 'model');
  const off = await s.agree(cookie, false, false);
  assert.equal(off.body.consent.granted, false);
  const before = s.llm.calls;
  const r = await s.restate(cookie);
  assert.equal(r.body.source, 'template');
  const reading = await s.call('/api/reading', {
    body: { door: 'work', shadow: 'above', grade: 'tight', line: r.body.line, text: 'my manager took my project', object: null, still: false, matter: r.body.matter },
    cookie,
  });
  assert.equal(reading.body.source, 'template');
  assert.equal(s.llm.calls, before);
  // Her answers are all kept, the latest last: proof of what she agreed to, and when she stopped.
  const rows = s.store.db.prepare('SELECT ai, health FROM consents ORDER BY id').all();
  assert.deepEqual(rows.map((x) => [x.ai, x.health]), [[1, 1], [0, 0]]);
  await s.close();
});

test('that the help page was shown is counted, never tied to her account', async () => {
  const s = await startServer();
  const cookie = await s.join();
  await s.call('/api/event', { body: { name: 'crisis', props: { where: 'phone' } }, cookie });
  await s.call('/api/event', { body: { name: 'door', props: { door: 'work', hit: true } }, cookie });
  const rows = s.store.db.prepare('SELECT name, user_id FROM events ORDER BY id').all();
  assert.deepEqual(rows.find((x) => x.name === 'crisis').user_id, null);
  assert.notEqual(rows.find((x) => x.name === 'door').user_id, null);
  await s.close();
});
