// Lamps bought in the app: the App Store's signature, the ledger, refunds, and the lamp rules.
// The App Store here is a stand-in with its own certificates (helpers/apple.js).

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { X509Certificate } from 'node:crypto';
import { createIap, verifyJws, IapError } from '../src/iap.js';
import { civilOf, dayKey, addDays } from '../../web/js/rules.js';
import { startServer } from './helpers/server.js';
import { testStore } from './helpers/apple.js';

const BUNDLE = 'app.test.stillburn';
const apple = testStore();
const roots = [new X509Certificate(apple.rootDer)];
const iapFor = (opts = {}) => createIap({ bundleId: BUNDLE, roots, ...opts });

const code = (fn) => {
  try {
    fn();
  } catch (e) {
    if (e instanceof IapError) return e.code;
    throw e;
  }
  return 'ok';
};

test('a transaction counts only when the App Store signed it, down a chain to a root we trust', () => {
  const good = apple.transaction({ token: 'a' });
  assert.equal(code(() => verifyJws(good, roots)), 'ok');

  // Changed after it was signed.
  const [head, , sig] = good.split('.');
  const richer = Buffer.from(JSON.stringify({ ...apple.payloadOf(good), productId: 'stillburn.lamp.three' })).toString('base64url');
  assert.equal(code(() => verifyJws(`${head}.${richer}.${sig}`, roots)), 'signature');
  // Signed by someone else's chain, or with our root swapped into someone else's chain.
  const stranger = testStore();
  assert.equal(code(() => verifyJws(stranger.transaction({ token: 'a' }), roots)), 'root');
  assert.equal(code(() => verifyJws(stranger.jws(apple.payloadOf(good), { chain: [stranger.x5c[0], stranger.x5c[1], apple.x5c[2]] }), roots)), 'root');
  // A leaf or an intermediate without Apple's marker.
  const noLeafMarker = testStore({ leafMarker: false });
  assert.equal(code(() => verifyJws(noLeafMarker.transaction(), [new X509Certificate(noLeafMarker.rootDer)])), 'leaf');
  const noMiddleMarker = testStore({ intermediateMarker: false });
  assert.equal(code(() => verifyJws(noMiddleMarker.transaction(), [new X509Certificate(noMiddleMarker.rootDer)])), 'intermediate');
  // A leaf that had expired when it signed, and a leaf on the wrong curve.
  const old = testStore({ leafFrom: Date.now() - 30 * 86400_000, leafTo: Date.now() - 86400_000 });
  assert.equal(code(() => verifyJws(old.transaction(), [new X509Certificate(old.rootDer)])), 'expired');
  const p384 = testStore({ leafCurve: 'P-384' });
  assert.equal(code(() => verifyJws(p384.transaction(), [new X509Certificate(p384.rootDer)])), 'key');
  // Not ES256, not a JWS, no chain.
  assert.equal(code(() => verifyJws(apple.jws(apple.payloadOf(good), { alg: 'HS256' }), roots)), 'alg');
  assert.equal(code(() => verifyJws('not.a.jws', roots)), 'format');
  assert.equal(code(() => verifyJws(apple.jws(apple.payloadOf(good), { chain: [] }), roots)), 'chain');
});

test('only our bundle, our two products and the environments we accept', () => {
  const iap = iapFor();
  const t = iap.transaction(apple.transaction({ token: 'A', productId: 'stillburn.lamp.three', environment: 'Production' }));
  assert.deepEqual([t.productId, t.lamps, t.environment, t.appAccountToken, t.revoked], ['stillburn.lamp.three', 3, 'Production', 'a', false]);
  assert.equal(iap.transaction(apple.transaction({ environment: 'Sandbox' })).environment, 'Sandbox');
  assert.equal(code(() => iap.transaction(apple.transaction({ environment: 'Xcode' }))), 'environment');
  assert.equal(code(() => iapFor({ environments: ['Production'] }).transaction(apple.transaction({ environment: 'Sandbox' }))), 'environment');
  assert.equal(code(() => iap.transaction(apple.transaction({ bundleId: 'com.someone.else' }))), 'bundle');
  assert.equal(code(() => iap.transaction(apple.transaction({ productId: 'stillburn.lamp.hundred' }))), 'product');
  assert.equal(code(() => iap.transaction(apple.transaction({ quantity: 0 }))), 'quantity');
  assert.equal(iap.transaction(apple.transaction({ quantity: 2 })).lamps, 2);
  assert.equal(code(() => createIap({ bundleId: BUNDLE }).transaction(apple.transaction())), 'off');
});

// ---------------------------------------------------------------- the server

const sealed = civilOf(new Date(), 0);
const on = (n) => dayKey(addDays(sealed, n));
const LAMP = { sealedDay: on(0), door: 'work', shadow: 'above', block: 'hiddenHand', remedy: 'burn', lot: 46, grade: 'tight', loosenNight: 5 };

async function account(s) {
  const cookie = await s.join();
  const me = (await s.call('/api/me', { method: 'GET', cookie })).body;
  return { cookie, token: me.appAccountToken, me };
}

/** Light a lamp, keep it seven nights and tie it, so the next can be lit. */
async function lightAndTie(s, cookie) {
  const lamp = await s.call('/api/lamp', { body: LAMP, cookie });
  assert.equal(lamp.status, 201);
  for (let n = 1; n <= 6; n++) await s.call('/api/lamp/tend', { body: { id: lamp.body.id, day: on(n) }, cookie });
  assert.equal((await s.call('/api/lamp/close', { body: { id: lamp.body.id, outcome: 'tied', day: on(6) }, cookie })).status, 200);
}

const wallet = async (s, cookie) => (await s.call('/api/me', { method: 'GET', cookie })).body.wallet;
const verify = (s, cookie, signedTransaction) => s.call('/api/iap/verify', { body: { signedTransaction }, cookie });
const notify = (s, signedPayload) => s.call('/api/apple/notifications', { body: { signedPayload } });

test('without a bundle ID and a trusted root, purchases are off; the preview gift is off unless asked for', async () => {
  const s = await startServer();
  const { cookie, token, me } = await account(s);
  assert.match(token, /^[0-9a-f-]{36}$/);
  assert.deepEqual([me.wallet.balance, me.wallet.purchases, me.wallet.gift], [1, false, false]);
  assert.equal((await verify(s, cookie, apple.transaction({ token }))).status, 503);
  assert.equal((await s.call('/api/lamp/gift', { body: {}, cookie })).status, 404);
  assert.equal((await notify(s, apple.notification('TEST'))).status, 400);
  await s.close();
});

test('a purchase is bound to her account by its token, counted once, and lights the next lamp', async () => {
  const s = await startServer({ iap: iapFor() });
  const her = await account(s);
  const other = await account(s);
  assert.notEqual(her.token, other.token);
  assert.equal(her.me.wallet.purchases, true);
  await lightAndTie(s, her.cookie);
  assert.equal((await s.call('/api/lamp', { body: LAMP, cookie: her.cookie })).status, 402);

  const three = apple.transaction({ token: her.token, productId: 'stillburn.lamp.three' });
  const r = await verify(s, her.cookie, three);
  assert.deepEqual([r.status, r.body.added, r.body.lamps, r.body.wallet.balance, r.body.wallet.bought], [200, true, 3, 3, 3]);
  // Sent again (a retry, a second device): counted once.
  const again = await verify(s, her.cookie, three);
  assert.deepEqual([again.body.added, again.body.wallet.balance], [false, 3]);
  // Not for her: someone else's token, or none.
  assert.deepEqual((await verify(s, other.cookie, three)).body, { error: 'account' });
  assert.equal((await verify(s, her.cookie, apple.transaction({ token: other.token }))).status, 403);
  assert.equal((await verify(s, her.cookie, apple.transaction())).status, 403);
  // Not from the App Store, or not for this app.
  const forged = testStore().transaction({ token: her.token });
  assert.deepEqual((await verify(s, her.cookie, forged)).body, { error: 'purchase', reason: 'root' });
  assert.deepEqual((await verify(s, her.cookie, apple.transaction({ token: her.token, bundleId: 'com.x' }))).body.reason, 'bundle');
  assert.equal((await wallet(s, her.cookie)).balance, 3);

  // A lamp bought lights; only one burns at a time.
  assert.equal((await s.call('/api/lamp', { body: LAMP, cookie: her.cookie })).status, 201);
  assert.deepEqual((await s.call('/api/lamp', { body: LAMP, cookie: her.cookie })).body, { error: 'lit' });
  assert.deepEqual(await wallet(s, her.cookie), {
    balance: 2, free: 1, bought: 3, refunded: 0, given: 0, used: 2,
    products: ['stillburn.lamp.one', 'stillburn.lamp.three'], purchases: true, gift: false,
  });
  // What the ledger keeps: Apple's number, the product, the lamps, the environment. No Apple Account, no price.
  const row = s.store.db.prepare('SELECT * FROM purchases').get();
  assert.deepEqual(Object.keys(row).sort(), ['at', 'environment', 'lamps', 'original_transaction_id', 'product_id', 'purchased_at',
    'revoked_at', 'revoked_lamps', 'transaction_id', 'user_id']);
  await s.close();
});

test('a refund takes back the lamps not yet lit and never more; a reversal gives them back', async () => {
  const s = await startServer({ iap: iapFor() });
  const { cookie, token } = await account(s);
  await lightAndTie(s, cookie);
  const three = apple.transaction({ token, productId: 'stillburn.lamp.three' });
  await verify(s, cookie, three);
  await lightAndTie(s, cookie); // one of the three is lit
  assert.equal((await wallet(s, cookie)).balance, 2);

  // Not from the App Store: refused, nothing changes.
  assert.equal((await notify(s, testStore().notification('REFUND', three))).status, 400);
  // Other notifications are acknowledged and change nothing.
  assert.equal((await notify(s, apple.notification('CONSUMPTION_REQUEST', three))).status, 200);
  assert.equal((await wallet(s, cookie)).balance, 2);

  assert.equal((await notify(s, apple.notification('REFUND', three))).status, 200);
  assert.deepEqual([(await wallet(s, cookie)).balance, (await wallet(s, cookie)).refunded], [0, 2]);
  // Apple sends it again: nothing more is taken.
  await notify(s, apple.notification('REFUND', three));
  assert.equal((await wallet(s, cookie)).balance, 0);
  assert.equal((await s.call('/api/lamp', { body: LAMP, cookie })).status, 402);

  await notify(s, apple.notification('REFUND_REVERSED', three));
  assert.deepEqual([(await wallet(s, cookie)).balance, (await wallet(s, cookie)).refunded], [2, 0]);

  // Refunded before the app ever sent it: kept as refunded, and never counted later.
  const one = apple.transaction({ token, productId: 'stillburn.lamp.one', revocationDate: Date.now(), revocationReason: 0 });
  await notify(s, apple.notification('REFUND', one));
  const late = await verify(s, cookie, one);
  assert.deepEqual([late.body.added, late.body.lamps, late.body.wallet.balance], [false, 0, 2]);
  await s.close();
});

test('a lamp left untended for two weeks lapses, and no longer stops the next', async () => {
  const s = await startServer({ env: { PREVIEW_FREE_LAMPS: '1' } });
  const { cookie, me } = await account(s);
  const id = s.store.addLamp(me.user.id, { ...LAMP, sealedDay: on(-15), loosenNight: 5 });
  assert.equal((await s.call('/api/lamp/gift', { body: {}, cookie })).body.given, true);
  // Fifteen days untended: it lapses, and the new one is lit.
  assert.equal((await s.call('/api/lamp', { body: LAMP, cookie })).status, 201);
  assert.equal(s.store.db.prepare('SELECT status FROM lamps WHERE id = ?').get(id).status, 'lapsed');
  await s.close();
});
