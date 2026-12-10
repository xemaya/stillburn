// A stand-in App Store for tests: its own root, intermediate and leaf certificates, made here with a
// small DER writer and node:crypto, and JWS signed the way StoreKit 2 signs transactions and the App
// Store signs its server notifications. Nothing is downloaded; Apple's real root is never used.

import { generateKeyPairSync, sign, randomUUID } from 'node:crypto';

const LEAF_MARKER = '1.2.840.113635.100.6.11.1';
const INTERMEDIATE_MARKER = '1.2.840.113635.100.6.2.1';

// ---------------------------------------------------------------- DER

function len(n) {
  if (n < 0x80) return Buffer.from([n]);
  if (n < 0x100) return Buffer.from([0x81, n]);
  return Buffer.from([0x82, n >> 8, n & 0xff]);
}
const tlv = (tag, ...parts) => {
  const body = Buffer.concat(parts);
  return Buffer.concat([Buffer.from([tag]), len(body.length), body]);
};
const seq = (...parts) => tlv(0x30, ...parts);
const set = (...parts) => tlv(0x31, ...parts);
const int = (n) => {
  let b = Buffer.from(n.toString(16).padStart(2, '0').replace(/^(.(..)*)$/, '0$1'), 'hex');
  if (b[0] & 0x80) b = Buffer.concat([Buffer.from([0]), b]);
  return tlv(0x02, b);
};
const bool = (v) => tlv(0x01, Buffer.from([v ? 0xff : 0]));
function oid(s) {
  const [a, b, ...rest] = s.split('.').map(Number);
  const bytes = [40 * a + b];
  for (const v of rest) {
    const enc = [v & 0x7f];
    for (let x = Math.floor(v / 128); x > 0; x = Math.floor(x / 128)) enc.unshift((x & 0x7f) | 0x80);
    bytes.push(...enc);
  }
  return tlv(0x06, Buffer.from(bytes));
}
const utf8 = (s) => tlv(0x0c, Buffer.from(s, 'utf8'));
const name = (cn) => seq(set(seq(oid('2.5.4.10'), utf8('Test Store'))), set(seq(oid('2.5.4.3'), utf8(cn))));
const utcTime = (d) => tlv(0x17, Buffer.from(`${d.toISOString().replace(/[-:T]/g, '').slice(2, 14)}Z`));
const ECDSA_SHA256 = seq(oid('1.2.840.10045.4.3.2'));
const ext = (id, critical, value) => seq(oid(id), ...(critical ? [bool(true)] : []), tlv(0x04, value));
const basicConstraints = (ca) => ext('2.5.29.19', true, seq(...(ca ? [bool(true)] : [])));
const marker = (id) => ext(id, false, Buffer.from([0x05, 0x00]));

let serial = 1000;
function certificate({ issuer, subject, publicKey, signingKey, from, to, extensions }) {
  const tbs = seq(
    tlv(0xa0, int(2)),
    int(serial++),
    ECDSA_SHA256,
    name(issuer),
    seq(utcTime(from), utcTime(to)),
    name(subject),
    publicKey.export({ type: 'spki', format: 'der' }),
    tlv(0xa3, seq(...extensions)),
  );
  const signature = sign('sha256', tbs, signingKey);
  return seq(tbs, ECDSA_SHA256, tlv(0x03, Buffer.concat([Buffer.from([0]), signature])));
}

// ---------------------------------------------------------------- the stand-in App Store

const DAY = 86400_000;

/**
 * A certificate authority shaped like Apple's: a root, an intermediate with Apple's WWDR marker, and
 * a leaf with the App Store receipt marker. Options make a broken chain on purpose.
 */
export function testStore({
  leafMarker = true, intermediateMarker = true, leafFrom = Date.now() - DAY, leafTo = Date.now() + 365 * DAY,
  leafCurve = 'P-256',
} = {}) {
  const root = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  const middle = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  const leaf = generateKeyPairSync('ec', { namedCurve: leafCurve });
  const now = Date.now();
  const rootDer = certificate({
    issuer: 'Test Root CA', subject: 'Test Root CA', publicKey: root.publicKey, signingKey: root.privateKey,
    from: new Date(now - 10 * DAY), to: new Date(now + 3650 * DAY), extensions: [basicConstraints(true)],
  });
  const middleDer = certificate({
    issuer: 'Test Root CA', subject: 'Test WWDR CA', publicKey: middle.publicKey, signingKey: root.privateKey,
    from: new Date(now - 10 * DAY), to: new Date(now + 1825 * DAY),
    extensions: [basicConstraints(true), ...(intermediateMarker ? [marker(INTERMEDIATE_MARKER)] : [])],
  });
  const leafDer = certificate({
    issuer: 'Test WWDR CA', subject: 'Test Store Signing', publicKey: leaf.publicKey, signingKey: middle.privateKey,
    from: new Date(leafFrom), to: new Date(leafTo),
    extensions: [basicConstraints(false), ...(leafMarker ? [marker(LEAF_MARKER)] : [])],
  });
  const x5c = [leafDer, middleDer, rootDer].map((d) => d.toString('base64'));

  /** Sign a payload as the App Store does: ES256, the chain in the header. */
  function jws(payload, { alg = 'ES256', chain = x5c } = {}) {
    const head = Buffer.from(JSON.stringify({ alg, x5c: chain })).toString('base64url');
    const body = Buffer.from(JSON.stringify(payload)).toString('base64url');
    const sig = sign('sha256', Buffer.from(`${head}.${body}`), { key: leaf.privateKey, dsaEncoding: 'ieee-p1363' });
    return `${head}.${body}.${sig.toString('base64url')}`;
  }

  let next = 2000000100000000;
  /** A consumable bought: the fields StoreKit 2 puts in a signed transaction. */
  function transaction({ token, productId = 'stillburn.lamp.one', bundleId = 'app.test.stillburn', environment = 'Sandbox', ...rest } = {}) {
    const id = String(next++);
    const signedDate = Date.now();
    return jws({
      transactionId: id, originalTransactionId: id, bundleId, productId, purchaseDate: signedDate - 1000,
      originalPurchaseDate: signedDate - 1000, quantity: 1, type: 'Consumable', inAppOwnershipType: 'PURCHASED',
      signedDate, environment, transactionReason: 'PURCHASE', storefront: 'USA', storefrontId: '143441',
      price: 2990, currency: 'USD', ...(token ? { appAccountToken: token } : {}), ...rest,
    });
  }

  /** An App Store Server Notification V2 about one transaction. */
  function notification(type, signedTransactionInfo, { bundleId = 'app.test.stillburn', environment = 'Sandbox', subtype } = {}) {
    return jws({
      notificationType: type, ...(subtype ? { subtype } : {}), notificationUUID: randomUUID(), version: '2.0',
      signedDate: Date.now(), data: { bundleId, environment, ...(signedTransactionInfo ? { signedTransactionInfo } : {}) },
    });
  }

  /** The payload inside a JWS, to change it and sign it again. */
  const payloadOf = (s) => JSON.parse(Buffer.from(s.split('.')[1], 'base64url').toString('utf8'));

  return { rootDer, x5c, jws, transaction, notification, payloadOf };
}
