// Probe the real server code in-process (in-memory store, no model), read-only for the repo.
import http from 'node:http';
const REPO = process.argv[2];
const { openStore } = await import(`${REPO}/server/src/store.js`);
const { createApp, newInviteCode } = await import(`${REPO}/server/src/app.js`);
const { configFrom } = await import(`${REPO}/server/src/config.js`);
const { civilOf, dayKey, addDays } = await import(`${REPO}/web/js/rules.js`);
const { AI_NOTICE } = await import(`${REPO}/web/js/copy.js`);

const store = openStore(':memory:');
const llm = { configured: false, model: 'off', async chatJSON() { return { ok: false, reason: 'off' }; } };
const cfg = configFrom({ PREVIEW_FREE_LAMPS: process.env.GIFT || '0' });
const server = http.createServer(createApp({ store, llm, cfg }));
await new Promise((r) => server.listen(0, 'localhost', r));
const base = `http://localhost:${server.address().port}`;
const host = new URL(base).host;

async function call(path, { method = 'POST', body, raw, headers = {}, ct = true } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { ...(body !== undefined && ct ? { 'content-type': 'application/json' } : {}), ...headers },
    body: raw !== undefined ? raw : body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let parsed = text;
  try { parsed = text ? JSON.parse(text) : null; } catch {}
  return { status: res.status, body: parsed, setCookie: res.headers.get('set-cookie'), cache: res.headers.get('cache-control'), ctype: res.headers.get('content-type') };
}
const show = (label, r) => console.log(label.padEnd(58), r.status, JSON.stringify(r.body), r.setCookie ? `| set-cookie: ${r.setCookie.replace(/sb_session=[^;]+/, 'sb_session=<token>')}` : '');

const code = store.createInvite({ code: newInviteCode(), maxUses: 3 }).code;
show('health', await call('/api/health', { method: 'GET' }));
show('GET /api/me no auth', await call('/api/me', { method: 'GET' }));
show('GET /api/nope no auth', await call('/api/nope', { method: 'GET' }));
show('session no content-type', await call('/api/session', { raw: JSON.stringify({ invite: code }) }));
show('session bad json', await call('/api/session', { raw: '{nope', headers: { 'content-type': 'application/json' } }));
show('session wrong code', await call('/api/session', { body: { invite: 'AAAA-BBBB' } }));
show('session foreign origin', await call('/api/session', { body: { invite: code }, headers: { origin: 'https://evil.example' } }));
show('session origin "null"', await call('/api/session', { body: { invite: code }, headers: { origin: 'null' } }));
const s = await call('/api/session', { body: { invite: code.toLowerCase().replace('-', ' ') } });
show('session ok (lowercase, space)', s);
const token = s.setCookie.match(/sb_session=([^;]+)/)[1];
console.log('token length', token.length, 'charset ok', /^[A-Za-z0-9_-]+$/.test(token));
const B = { authorization: `Bearer ${token}` };
show('session again with bearer', await call('/api/session', { body: {}, headers: B }));
show('session again with cookie', await call('/api/session', { body: {}, headers: { cookie: `sb_session=${token}` } }));
show('session same-origin Origin', await call('/api/session', { body: {}, headers: { ...B, origin: base } }));
const me = await call('/api/me', { method: 'GET', headers: B });
show('me', me);
console.log('cache-control on api', me.cache, '| content-type', me.ctype);
show('GET /api/nope with auth', await call('/api/nope', { method: 'GET', headers: B }));
show('GET /api/restate with auth', await call('/api/restate', { method: 'GET', headers: B }));
show('bearer garbage', await call('/api/me', { method: 'GET', headers: { authorization: 'Bearer nope' } }));
show('bearer garbage + good cookie', await call('/api/me', { method: 'GET', headers: { authorization: 'Bearer nope', cookie: `sb_session=${token}` } }));

// profile
show('profile ok', await call('/api/profile', { body: { mansion: 0, guardian: 'acala' }, headers: B }));
show('profile mansion 27', await call('/api/profile', { body: { mansion: 27, guardian: 'acala' }, headers: B }));
show('profile mansion "3"', await call('/api/profile', { body: { mansion: '3', guardian: 'acala' }, headers: B }));
// consent
show('consent wrong version', await call('/api/consent', { body: { version: 'x', ai: true, health: true }, headers: B }));
show('consent ok', await call('/api/consent', { body: { version: AI_NOTICE.version, ai: true, health: true }, headers: B }));
// restate shapes
const today = dayKey(civilOf(new Date()));
show('restate too short', await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'x' }, headers: B }));
show('restate bad door', await call('/api/restate', { body: { door: 'school', shadow: 'above', text: 'hello there' }, headers: B }));
show('restate door "constructor"', await call('/api/restate', { body: { door: 'constructor', shadow: 'above', text: 'hello there' }, headers: B }));
const r1 = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: B });
show('restate (model off)', r1);
show('restate probe missing answer', await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'hello there', probe: { question: 'Q?' } }, headers: B }));
show('restate crisis', await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'I want to kill myself' }, headers: B }));
show('restate decline', await call('/api/restate', { body: { door: 'family', shadow: 'season', text: "Lately at home, all I think about is whether my mom's surgery will go well" }, headers: B }));
// reading shapes
const rd = { door: 'work', shadow: 'above', grade: 'tight', line: 'The one above you takes your work.', text: 'my manager took my project', object: 'paper', still: false, matter: r1.body.matter };
show('reading (model off)', await call('/api/reading', { body: rd, headers: B }));
show('reading object null still true', await call('/api/reading', { body: { ...rd, object: null, still: true, grade: 'drawn' }, headers: B }));
show('reading grade "toString"', await call('/api/reading', { body: { ...rd, grade: 'toString' }, headers: B }));
show('reading crisis', await call('/api/reading', { body: { ...rd, text: 'I want to kill myself' }, headers: B }));
show('reading missing still', await call('/api/reading', { body: { ...rd, still: undefined }, headers: B }));
// lamps
const sealed = civilOf(new Date(), 0);
const on = (n) => dayKey(addDays(sealed, n));
const L = { sealedDay: on(0), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'burn', lot: 46, grade: 'tight', loosenNight: 5, matter: r1.body.matter };
show('lamp sealedDay +3 (far)', await call('/api/lamp', { body: { ...L, sealedDay: on(3) }, headers: B }));
show('lamp block "constructor" grade "valueOf"', await call('/api/lamp', { body: { ...L, block: 'constructor', grade: 'valueOf' }, headers: B }));
const lamp = (await call('/api/me', { method: 'GET', headers: B })).body.lamps[0];
console.log('stored junk lamp?', JSON.stringify(lamp));
// tend a lit lamp forward past 7
const id = lamp.id;
for (let n = 1; n <= 7; n++) show(`tend day +${n}`, await call('/api/lamp/tend', { body: { id, day: on(n) }, headers: B }));
show('tend day +3 (backwards)', await call('/api/lamp/tend', { body: { id, day: on(3) }, headers: B }));
show('tend day +15', await call('/api/lamp/tend', { body: { id, day: on(15) }, headers: B }));
show('close tied day +6 (before last tend)', await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(5) }, headers: B }));
show('close tied same day as 7th tend', await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(6) }, headers: B }));
show('tend a closed lamp', await call('/api/lamp/tend', { body: { id, day: on(8) }, headers: B }));
show('me after', await call('/api/me', { method: 'GET', headers: B }));
show('lamp/gift (switch off)', await call('/api/lamp/gift', { body: {}, headers: B }));
show('iap/verify (purchases off)', await call('/api/iap/verify', { body: { signedTransaction: 'x' }, headers: B }));
show('apple/notifications (off)', await call('/api/apple/notifications', { body: { signedPayload: 'x' } }));
// events
show('event unknown', await call('/api/event', { body: { name: 'nope' }, headers: B }));
show('event "constructor" no props', await call('/api/event', { body: { name: 'constructor' }, headers: B }));
show('event "constructor" with props', await call('/api/event', { body: { name: 'constructor', props: { a: 1 } }, headers: B }));
show('event "__proto__" with props', await call('/api/event', { body: { name: '__proto__', props: { a: 1 } }, headers: B }));
show('event take, extra + long + space', await call('/api/event', { body: { name: 'take', props: { object: 'key', switched: true, text: 'my secret', x: 1 } }, headers: B }));
show('event door with string with space', await call('/api/event', { body: { name: 'door', props: { door: 'my door', hit: 'true' } }, headers: B }));
console.log('events', JSON.stringify(store.db.prepare('SELECT user_id IS NULL AS untied, name, props FROM events ORDER BY id').all()));
// logout without content-type
show('logout without body', await call('/api/logout', { headers: B }));
show('me after logout', await call('/api/me', { method: 'GET', headers: B }));
// static
const st = await fetch(base + '/privacy.html');
console.log('static /privacy.html', st.status, st.headers.get('content-type'));
console.log('server civil day (TZ=' + (process.env.TZ || 'system') + ')', dayKey(civilOf(new Date(), 0)), 'phone-style day', dayKey(civilOf(new Date())));
server.close(); store.close();
