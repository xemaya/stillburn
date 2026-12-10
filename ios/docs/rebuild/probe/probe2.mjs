// Purchases, refunds, lapse, limits: the real server code with the repo's own stand-in App Store.
import http from 'node:http';
import { X509Certificate } from 'node:crypto';
const REPO = process.argv[2];
const { openStore } = await import(`${REPO}/server/src/store.js`);
const { createApp, newInviteCode } = await import(`${REPO}/server/src/app.js`);
const { configFrom } = await import(`${REPO}/server/src/config.js`);
const { createIap } = await import(`${REPO}/server/src/iap.js`);
const { testStore } = await import(`${REPO}/server/test/helpers/apple.js`);
const { civilOf, dayKey, addDays } = await import(`${REPO}/web/js/rules.js`);
const { AI_NOTICE } = await import(`${REPO}/web/js/copy.js`);

const apple = testStore();
const iap = createIap({ bundleId: 'app.test.stillburn', roots: [new X509Certificate(apple.rootDer)] });
const store = openStore(':memory:');
let slow = false;
const llm = { configured: true, model: 'fake', async chatJSON({ job }) {
  if (slow) await new Promise((r) => setTimeout(r, 300));
  if (job === 'restate') return { ok: true, data: { line: 'The one above you takes your work into rooms you are not in, and you have gone quiet.', need_more: false, probe: null, decline: 'none', route: 'when', act: 'speak', occasion: true, occasion_in_days: 2, is_crisis: false } };
  return { ok: true, data: { focus: 'on your project', line: 'Your work went up the stairs under another name, and it is not the measure of you.', remedy: 'seal', emotion: 'anger', is_crisis: false } };
} };
const cfg = configFrom({ PREVIEW_FREE_LAMPS: '1', LIMIT_RESTATE: '6', LLM_PROVIDER_NAME: 'Example Model Co' });
const server = http.createServer(createApp({ store, llm, cfg, iap }));
await new Promise((r) => server.listen(0, 'localhost', r));
const base = `http://localhost:${server.address().port}`;
async function call(path, { method = 'POST', body, headers = {} } = {}) {
  const res = await fetch(base + path, { method, headers: { ...(body !== undefined ? { 'content-type': 'application/json' } : {}), ...headers }, body: body !== undefined ? JSON.stringify(body) : undefined });
  const t = await res.text();
  return { status: res.status, body: t ? JSON.parse(t) : null };
}
const show = (label, r) => console.log(label.padEnd(56), r.status, JSON.stringify(r.body));
async function join() {
  const code = store.createInvite({ code: newInviteCode(), maxUses: 1 }).code;
  const r = await fetch(base + '/api/session', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ invite: code }) });
  const token = r.headers.get('set-cookie').match(/sb_session=([^;]+)/)[1];
  return { authorization: `Bearer ${token}` };
}
const A = await join();
const Bh = await join();
const meA = (await call('/api/me', { method: 'GET', headers: A })).body;
const meB = (await call('/api/me', { method: 'GET', headers: Bh })).body;
console.log('ai block', JSON.stringify(meA.ai), 'consent', JSON.stringify(meA.consent));
// restate without consent (model on) -> template, no plan
const today = dayKey(civilOf(new Date()));
show('restate, no consent', await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A }));
await call('/api/consent', { body: { version: AI_NOTICE.version, ai: true, health: true }, headers: A });
const r = await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A });
show('restate, consented', r);
show('restate today far off (+5d) still 200', await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today: dayKey(addDays(civilOf(new Date()), 5)), matter: r.body.matter }, headers: A }));
// busy: two at once
slow = true;
const [p1, p2] = await Promise.all([
  call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A }),
  call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A }),
]);
slow = false;
show('restate concurrent #1', p1); show('restate concurrent #2', p2);
for (let i = 0; i < 4; i++) await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A });
show('restate past LIMIT_RESTATE=6', await call('/api/restate', { body: { door: 'work', shadow: 'above', text: 'The one above me takes my work.', today }, headers: A }));
const rd = await call('/api/reading', { body: { door: 'work', shadow: 'above', grade: 'tight', line: r.body.line, text: 'my manager took my project', object: 'thread', still: false, matter: r.body.matter }, headers: A });
show('reading, consented, model', rd);
// lamps
const sealed = civilOf(new Date(), 0);
const on = (n) => dayKey(addDays(sealed, n));
const L = { sealedDay: on(0), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'seal', lot: 46, grade: 'tight', loosenNight: 5, matter: r.body.matter };
const lit = await call('/api/lamp', { body: L, headers: A });
show('lamp lit (free one)', lit);
show('lamp again while lit', await call('/api/lamp', { body: L, headers: A }));
show('reading new matter, balance 0', await call('/api/reading', { body: { door: 'love', shadow: 'left', grade: 'even', line: 'x y z', text: 'x y z', object: null, still: false }, headers: A }));
// purchase
const tok = meA.appAccountToken;
const three = apple.transaction({ token: tok.toUpperCase(), productId: 'stillburn.lamp.three', environment: 'Sandbox' });
console.log('JWS length', three.length);
show('verify three (token uppercased by Apple?)', await call('/api/iap/verify', { body: { signedTransaction: three }, headers: A }));
show('verify again', await call('/api/iap/verify', { body: { signedTransaction: three }, headers: A }));
show('verify by other account', await call('/api/iap/verify', { body: { signedTransaction: three }, headers: Bh }));
show('verify no token', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({}) }, headers: A }));
show('verify Xcode env', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({ token: tok, environment: 'Xcode' }) }, headers: A }));
show('verify unknown product', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({ token: tok, productId: 'stillburn.lamp.ten' }) }, headers: A }));
show('verify missing field', await call('/api/iap/verify', { body: {}, headers: A }));
show('verify other token (B) on A', await call('/api/iap/verify', { body: { signedTransaction: apple.transaction({ token: meB.appAccountToken }) }, headers: A }));
// B claims a transaction that A already has
show('gift when balance>0', await call('/api/lamp/gift', { body: {}, headers: A }));
// notifications
show('notify CONSUMPTION_REQUEST', await call('/api/apple/notifications', { body: { signedPayload: apple.notification('CONSUMPTION_REQUEST', three) } }));
show('notify REFUND', await call('/api/apple/notifications', { body: { signedPayload: apple.notification('REFUND', three) } }));
console.log('wallet after refund', JSON.stringify((await call('/api/me', { method: 'GET', headers: A })).body.wallet));
show('notify REFUND_REVERSED', await call('/api/apple/notifications', { body: { signedPayload: apple.notification('REFUND_REVERSED', three) } }));
console.log('wallet after reversal', JSON.stringify((await call('/api/me', { method: 'GET', headers: A })).body.wallet));
// a revoked transaction sent by the app (no notification): does verify revoke a known purchase?
const one = apple.transaction({ token: tok, productId: 'stillburn.lamp.one' });
show('verify one', await call('/api/iap/verify', { body: { signedTransaction: one }, headers: A }));
const p = apple.payloadOf(one);
const oneRevoked = apple.jws({ ...p, revocationDate: Date.now(), revocationReason: 0, signedDate: Date.now() });
show('verify same txn, now revoked (app path)', await call('/api/iap/verify', { body: { signedTransaction: oneRevoked }, headers: A }));
console.log('wallet (revoked via app path?)', JSON.stringify((await call('/api/me', { method: 'GET', headers: A })).body.wallet));
// lapse: a lit lamp 15 days idle
const id = store.addLamp(meB.user.id, { ...L, sealedDay: on(-15), matterId: null });
store.addPurchase(meB.user.id, { transactionId: 'gift-x', productId: 'preview.gift', lamps: 1, environment: 'Preview' });
show('B lights while old one idle 15d', await call('/api/lamp', { body: { ...L, matter: undefined }, headers: Bh }));
console.log('old status', store.db.prepare('SELECT status, closed_day FROM lamps WHERE id = ?').get(id));
show('B tends the lapsed lamp', await call('/api/lamp/tend', { body: { id, day: on(-1) }, headers: Bh }));
console.log('lapsed lamp tends', JSON.stringify(store.db.prepare('SELECT night, day FROM tends WHERE lamp_id = ?').all(id)));
// close details
const litB = (await call('/api/me', { method: 'GET', headers: Bh })).body.lamps.find((l) => l.status === 'lit');
show('close lit lamp before night 7', await call('/api/lamp/close', { body: { id: litB.id, outcome: 'tied', day: on(0) }, headers: Bh }));
show('close bad outcome on closed lamp', await call('/api/lamp/close', { body: { id, outcome: 'nope', day: on(0) }, headers: Bh }));
show('close closed (lapsed) lamp', await call('/api/lamp/close', { body: { id, outcome: 'tied', day: on(0) }, headers: Bh }));
// delete while ok
show('delete account B', await call('/api/account/delete', { body: { confirm: 'delete' }, headers: Bh }));
show('me B after delete', await call('/api/me', { method: 'GET', headers: Bh }));
console.log('events', JSON.stringify(store.db.prepare('SELECT user_id IS NULL AS untied, name, props FROM events ORDER BY id').all()));
console.log('purchases', JSON.stringify(store.db.prepare('SELECT transaction_id, product_id, lamps, environment, revoked_lamps FROM purchases').all()));
server.close(); store.close();
