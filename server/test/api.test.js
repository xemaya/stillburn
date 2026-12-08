import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { openStore } from '../src/store.js';
import { createApp } from '../src/app.js';
import { configFrom } from '../src/config.js';
import { civilOf, dayKey, addDays } from '../../web/js/rules.js';

// A stand-in model: answers by which job is asked, or fails on demand.
const fake = { mode: 'ok', calls: 0 };
const llm = {
  configured: true,
  model: 'fake',
  async chatJSON({ system }) {
    fake.calls++;
    if (fake.mode === 'down') return { ok: false, reason: 'network' };
    if (system.includes('the listener')) {
      return { ok: true, data: { line: 'The one above you takes your work into rooms you are not in, and you have gone quiet.', need_more: false, probe: null, is_crisis: false } };
    }
    return { ok: true, data: { focus: 'On your project', line: 'He will see his mistake soon.', remedy: 'burn', emotion: 'anger', is_crisis: false } };
  },
};

let server;
let base;
let store;

before(async () => {
  store = openStore(':memory:');
  store.createInvite({ code: 'TEST-CODE', maxUses: 2 });
  const cfg = configFrom({ LIMIT_READING: '2' });
  server = http.createServer(createApp({ store, llm, cfg }));
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => {
  server.close();
  store.close();
});

async function call(path, { method = 'POST', body, cookie, headers = {} } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(cookie ? { cookie } : {}), ...headers },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null, setCookie: res.headers.get('set-cookie') };
}

let cookie;

test('no session, no model', async () => {
  const r = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'my boss' } });
  assert.equal(r.status, 401);
});

test('a wrong invitation is refused', async () => {
  const r = await call('/api/session', { body: { invite: 'NOPE-NOPE' } });
  assert.equal(r.status, 403);
});

test('an invitation opens an anonymous account, kept in an httpOnly cookie', async () => {
  const r = await call('/api/session', { body: { invite: 'test code' } });
  assert.equal(r.status, 201);
  assert.match(r.setCookie, /HttpOnly/);
  assert.match(r.setCookie, /SameSite=Lax/);
  cookie = r.setCookie.split(';')[0];
  const me = await call('/api/me', { method: 'GET', cookie });
  assert.equal(me.status, 200);
  assert.equal(me.body.user.id, r.body.user.id);
});

test('a post from another site is refused', async () => {
  const r = await call('/api/profile', { body: { mansion: 3, guardian: 'acala' }, cookie, headers: { origin: 'https://evil.example' } });
  assert.equal(r.status, 403);
});

test('only the derived chart is accepted as a profile', async () => {
  assert.equal((await call('/api/profile', { body: { mansion: 3, guardian: 'acala' }, cookie })).status, 200);
  assert.equal((await call('/api/profile', { body: { mansion: 30, guardian: 'acala' }, cookie })).status, 400);
  assert.equal((await call('/api/profile', { body: { birth: '1996-03-14' }, cookie })).status, 400);
});

test('restatement comes from the model, checked', async () => {
  const r = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work into meetings as his.' }, cookie });
  assert.equal(r.status, 200);
  assert.equal(r.body.source, 'model');
  assert.match(r.body.line, /^The one above you/);
});

test('crisis words never reach the model', async () => {
  const before = fake.calls;
  const r = await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'honestly i want to unalive myself' }, cookie });
  assert.deepEqual(r.body, { crisis: true });
  assert.equal(fake.calls, before);
});

test('the reading drops a line that predicts what someone else will do, and keeps the rest', async () => {
  const r = await call('/api/reading', {
    body: { door: 'work', shadow: 'above', grade: 'tight', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'paper', still: false },
    cookie,
  });
  assert.equal(r.status, 200);
  assert.equal(r.body.focus, 'on your project');
  assert.equal(r.body.line, null);
  assert.equal(r.body.remedy, 'burn');
  assert.equal(r.body.foretold, true);
});

test('when the model is down, prewritten lines still arrive', async () => {
  fake.mode = 'down';
  const r = await call('/api/reading', {
    body: { door: 'work', shadow: 'above', grade: 'drawn', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'lamp', still: true },
    cookie,
  });
  fake.mode = 'ok';
  assert.equal(r.body.source, 'template');
  assert.equal(r.body.block, 'drinker');
  assert.equal(r.body.remedy, 'lamp');
});

test('readings are limited per day', async () => {
  const r = await call('/api/reading', {
    body: { door: 'work', shadow: 'above', grade: 'tight', line: 'x y z', text: 'x y z', object: null, still: false },
    cookie,
  });
  assert.equal(r.status, 429);
});

test('a lamp keeps no words, and is tended once a night', async () => {
  const sealed = civilOf(new Date(), 0);
  const lamp = await call('/api/lamp', {
    body: { sealedDay: dayKey(sealed), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'burn', lot: 46, grade: 'tight', loosenNight: 5, line: 'secret words' },
    cookie,
  });
  assert.equal(lamp.status, 201);
  const row = store.db.prepare('SELECT * FROM lamps WHERE id = ?').get(lamp.body.id);
  assert.ok(!JSON.stringify(row).includes('secret'));
  const t1 = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 1)) }, cookie });
  assert.equal(t1.body.night, 2);
  const again = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 1)) }, cookie });
  assert.equal(again.body.already, true);
  const skip = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 3)) }, cookie });
  assert.deepEqual(skip.body, { night: 3, missed: true });
});

test('events keep only enumerated props', async () => {
  await call('/api/event', { body: { name: 'take', props: { object: 'key', switched: true, text: 'my secret' } }, cookie });
  const row = store.db.prepare("SELECT props FROM events WHERE name = 'take'").get();
  assert.deepEqual(JSON.parse(row.props), { object: 'key', switched: true });
});

test('static files cannot escape the web folder', async () => {
  const res = await fetch(`${base}/%2e%2e/server/src/app.js`);
  assert.equal(res.status, 404);
  const ok = await fetch(`${base}/js/rules.js`);
  assert.equal(ok.status, 200);
  assert.match(ok.headers.get('content-security-policy'), /script-src 'self'/);
});

test('logout ends the session', async () => {
  await call('/api/logout', { body: {}, cookie });
  assert.equal((await call('/api/me', { method: 'GET', cookie })).status, 401);
});
