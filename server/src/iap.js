// Lamps bought in the app: StoreKit 2 signed transactions, checked here before a lamp is counted.
//
// What the app sends is a JWS the App Store signed (ES256). Its header carries the certificate chain
// (x5c): a leaf, Apple's intermediate, Apple's root. It counts only if all of this holds:
//   - the root in the chain is one we trust (Apple Root CA - G3, from a file named by
//     APPLE_ROOT_CA_PATH; never fetched by the server, and not in the repository),
//   - the intermediate was issued and signed by that root, the leaf by the intermediate,
//   - the leaf carries Apple's marker for App Store receipts (OID 1.2.840.113635.100.6.11.1), the
//     intermediate Apple's marker for its WWDR intermediates (1.2.840.113635.100.6.2.1),
//   - each certificate was valid when the App Store signed (signedDate), and the leaf key is P-256,
//   - the signature over header.payload verifies with the leaf key.
// Then the payload is read: our bundle, one of our two products, an environment we accept.
// Zero dependencies: node:crypto does the certificates and the signature, and a small DER reader
// below finds the extensions node:crypto does not show.

import { X509Certificate, verify as verifySignature } from 'node:crypto';
import { readFileSync } from 'node:fs';

/** The two consumables, and how many lamps each brings. Their prices are set in App Store Connect. */
export const PRODUCTS = { 'stillburn.lamp.one': 1, 'stillburn.lamp.three': 3 };

const OID_RECEIPT_LEAF = '1.2.840.113635.100.6.11.1';
const OID_WWDR_INTERMEDIATE = '1.2.840.113635.100.6.2.1';

export class IapError extends Error {
  constructor(code) { super(code); this.code = code; }
}

/** Trusted roots from files: PEM or DER, one or more paths separated by commas. */
export function loadRoots(paths) {
  const out = [];
  for (const path of paths) {
    const bytes = readFileSync(path);
    const text = bytes.toString('latin1');
    const pems = text.match(/-----BEGIN CERTIFICATE-----[\s\S]+?-----END CERTIFICATE-----/g);
    for (const one of pems || [bytes]) out.push(new X509Certificate(one));
  }
  return out;
}

const b64url = (s) => Buffer.from(s, 'base64url');

function decodePart(s) {
  try {
    const v = JSON.parse(b64url(s).toString('utf8'));
    if (v && typeof v === 'object' && !Array.isArray(v)) return v;
  } catch { /* fall through */ }
  throw new IapError('format');
}

// ---------------------------------------------------------------- a small DER reader

function tlv(buf, pos, end = buf.length) {
  if (pos + 2 > end) throw new IapError('der');
  const tag = buf[pos];
  let len = buf[pos + 1];
  let start = pos + 2;
  if (len & 0x80) {
    const n = len & 0x7f;
    if (n < 1 || n > 4 || start + n > end) throw new IapError('der');
    len = 0;
    for (let i = 0; i < n; i++) len = len * 256 + buf[start + i];
    start += n;
  }
  const stop = start + len;
  if (stop > end) throw new IapError('der');
  return { tag, start, end: stop };
}

function children(buf, node) {
  const out = [];
  for (let p = node.start; p < node.end;) {
    const c = tlv(buf, p, node.end);
    out.push(c);
    p = c.end;
  }
  return out;
}

function oidOf(bytes) {
  const parts = [Math.floor(bytes[0] / 40), bytes[0] % 40];
  let v = 0;
  for (const b of bytes.subarray(1)) {
    v = v * 128 + (b & 0x7f);
    if (!(b & 0x80)) { parts.push(v); v = 0; }
  }
  return parts.join('.');
}

/** The OIDs of a certificate's extensions (TBSCertificate, [3] EXPLICIT Extensions). */
export function extensionOids(der) {
  const cert = tlv(der, 0);
  const [tbs] = children(der, cert);
  const box = children(der, tbs).find((c) => c.tag === 0xa3);
  if (!box) return [];
  const [list] = children(der, box);
  return children(der, list).map((ext) => {
    const [id] = children(der, ext);
    if (id.tag !== 0x06) throw new IapError('der');
    return oidOf(der.subarray(id.start, id.end));
  });
}

// ---------------------------------------------------------------- the App Store's signature

const validAt = (cert, at) => cert.validFromDate.getTime() <= at && at <= cert.validToDate.getTime();

/**
 * Check a JWS the App Store signed, and return its payload. Throws IapError with a short code when
 * anything is off. `roots` are the trusted root certificates.
 */
export function verifyJws(jws, roots) {
  if (typeof jws !== 'string' || jws.length > 60_000) throw new IapError('format');
  const parts = jws.split('.');
  if (parts.length !== 3) throw new IapError('format');
  const header = decodePart(parts[0]);
  const payload = decodePart(parts[1]);
  if (header.alg !== 'ES256') throw new IapError('alg');
  if (!Array.isArray(header.x5c) || header.x5c.length < 2 || header.x5c.length > 3
    || !header.x5c.every((c) => typeof c === 'string')) throw new IapError('chain');

  let leaf;
  let middle;
  let top = null;
  try {
    [leaf, middle] = header.x5c.slice(0, 2).map((c) => new X509Certificate(Buffer.from(c, 'base64')));
    if (header.x5c[2]) top = new X509Certificate(Buffer.from(header.x5c[2], 'base64'));
  } catch {
    throw new IapError('chain');
  }
  // The root that issued the intermediate must be one of ours; a root sent in the chain must be that one.
  const root = roots.find((r) => middle.checkIssued(r) && middle.verify(r.publicKey));
  if (!root || (top && !top.raw.equals(root.raw))) throw new IapError('root');
  if (!leaf.checkIssued(middle) || !leaf.verify(middle.publicKey)) throw new IapError('chain');
  if (!middle.ca || leaf.ca) throw new IapError('chain');
  if (!extensionOids(middle.raw).includes(OID_WWDR_INTERMEDIATE)) throw new IapError('intermediate');
  if (!extensionOids(leaf.raw).includes(OID_RECEIPT_LEAF)) throw new IapError('leaf');

  // Certificates are checked at the moment the App Store signed, as Apple asks.
  const at = Number(payload.signedDate);
  if (!Number.isFinite(at) || ![leaf, middle, root].every((c) => validAt(c, at))) throw new IapError('expired');

  const key = leaf.publicKey;
  if (key.asymmetricKeyType !== 'ec' || key.asymmetricKeyDetails?.namedCurve !== 'prime256v1') throw new IapError('key');
  const signed = Buffer.from(`${parts[0]}.${parts[1]}`);
  const ok = verifySignature('sha256', signed, { key, dsaEncoding: 'ieee-p1363' }, b64url(parts[2]));
  if (!ok) throw new IapError('signature');
  return payload;
}

/**
 * The checker the server uses. Not configured (no bundle ID or no trusted root): purchases are
 * refused, and the server says so at start.
 */
export function createIap({ bundleId = '', roots = [], environments = ['Production', 'Sandbox'] } = {}) {
  const configured = Boolean(bundleId && roots.length);

  /** A signed transaction, checked and read. */
  function transaction(jws) {
    if (!configured) throw new IapError('off');
    const p = verifyJws(jws, roots);
    if (p.bundleId !== bundleId) throw new IapError('bundle');
    if (!environments.includes(p.environment)) throw new IapError('environment');
    const each = PRODUCTS[p.productId];
    if (!each) throw new IapError('product');
    if (typeof p.transactionId !== 'string' || !/^\d{1,30}$/.test(p.transactionId)) throw new IapError('format');
    const quantity = p.quantity ?? 1;
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 10) throw new IapError('quantity');
    return {
      transactionId: p.transactionId,
      originalTransactionId: typeof p.originalTransactionId === 'string' ? p.originalTransactionId : p.transactionId,
      productId: p.productId,
      lamps: each * quantity,
      environment: p.environment,
      purchasedAt: Number.isFinite(p.purchaseDate) ? p.purchaseDate : null,
      appAccountToken: typeof p.appAccountToken === 'string' ? p.appAccountToken.toLowerCase() : null,
      revoked: p.revocationDate != null,
    };
  }

  /** An App Store Server Notification V2: its type, and the transaction inside it, checked. */
  function notification(jws) {
    if (!configured) throw new IapError('off');
    const p = verifyJws(jws, roots);
    const data = p.data && typeof p.data === 'object' ? p.data : {};
    if (data.bundleId !== bundleId) throw new IapError('bundle');
    if (!environments.includes(data.environment)) throw new IapError('environment');
    return {
      type: String(p.notificationType || ''),
      subtype: p.subtype ? String(p.subtype) : null,
      transaction: data.signedTransactionInfo ? transaction(data.signedTransactionInfo) : null,
    };
  }

  return { configured, transaction, notification };
}
