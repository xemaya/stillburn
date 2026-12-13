import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { openStore } from '../src/store.js';
import { createApp, MATTER_LIMITS } from '../src/app.js';
import { configFrom } from '../src/config.js';
import { civilOf, dayKey, addDays } from '../../web/js/rules.js';
import { AI_NOTICE } from '../../web/js/copy.js';

// A stand-in model: answers by which job is asked, or fails on demand.
const SORTED = { decline: 'none', route: 'knot', act: null, occasion: false, occasion_in_days: null };
const fake = { mode: 'ok', calls: 0, restate: null, reading: null, lastUser: '' };
const llm = {
  configured: true,
  model: 'fake',
  async chatJSON({ job, user }) {
    fake.calls++;
    fake.lastUser = user;
    if (fake.mode === 'down') return { ok: false, reason: 'network' };
    if (job === 'restate') {
      return { ok: true, data: fake.restate || { line: 'The one above you takes your work into rooms you are not in, and you have gone quiet.', need_more: false, probe: null, ...SORTED, is_crisis: false } };
    }
    return { ok: true, data: fake.reading || { focus: 'On your project', line: 'He will see his mistake soon.', remedy: 'burn', emotion: 'anger', is_crisis: false } };
  },
};

const READINGS_PER_DAY = 4;
let readingsSoFar = 0;
let server;
let base;
let store;

before(async () => {
  store = openStore(':memory:');
  store.createInvite({ code: 'TEST-CODE', maxUses: 2 });
  const cfg = configFrom({ LIMIT_READING: String(READINGS_PER_DAY), PREVIEW_FREE_LAMPS: '1' });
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
const today = dayKey(civilOf(new Date(), 0));
const askReading = (body) => {
  readingsSoFar++;
  return call('/api/reading', { body, cookie });
};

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

test('a revoked invitation opens nothing', async () => {
  store.createInvite({ code: 'GONE-CODE', maxUses: 5 });
  assert.equal(store.revokeInvite('GONE-CODE'), true);
  assert.equal(store.revokeInvite('NONE-SUCH'), false);
  const r = await call('/api/session', { body: { invite: 'GONE-CODE' } });
  assert.equal(r.status, 403);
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

test('without both agreements her words never reach the model, and each answer is kept with its version and time', async () => {
  const me = await call('/api/me', { method: 'GET', cookie });
  assert.equal(me.body.consent, null);
  assert.deepEqual(me.body.ai, { on: true, provider: null, version: AI_NOTICE.version });
  const text = 'The one above me takes my work into meetings as his.';
  const before = fake.calls;
  const r = await call('/api/restate', { body: { door: 'work', shadow: 'above', text, today }, cookie });
  assert.equal(r.body.source, 'template');
  // An old notice can't be answered, and one agreement alone is not enough.
  assert.equal((await call('/api/consent', { body: { version: 'ai-2000-01-01', ai: true, health: true }, cookie })).status, 409);
  assert.equal((await call('/api/consent', { body: { version: AI_NOTICE.version, ai: 'yes', health: true }, cookie })).status, 400);
  const half = await call('/api/consent', { body: { version: AI_NOTICE.version, ai: true, health: false }, cookie });
  assert.equal(half.body.consent.granted, false);
  const still = await call('/api/restate', { body: { door: 'work', shadow: 'above', text, today }, cookie });
  assert.equal(still.body.source, 'template');
  assert.equal(fake.calls, before);
  const yes = await call('/api/consent', { body: { version: AI_NOTICE.version, ai: true, health: true }, cookie });
  assert.deepEqual([yes.body.consent.granted, yes.body.consent.version], [true, AI_NOTICE.version]);
  const rows = store.db.prepare('SELECT version, ai, health, at FROM consents ORDER BY id').all();
  assert.deepEqual(rows.map((x) => [x.version, x.ai, x.health]), [[AI_NOTICE.version, 1, 0], [AI_NOTICE.version, 1, 1]]);
  assert.ok(Math.abs(rows[1].at - Date.now()) < 60_000);
});

test('restatement comes from the model, checked, with her own day and a matter to belong to', async () => {
  const r = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work into meetings as his.', today }, cookie });
  assert.equal(r.status, 200);
  assert.equal(r.body.source, 'model');
  assert.match(r.body.line, /^The one above you/);
  assert.equal(r.body.route, 'knot');
  assert.match(r.body.matter, /^[0-9a-f-]{36}$/);
  assert.match(fake.lastUser, /^Today is \w+day, \d+ \w+ \d{4}\./);
});

test('a matter has the model at most three times for its restatement, then the prewritten line', async () => {
  const body = { door: 'work', shadow: 'above', text: 'The one above me takes my work into meetings as his.', today };
  const first = await call('/api/restate', { body, cookie });
  const sources = [first.body.source];
  for (let i = 1; i <= MATTER_LIMITS.restate; i++) {
    const r = await call('/api/restate', { body: { ...body, matter: first.body.matter, rejected: [`not it ${i}`] }, cookie });
    assert.equal(r.body.matter, first.body.matter);
    sources.push(r.body.source);
  }
  assert.deepEqual(sources, ['model', 'model', 'model', 'template']);
  // Someone else's matter id is not hers: it starts a new matter.
  const other = await call('/api/restate', { body: { ...body, matter: '00000000-0000-0000-0000-000000000000' }, cookie });
  assert.notEqual(other.body.matter, first.body.matter);
});

test('the guardian\'s plan comes back checked: "when" needs an act, and an occasion a day it can trust', async () => {
  const base = { line: 'You have decided to go, and every day you do not say it weighs more.', need_more: false, probe: null, is_crisis: false };
  fake.restate = { ...base, ...SORTED, route: 'when', act: 'leave', occasion: true, occasion_in_days: 3 };
  const a = await call('/api/restate', { body: { door: 'work', shadow: 'within', text: 'I keep putting off telling my manager I quit', today }, cookie });
  assert.deepEqual([a.body.route, a.body.act, a.body.occasion, a.body.occasionInDays], ['when', 'leave', true, 3]);
  fake.restate = { ...base, ...SORTED, route: 'when', act: null, occasion: false, occasion_in_days: 4 };
  const b = await call('/api/restate', { body: { door: 'work', shadow: 'within', text: 'I keep putting off telling my manager I quit', today }, cookie });
  assert.deepEqual([b.body.route, b.body.act, b.body.occasion, b.body.occasionInDays], ['knot', null, false, null]);
  fake.restate = null;
  const row = store.db.prepare('SELECT route, restates FROM matters WHERE id = ?').get(a.body.matter);
  assert.deepEqual({ ...row }, { route: 'when', restates: 1 });
});

test('crisis words never reach the model', async () => {
  const before = fake.calls;
  const r = await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'honestly i want to unalive myself' }, cookie });
  assert.equal(r.body.crisis, true);
  assert.equal(fake.calls, before);
});

test('every crisis is counted once, with no account, where it was caught', async () => {
  const crises = () => store.db.prepare("SELECT user_id, props FROM events WHERE name = 'crisis' ORDER BY id").all();
  const seen = crises().length;
  // The server's own words list, before the model: what she told, and the line she confirmed.
  await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'I want to kill myself', today }, cookie });
  const listed = await call('/api/reading', { body: { door: 'myself', shadow: 'fear', grade: 'even', line: 'You said you want to kill yourself.', text: 'x y z', object: null, still: false }, cookie });
  assert.equal(listed.body.crisis, true);
  // The model, when the words list missed it. The phone counts neither: it counts only what it caught.
  fake.restate = { line: '', need_more: false, probe: null, ...SORTED, is_crisis: true };
  const said = await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'I have been giving my things away and writing letters to everyone', today }, cookie });
  fake.restate = null;
  assert.equal(said.body.crisis, true);
  fake.reading = { focus: '', line: '', remedy: 'burn', emotion: 'other', is_crisis: true };
  const read = await askReading({ door: 'myself', shadow: 'fear', grade: 'even', line: 'x y z', text: 'x y z', object: null, still: false });
  fake.reading = null;
  assert.equal(read.body.crisis, true);
  const counted = crises().slice(seen);
  assert.deepEqual(counted.map((e) => JSON.parse(e.props).where), ['restate-server', 'reading-server', 'restate-model', 'reading-model']);
  assert.ok(counted.every((e) => e.user_id === null));
});

test('a question about how an illness will turn out never reaches the model, and why is not kept', async () => {
  const before = fake.calls;
  const r = await call('/api/restate', { body: { door: 'family', shadow: 'season', text: "Lately at home, all I think about is whether my mom's surgery will go well", today }, cookie });
  assert.equal(r.body.decline, 'health');
  assert.equal(fake.calls, before);
  const row = store.db.prepare('SELECT * FROM matters WHERE id = ?').get(r.body.matter);
  assert.equal(row.declined, 1);
  assert.ok(!JSON.stringify(row).includes('health'));
  const ev = store.db.prepare("SELECT props FROM events WHERE name = 'decline' ORDER BY id DESC").get();
  assert.deepEqual(JSON.parse(ev.props), { where: 'server' });
});

test('the model can turn a matter away too', async () => {
  fake.restate = { line: '', need_more: false, probe: null, ...SORTED, decline: 'legal', is_crisis: false };
  const r = await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: "I'm afraid that the hearing next week goes against me", today }, cookie });
  fake.restate = null;
  assert.equal(r.body.decline, 'legal');
  assert.equal(r.body.source, 'model');
});

test('the reading drops a line that predicts what someone else will do, and keeps the rest', async () => {
  const r = await askReading({ door: 'work', shadow: 'above', grade: 'tight', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'paper', still: false });
  assert.equal(r.status, 200);
  assert.equal(r.body.focus, 'on your project');
  assert.equal(r.body.line, null);
  assert.equal(r.body.remedy, 'burn');
  assert.equal(r.body.foretold, true);
  // Asked again for the same matter: the prewritten reading, not the model again.
  const again = await askReading({ door: 'work', shadow: 'above', grade: 'tight', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'paper', still: false, matter: r.body.matter });
  assert.equal(again.body.source, 'template');
  assert.equal(again.body.matter, r.body.matter);
});

test('when the model is down, prewritten lines still arrive', async () => {
  fake.mode = 'down';
  const r = await askReading({ door: 'work', shadow: 'above', grade: 'drawn', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'lamp', still: true });
  fake.mode = 'ok';
  assert.equal(r.body.source, 'template');
  assert.equal(r.body.block, 'drinker');
  assert.equal(r.body.remedy, 'lamp');
});

test('readings are limited per day', async () => {
  while (readingsSoFar < READINGS_PER_DAY) {
    assert.equal((await askReading({ door: 'work', shadow: 'above', grade: 'tight', line: 'x y z', text: 'x y z', object: null, still: false })).status, 200);
  }
  const r = await askReading({ door: 'work', shadow: 'above', grade: 'tight', line: 'x y z', text: 'x y z', object: null, still: false });
  assert.equal(r.status, 429);
});

test('a lamp keeps no words, remembers its matter, and is tended once a night', async () => {
  const sealed = civilOf(new Date(), 0);
  const m = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, cookie });
  const lamp = await call('/api/lamp', {
    body: { sealedDay: dayKey(sealed), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'burn', lot: 46, grade: 'tight', loosenNight: 5, line: 'secret words', matter: m.body.matter },
    cookie,
  });
  assert.equal(lamp.status, 201);
  const row = store.db.prepare('SELECT * FROM lamps WHERE id = ?').get(lamp.body.id);
  assert.ok(!JSON.stringify(row).includes('secret'));
  assert.equal(row.matter_id, m.body.matter);
  const t1 = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 1)) }, cookie });
  assert.equal(t1.body.night, 2);
  const again = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 1)) }, cookie });
  assert.equal(again.body.already, true);
  const skip = await call('/api/lamp/tend', { body: { id: lamp.body.id, day: dayKey(addDays(sealed, 3)) }, cookie });
  assert.deepEqual(skip.body, { night: 3, missed: true });
});

test('one lamp burns at a time, and past the free one the next must be bought (or, in the preview, given)', async () => {
  const sealed = civilOf(new Date(), 0);
  const on = (n) => dayKey(addDays(sealed, n));
  const body = { sealedDay: on(0), door: 'love', shadow: 'left', block: 'hollow', remedy: 'sendoff', lot: 3, grade: 'even', loosenNight: 5 };
  const wallet = async () => (await call('/api/me', { method: 'GET', cookie })).body.wallet;
  assert.deepEqual(await wallet(), {
    balance: 0, free: 1, bought: 0, refunded: 0, given: 0, used: 1,
    products: ['stillburn.lamp.one', 'stillburn.lamp.three'], purchases: false, gift: true,
  });
  // The first still burns.
  assert.deepEqual((await call('/api/lamp', { body, cookie })).body, { error: 'lit' });
  const [first] = (await call('/api/me', { method: 'GET', cookie })).body.lamps;
  for (let n = 4; n <= 7; n++) await call('/api/lamp/tend', { body: { id: first.id, day: on(n) }, cookie });
  assert.equal((await call('/api/lamp/close', { body: { id: first.id, outcome: 'tied', day: on(7) }, cookie })).status, 200);
  // Nothing burns now, and nothing is left: the reading and the lamp both wait for one.
  const r = await call('/api/lamp', { body, cookie });
  assert.deepEqual([r.status, r.body], [402, { error: 'lamp' }]);
  const reading = await call('/api/reading', { body: { door: 'love', shadow: 'left', grade: 'even', line: 'x y z', text: 'x y z', object: null, still: false }, cookie });
  assert.deepEqual([reading.status, reading.body], [402, { error: 'lamp' }]);
  // Never in front of the help page.
  const help = await call('/api/reading', { body: { door: 'love', shadow: 'left', grade: 'even', line: 'x y z', text: 'I want to kill myself', object: null, still: false }, cookie });
  assert.deepEqual(help.body, { crisis: true });
  // The preview gives one, and only when there is none.
  const gift = await call('/api/lamp/gift', { body: {}, cookie });
  assert.deepEqual([gift.body.given, gift.body.wallet.balance, gift.body.wallet.given], [true, 1, 1]);
  assert.equal((await call('/api/lamp/gift', { body: {}, cookie })).body.given, false);
  assert.equal((await wallet()).balance, 1);
});

test('a lamp is returned or tied only after its seventh night, and only once', async () => {
  const sealed = civilOf(new Date(), 0);
  const lamp = await call('/api/lamp', {
    body: { sealedDay: dayKey(sealed), door: 'love', shadow: 'left', block: 'hollow', remedy: 'sendoff', lot: 3, grade: 'even', loosenNight: 5 },
    cookie,
  });
  const id = lamp.body.id;
  const on = (n) => dayKey(addDays(sealed, n));
  assert.equal((await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(1) }, cookie })).status, 409);
  for (let n = 1; n <= 6; n++) await call('/api/lamp/tend', { body: { id, day: on(n) }, cookie });
  // "It has" is returned the night after the seventh, not on it.
  assert.equal((await call('/api/lamp/close', { body: { id, outcome: 'returned', day: on(6) }, cookie })).status, 400);
  assert.equal((await call('/api/lamp/close', { body: { id, outcome: 'sold', day: on(7) }, cookie })).status, 400);
  assert.equal((await call('/api/lamp/close', { body: { id: 'nope', outcome: 'tied', day: on(7) }, cookie })).status, 404);
  const ok = await call('/api/lamp/close', { body: { id, outcome: 'returned', day: on(7) }, cookie });
  assert.deepEqual(ok.body, { status: 'returned' });
  const twice = await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(8) }, cookie });
  assert.deepEqual(twice.body, { status: 'returned', already: true });
  const row = store.db.prepare('SELECT status, closed_day FROM lamps WHERE id = ?').get(id);
  assert.deepEqual({ ...row }, { status: 'returned', closed_day: on(7) });
});

test('events keep only enumerated props', async () => {
  await call('/api/event', { body: { name: 'take', props: { object: 'key', switched: true, text: 'my secret' } }, cookie });
  const row = store.db.prepare("SELECT props FROM events WHERE name = 'take'").get();
  assert.deepEqual(JSON.parse(row.props), { object: 'key', switched: true });
});

test('the haze and the eyes are no longer events: the guardian appears by its own light', async () => {
  for (const name of ['wipe', 'eyes']) {
    const res = await call('/api/event', { body: { name }, cookie });
    assert.equal(res.status, 400);
  }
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
