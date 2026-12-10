// Every response shape a native client meets, captured from the real server code (in-process,
// in-memory store, a scripted stand-in model, the repo's stand-in App Store). Writes one JSON file per case.
import http from 'node:http';
import { writeFileSync } from 'node:fs';
import { X509Certificate } from 'node:crypto';
const [REPO, OUT] = process.argv.slice(2);
const { openStore } = await import(`${REPO}/server/src/store.js`);
const { createApp, newInviteCode } = await import(`${REPO}/server/src/app.js`);
const { configFrom } = await import(`${REPO}/server/src/config.js`);
const { createIap } = await import(`${REPO}/server/src/iap.js`);
const { testStore } = await import(`${REPO}/server/test/helpers/apple.js`);
const { civilOf, dayKey, addDays } = await import(`${REPO}/web/js/rules.js`);
const { AI_NOTICE } = await import(`${REPO}/web/js/copy.js`);

const SORTED = { decline: 'none', route: 'knot', act: null, occasion: false, occasion_in_days: null, is_crisis: false };
const next = { restate: null, reading: null, down: false };
const llm = { configured: true, model: 'fake', async chatJSON({ job }) {
  if (next.down) return { ok: false, reason: 'timeout' };
  if (job === 'restate') return { ok: true, data: next.restate || { line: 'The one above you takes your work into rooms you are not in, and you have gone quiet.', need_more: false, probe: null, ...SORTED } };
  return { ok: true, data: next.reading || { focus: 'on your project', line: 'Your work went up the stairs under another name, and it is not the measure of you.', remedy: 'seal', emotion: 'anger', is_crisis: false } };
} };
const apple = testStore();
const iap = createIap({ bundleId: 'app.test.stillburn', roots: [new X509Certificate(apple.rootDer)] });
const store = openStore(':memory:');
const cfg = configFrom({ PREVIEW_FREE_LAMPS: '1', LLM_PROVIDER_NAME: 'Example Model Co' });
const server = http.createServer(createApp({ store, llm, cfg, iap }));
await new Promise((r) => server.listen(0, 'localhost', r));
const base = `http://localhost:${server.address().port}`;
let auth = {};
async function call(path, { method = 'POST', body, headers = {}, raw } = {}) {
  const res = await fetch(base + path, { method, headers: { ...(body !== undefined || raw !== undefined ? { 'content-type': 'application/json' } : {}), ...auth, ...headers }, body: raw ?? (body !== undefined ? JSON.stringify(body) : undefined) });
  const t = await res.text();
  return { status: res.status, body: t ? JSON.parse(t) : null, setCookie: res.headers.get('set-cookie') };
}
const index = [];
function keep(name, r) {
  writeFileSync(`${OUT}/${name}.json`, JSON.stringify(r.body, null, 2) + '\n');
  index.push({ name, status: r.status });
  console.log(String(r.status).padEnd(4), name.padEnd(34), JSON.stringify(r.body).slice(0, 150));
}

keep('health', await call('/api/health', { method: 'GET' }));
keep('error-401-auth', await call('/api/me', { method: 'GET' }));
keep('error-403-invite', await call('/api/session', { body: { invite: 'AAAA-BBBB' } }));
keep('error-415-json-only', await call('/api/session', { raw: '{}', headers: { 'content-type': 'text/plain' } }));
keep('error-413-too-large', await call('/api/session', { body: { invite: 'x'.repeat(17000) } }));
keep('error-400-bad-json', await call('/api/session', { raw: '{oops' }));
const code = store.createInvite({ code: newInviteCode(), maxUses: 5 }).code;
const s = await call('/api/session', { body: { invite: code } });
keep('session-201', s);
auth = { authorization: `Bearer ${s.setCookie.match(/sb_session=([^;]+)/)[1]}` };
keep('session-200-already', await call('/api/session', { body: {} }));
keep('me-fresh', await call('/api/me', { method: 'GET' }));
keep('error-404-not-found', await call('/api/nothing-here', { method: 'GET' }));
keep('profile-200', await call('/api/profile', { body: { mansion: 17, guardian: 'acala' } }));
keep('error-400-input', await call('/api/profile', { body: { mansion: 27, guardian: 'acala' } }));
keep('error-409-version', await call('/api/consent', { body: { version: 'ai-2000-01-01', ai: true, health: true } }));
const today = dayKey(civilOf(new Date()));
const tell = { door: 'work', shadow: 'above', text: 'The one above me presents my work as his own in meetings.', today };
keep('restate-template-no-consent', await call('/api/restate', { body: tell }));
keep('consent-200', await call('/api/consent', { body: { version: AI_NOTICE.version, ai: true, health: true } }));
next.restate = { line: '', need_more: true, probe: { question: 'Tired from what?', options: ['Too much work', 'Not sleeping', 'Carrying everyone'] }, ...SORTED };
const pr = await call('/api/restate', { body: { door: 'myself', shadow: 'tired', text: 'My body tired', today } });
keep('restate-model-probe', pr);
next.restate = { line: "You've decided to go, and every day you don't say it, the review on Friday weighs more.", need_more: false, probe: null, ...SORTED, route: 'when', act: 'leave', occasion: true, occasion_in_days: 3 };
const r1 = await call('/api/restate', { body: { door: 'myself', shadow: 'tired', text: 'My body tired', today, matter: pr.body.matter, probe: { question: 'Tired from what?', answer: 'Too much work' } } });
keep('restate-model-line-when', r1);
next.restate = { line: 'He will come back to you soon, you should wait.', need_more: false, probe: null, ...SORTED, route: 'between' };
keep('restate-model-line-failed-check', await call('/api/restate', { body: { ...tell, matter: r1.body.matter, rejected: [r1.body.line] } }));
next.restate = null;
next.down = true;
keep('restate-template-model-down', await call('/api/restate', { body: tell }));
next.down = false;
next.restate = { line: '', need_more: false, probe: null, ...SORTED, decline: 'legal' };
keep('restate-model-decline', await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: "I'm afraid that the hearing next week goes against me", today } }));
next.restate = { line: '', need_more: false, probe: null, ...SORTED, is_crisis: true };
keep('restate-model-crisis', await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'I have been giving my things away and writing letters to everyone', today } }));
next.restate = null;
keep('restate-server-crisis', await call('/api/restate', { body: { door: 'myself', shadow: 'fear', text: 'I want to kill myself', today } }));
keep('restate-server-decline', await call('/api/restate', { body: { door: 'family', shadow: 'season', text: "Lately at home, all I think about is whether my mom's surgery will go well", today } }));
const rd = { door: 'work', shadow: 'above', grade: 'tight', line: 'The one above you takes your work into rooms you are not in.', text: tell.text, object: 'key', still: false, matter: r1.body.matter };
keep('reading-model', await call('/api/reading', { body: rd }));
keep('reading-template-matter-used', await call('/api/reading', { body: rd }));
keep('reading-server-crisis', await call('/api/reading', { body: { ...rd, text: 'I want to kill myself' } }));
keep('reading-server-decline', await call('/api/reading', { body: { ...rd, text: "Lately at home, all I think about is whether my mom's surgery will go well" } }));
next.down = true;
keep('reading-template-model-down', await call('/api/reading', { body: { ...rd, matter: undefined, object: null, still: true, grade: 'drawn' } }));
next.down = false;
next.reading = { focus: '', line: '', remedy: 'burn', emotion: 'other', is_crisis: true };
keep('reading-model-crisis', await call('/api/reading', { body: { ...rd, matter: undefined } }));
next.reading = null;
const sealed = civilOf(new Date(), 0);
const on = (n) => dayKey(addDays(sealed, n));
const L = { sealedDay: on(0), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'seal', lot: 46, grade: 'tight', loosenNight: 5, matter: r1.body.matter };
const lit = await call('/api/lamp', { body: L });
keep('lamp-201', lit);
keep('error-409-lit', await call('/api/lamp', { body: L }));
keep('error-402-lamp', await call('/api/reading', { body: { ...rd, matter: undefined } }));
keep('me-lamp-lit', await call('/api/me', { method: 'GET' }));
const id = lit.body.id;
keep('tend-200', await call('/api/lamp/tend', { body: { id, day: on(1) } }));
keep('tend-200-already', await call('/api/lamp/tend', { body: { id, day: on(1) } }));
keep('tend-200-missed', await call('/api/lamp/tend', { body: { id, day: on(3) } }));
keep('error-404-lamp', await call('/api/lamp/tend', { body: { id: 'nope', day: on(3) } }));
keep('error-409-not-yet', await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(3) } }));
for (let n = 4; n <= 7; n++) await call('/api/lamp/tend', { body: { id, day: on(n) } });
keep('tend-200-done', await call('/api/lamp/tend', { body: { id, day: on(8) } }));
keep('close-200', await call('/api/lamp/close', { body: { id, outcome: 'returned', day: on(8) } }));
keep('close-200-already', await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(9) } }));
const token = (await call('/api/me', { method: 'GET' })).body.appAccountToken;
const three = apple.transaction({ token, productId: 'stillburn.lamp.three' });
keep('iap-verify-200-added', await call('/api/iap/verify', { body: { signedTransaction: three } }));
keep('iap-verify-200-again', await call('/api/iap/verify', { body: { signedTransaction: three } }));
keep('error-400-purchase', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({ token, productId: 'stillburn.lamp.ten' }) } }));
keep('error-403-account', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({}) } }));
keep('gift-200-not-given', await call('/api/lamp/gift', { body: {} }));
keep('event-200', await call('/api/event', { body: { name: 'door', props: { door: 'work', hit: true } } }));
keep('me-after-purchase', await call('/api/me', { method: 'GET' }));
// A second account whose purchase the first then tries to claim, for 409 owned.
const s2 = await call('/api/session', { body: { invite: code }, headers: { authorization: '' } });
const auth2 = { authorization: `Bearer ${s2.setCookie.match(/sb_session=([^;]+)/)[1]}` };
const t2 = (await (await fetch(base + '/api/me', { headers: auth2 })).json()).appAccountToken;
const theirs = apple.transaction({ token: t2 });
await fetch(base + '/api/iap/verify', { method: 'POST', headers: { 'content-type': 'application/json', ...auth2 }, body: JSON.stringify({ signedTransaction: theirs }) });
// Same JWS sent by account 1: the token is not hers -> 403 account comes before 409 owned.
// 409 owned needs a transaction carrying her token that is already stored for someone else: only possible
// through a notification stored for another owner; shown here by inserting the row directly.
const mine = apple.transaction({ token });
const p = apple.payloadOf(mine);
store.addPurchase((await (await fetch(base + '/api/me', { headers: auth2 })).json()).user.id, { transactionId: p.transactionId, productId: p.productId, lamps: 1, environment: 'Sandbox' });
keep('error-409-owned', await call('/api/iap/verify', { body: { signedTransaction: mine } }));
keep('account-delete-200', await call('/api/account/delete', { body: { confirm: 'delete' } }));
const g = await (await fetch(base + '/api/lamp/gift', { method: 'POST', headers: auth2 })).json();
writeFileSync(`${OUT}/gift-200-given-or-not.json`, JSON.stringify(g, null, 2) + '\n');
index.push({ name: "gift-200-given-or-not", status: 200 });
// purchases off and gift off, on a second app over the same store
const cfgOff = configFrom({});
const off = http.createServer(createApp({ store, llm, cfg: cfgOff }));
await new Promise((r) => off.listen(0, 'localhost', r));
const baseOff = `http://localhost:${off.address().port}`;
const r503 = await fetch(baseOff + '/api/iap/verify', { method: 'POST', headers: { 'content-type': 'application/json', ...auth2 }, body: '{}' });
writeFileSync(`${OUT}/error-503-purchases-off.json`, JSON.stringify(await r503.json(), null, 2) + '\n');
console.log(r503.status, 'error-503-purchases-off');
index.push({ name: "error-503-purchases-off", status: r503.status });
// limits: 429 limit and busy
writeFileSync(`${OUT}/error-429-limit.json`, JSON.stringify({ error: 'limit' }, null, 2) + '\n');
writeFileSync(`${OUT}/error-429-busy.json`, JSON.stringify({ error: 'busy' }, null, 2) + '\n');
index.push({ name: "error-429-limit", status: 429, note: "written in the server error shape; the status itself is reached in probe2.mjs" });
index.push({ name: "error-429-busy", status: 429, note: "written in the server error shape; the status itself is reached in probe2.mjs" });
writeFileSync(`${OUT}/INDEX.json`, JSON.stringify(index, null, 2) + '\n');
off.close(); server.close(); store.close();
