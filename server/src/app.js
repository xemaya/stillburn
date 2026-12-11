// HTTP handling: the API, and the static files of the web prototype.
//
// Login, for now: an invitation link creates an anonymous account and a session. The session
// token lives in an httpOnly cookie (or a Bearer header, for the iOS app later); the server keeps
// only its SHA-256. Nothing personal is asked for, and the birth date never arrives here.
//
// Her words reach the model only once she has agreed to the notice that names its provider
// (POST /api/consent). Without that, the model's two jobs answer with the prewritten lines.
//
// She can delete her account (POST /api/account/delete): every row kept for it goes, in every
// table, and the session cookie with it. Only an anonymous count that an account was deleted stays.
//
// Lamps (doc 07 §9.1): the first is free; after that, lighting one takes a lamp bought in the app
// (StoreKit 2, checked in iap.js) and only one burns at a time. The server checks at the reading
// and again when the lamp is lit. App Store Server Notifications take back what a refund returns.

import { createHash, randomBytes } from 'node:crypto';
import { createReadStream, statSync } from 'node:fs';
import { extname, join, normalize, sep } from 'node:path';
import { IOS_RESOURCES, WEB_DIR } from './config.js';
import {
  BLOCK_NAMES, GRADES, GUARDIAN_KEYS, REMEDY_KEYS, civilOf, daysBetween, dayKey, parseDayKey, shadowOf,
} from '../../web/js/rules.js';
import { flagsCrisis } from '../../web/js/safety.js';
import { declineOf } from '../../web/js/bounds.js';
import { AI_NOTICE } from '../../web/js/copy.js';
import { reading, restate } from './oracle.js';
import { createIap, IapError, PRODUCTS } from './iap.js';

const COOKIE = 'sb_session';
const SESSION_TTL = 365 * 86400_000;
const OBJECTS = new Set(['lamp', 'key', 'thread', 'paper']);
// A lit lamp left untended this many days no longer stops another from being lit: it lapses.
export const LAPSE_DAYS = 14;

// Model calls per matter (doc 12 §8): the restatement once, plus a question and a "Not quite";
// the reading once. Past these the prewritten lines are used, and nothing is refused.
export const MATTER_LIMITS = { restate: 3, reading: 1 };

// Funnel events and the props each may carry. Values are short enumerations or numbers, never her words.
const EVENTS = {
  arrive: ['hour'], breath: ['bucket'], take: ['object', 'switched'], birth: [], appear: [], seal: [],
  // The app still wipes the haze and opens the eyes until it has the appearing light; the web no longer does.
  wipe: [], eyes: [],
  // The main screen: the dust found there, whether a lamp is lit, the way in to the asking, and the ways back out.
  home: ['dust', 'lamp'], dust: ['level'], ask: [], notnow: ['where'],
  door: ['door', 'hit'], shadow: ['door', 'shadow'], tell: ['words'], restate: ['source', 'attempt'],
  confirm: ['attempt', 'edited'], turn: [], reading: ['source', 'grade', 'lot'], clear: ['remedy'],
  lamp: ['night'], tend: ['night'], vow: ['answer'], crisis: ['where'],
  // Why a matter was turned away is not kept, only where it was noticed.
  decline: ['where'], plan: ['route', 'act', 'occasion'], between: ['given'], mark: ['saved'], markAgain: ['saved'],
  // A later night: what she tapped, whether she broke it again, whether she gave the lamp something (never what).
  night: ['answer', 'again', 'gave'],
  // The lamp closed (returned or tied), and what she chose at the shop after a returned vow.
  close: ['outcome'], shop: ['choice'],
  // A new matter with no lamp left: what she chose where the next lamp is offered.
  paywall: ['choice'],
};

// That the help page was shown says something about her health, so it is counted, never tied to her
// account: she may not have agreed to anything like that being kept (doc 04 §6 item 15).
const UNTIED = new Set(['crisis']);

class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}

class Window {
  constructor(limit, ms) { this.limit = limit; this.ms = ms; this.hits = new Map(); }
  hit(key) {
    const now = Date.now();
    const list = (this.hits.get(key) || []).filter((t) => now - t < this.ms);
    if (list.length >= this.limit) { this.hits.set(key, list); return false; }
    list.push(now);
    this.hits.set(key, list);
    if (this.hits.size > 10_000) this.hits.clear();
    return true;
  }
}

const sha256 = (s) => createHash('sha256').update(s).digest('hex');
const utcDay = () => new Date().toISOString().slice(0, 10);
const str = (v, max) => (typeof v === 'string' && v.trim().length <= max ? v.trim() : null);

export function normalizeInvite(code) {
  const s = String(code || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
  return s.length === 8 ? `${s.slice(0, 4)}-${s.slice(4)}` : null;
}

export function newInviteCode() {
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  const s = [...randomBytes(8)].map((b) => alphabet[b % alphabet.length]).join('');
  return `${s.slice(0, 4)}-${s.slice(4)}`;
}

export function createApp({ store, llm, cfg, log = () => {}, iap = createIap() }) {
  const sessionWindow = new Window(cfg.limits.sessionsPerHourPerIp, 3600_000);
  const inflight = new Set();

  const cookie = (token) =>
    `${COOKIE}=${token}; Path=/; HttpOnly; SameSite=Lax; Max-Age=${SESSION_TTL / 1000}${cfg.cookieSecure ? '; Secure' : ''}`;
  const clearCookie = () => `${COOKIE}=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0${cfg.cookieSecure ? '; Secure' : ''}`;

  function clientIp(req) {
    if (cfg.trustProxy) {
      const fwd = req.headers['x-forwarded-for'];
      if (typeof fwd === 'string' && fwd) return fwd.split(',')[0].trim();
    }
    return req.socket.remoteAddress || 'unknown';
  }

  function authenticate(req) {
    let token = null;
    const auth = req.headers.authorization;
    if (typeof auth === 'string' && auth.startsWith('Bearer ')) token = auth.slice(7).trim();
    if (!token) {
      for (const part of String(req.headers.cookie || '').split(';')) {
        const i = part.indexOf('=');
        if (i > 0 && part.slice(0, i).trim() === COOKIE) token = part.slice(i + 1).trim();
      }
    }
    if (!token || token.length > 200) return null;
    const tokenHash = sha256(token);
    const session = store.session(tokenHash);
    if (!session) return null;
    const user = store.user(session.user_id);
    if (!user) return null;
    store.touchUser(user.id);
    return { user, tokenHash };
  }

  const publicUser = (u) => ({ id: u.id, since: u.created_at, guardian: u.guardian, mansion: u.mansion });

  // Her words go to the model only with both agreements, given to the notice as it reads now, naming
  // the provider the model comes from now. A new notice or a new provider asks her again.
  const provider = cfg.llm.providerName || '';
  const consentCounts = (c) => Boolean(c && c.version === AI_NOTICE.version && c.provider === provider);
  const consented = (c) => consentCounts(c) && c.ai === 1 && c.health === 1;
  const publicConsent = (c) => (c ? {
    version: c.version, provider: c.provider || null, ai: c.ai === 1, health: c.health === 1, at: c.at,
    current: consentCounts(c), granted: consented(c),
  } : null);
  const publicWallet = (userId) => ({
    ...store.wallet(userId), products: Object.keys(PRODUCTS), purchases: iap.configured, gift: cfg.previewFreeLamps,
  });
  const publicLamp = (l) => ({
    id: l.id, sealedDay: l.sealed_day, door: l.door, shadow: l.shadow, block: l.block, remedy: l.remedy,
    lot: l.lot, grade: l.grade, loosenNight: l.loosen_night, status: l.status,
    night: store.lastTend(l.id)?.night || 1, lastDay: store.lastTend(l.id)?.day || l.sealed_day,
  });

  /**
   * Run one model job under the per-person, per-matter and global limits. useModel is false past the
   * matter's share or the global cap: the job then answers with prewritten lines.
   */
  async function modelJob(user, kind, perDay, job, { allowed = true } = {}) {
    const today = utcDay();
    if (store.usage(user.id, today, kind) >= perDay) throw new HttpError(429, 'limit');
    if (inflight.has(user.id)) throw new HttpError(429, 'busy');
    store.bumpUsage(user.id, today, kind);
    const useModel = allowed && llm.configured && store.usage('*', today, 'model') < cfg.llm.dailyCap;
    if (useModel) store.bumpUsage('*', today, 'model');
    inflight.add(user.id);
    try {
      return await job(useModel);
    } finally {
      inflight.delete(user.id);
    }
  }

  async function api(req, res, path) {
    const method = req.method;
    if (method === 'POST') {
      const origin = req.headers.origin;
      if (origin) {
        let ok = false;
        try { ok = new URL(origin).host === req.headers.host; } catch { ok = false; }
        if (!ok) throw new HttpError(403, 'origin');
      }
    }

    if (method === 'GET' && path === '/api/health') return send(res, 200, { ok: true, model: llm.configured });

    // App Store Server Notifications V2, from Apple's servers: signed, so no session. A refund takes
    // back the lamps of that purchase she has not lit yet; a refund reversed gives them back.
    if (method === 'POST' && path === '/api/apple/notifications') {
      const b = await readJson(req, 64 * 1024);
      let n;
      try {
        n = iap.notification(b.signedPayload);
      } catch (e) {
        if (e instanceof IapError) throw new HttpError(400, 'notification');
        throw e;
      }
      const t = n.transaction;
      if (t && n.type === 'REFUND') {
        if (store.purchase(t.transactionId)) store.revokePurchase(t.transactionId);
        else {
          // Refunded before the app sent it: kept as refunded, so it can never be counted later.
          const owner = store.userByToken(t.appAccountToken);
          if (owner) store.addPurchase(owner.id, { ...t, revoked: true });
        }
      } else if (t && n.type === 'REFUND_REVERSED') store.restorePurchase(t.transactionId);
      log(`apple ${n.type}${n.subtype ? ` ${n.subtype}` : ''}`);
      return send(res, 200, { ok: true });
    }

    if (method === 'POST' && path === '/api/session') {
      const body = await readJson(req);
      const current = authenticate(req);
      if (current) return send(res, 200, { user: publicUser(current.user) });
      if (!sessionWindow.hit(clientIp(req))) throw new HttpError(429, 'busy');
      const code = normalizeInvite(body.invite);
      if (!code || !store.redeemInvite(code)) throw new HttpError(403, 'invite');
      const user = store.createUser(code);
      const token = randomBytes(32).toString('base64url');
      store.createSession(sha256(token), user.id, SESSION_TTL);
      store.addEvent(user.id, 'join', null);
      res.setHeader('Set-Cookie', cookie(token));
      return send(res, 201, { user: publicUser(user) });
    }

    const auth = authenticate(req);
    if (!auth) throw new HttpError(401, 'auth');
    const { user, tokenHash } = auth;
    const route = `${method} ${path}`;

    if (route === 'GET /api/me') {
      return send(res, 200, {
        user: publicUser(user), lamps: store.lampsOf(user.id).map(publicLamp), model: llm.configured,
        // What the notice names, and her last answer to it.
        ai: { on: llm.configured, provider: provider || null, version: AI_NOTICE.version },
        consent: publicConsent(store.consentOf(user.id)),
        // Her lamps, and the UUID the app passes to the App Store so a purchase names this account.
        wallet: publicWallet(user.id), appAccountToken: store.appAccountToken(user.id),
      });
    }

    // A purchase from the app: the App Store's signed transaction, checked, counted once.
    if (route === 'POST /api/iap/verify') {
      if (!iap.configured) throw new HttpError(503, 'purchases off');
      const b = await readJson(req, 64 * 1024);
      let t;
      try {
        t = iap.transaction(b.signedTransaction);
      } catch (e) {
        if (e instanceof IapError) return send(res, 400, { error: 'purchase', reason: e.code });
        throw e;
      }
      // Bought for this account, and no other: the app passes her token to the App Store.
      if (!t.appAccountToken || t.appAccountToken !== store.appAccountToken(user.id)) throw new HttpError(403, 'account');
      const known = store.purchase(t.transactionId);
      if (known && known.user_id !== user.id) throw new HttpError(409, 'owned');
      const added = store.addPurchase(user.id, t);
      return send(res, 200, { added, lamps: t.revoked ? 0 : t.lamps, wallet: publicWallet(user.id) });
    }

    // The web preview has no App Store: with PREVIEW_FREE_LAMPS=1 the next lamp is on the house,
    // once she has none left.
    if (route === 'POST /api/lamp/gift') {
      if (!cfg.previewFreeLamps) throw new HttpError(404, 'not found');
      let given = false;
      if (store.wallet(user.id).balance < 1) {
        given = store.addPurchase(user.id, {
          transactionId: `gift-${randomBytes(12).toString('hex')}`, productId: 'preview.gift', lamps: 1, environment: 'Preview',
        });
      }
      return send(res, 200, { given, wallet: publicWallet(user.id) });
    }

    // Her answer to the notice: both agreements, or not. Only the notice as it reads now can be answered.
    if (route === 'POST /api/consent') {
      const b = await readJson(req);
      if (typeof b.ai !== 'boolean' || typeof b.health !== 'boolean') throw new HttpError(400, 'input');
      if (b.version !== AI_NOTICE.version) throw new HttpError(409, 'version');
      store.addConsent(user.id, { version: AI_NOTICE.version, provider, ai: b.ai, health: b.health });
      return send(res, 200, { consent: publicConsent(store.consentOf(user.id)) });
    }

    // Deleting the account (App Review 5.1.1(v)). The page asks twice before it calls this, and it
    // must say what it is doing. Not while one of her model jobs is still running: its rows would follow.
    if (route === 'POST /api/account/delete') {
      const b = await readJson(req);
      if (b.confirm !== 'delete') throw new HttpError(400, 'input');
      if (inflight.has(user.id)) throw new HttpError(429, 'busy');
      store.deleteUser(user.id);
      store.addEvent(null, 'deleted', null);
      res.setHeader('Set-Cookie', clearCookie());
      return send(res, 200, { ok: true });
    }

    if (route === 'POST /api/logout') {
      store.deleteSession(tokenHash);
      res.setHeader('Set-Cookie', clearCookie());
      return send(res, 200, { ok: true });
    }

    if (route === 'POST /api/profile') {
      const b = await readJson(req);
      if (!Number.isInteger(b.mansion) || b.mansion < 0 || b.mansion > 26 || !GUARDIAN_KEYS.includes(b.guardian)) {
        throw new HttpError(400, 'input');
      }
      store.setProfile(user.id, b.mansion, b.guardian);
      return send(res, 200, { ok: true });
    }

    if (route === 'POST /api/restate') {
      const b = await readJson(req);
      const text = str(b.text, 800);
      if (!shadowOf(b.door, b.shadow) || !text || text.length < 2) throw new HttpError(400, 'input');
      let probe = null;
      if (b.probe) {
        const question = str(b.probe.question, 160);
        const answer = str(b.probe.answer, 160);
        if (!question || !answer) throw new HttpError(400, 'input');
        probe = { question, answer };
      }
      const rejected = Array.isArray(b.rejected) ? b.rejected.map((x) => str(x, 300)).filter(Boolean).slice(0, 3) : [];
      // Her own calendar day, for "on Thursday". Within a day of the server's, or the server's.
      const asked = parseDayKey(b.today);
      const serverDay = civilOf(new Date(), 0);
      const today = dayKey(asked && Math.abs(daysBetween(serverDay, asked)) <= 1 ? asked : serverDay);
      // The matter this belongs to: the one she is in, or a new one.
      const matter = store.matter(b.matter, user.id) || store.newMatter(user.id);
      const reply = (body) => send(res, 200, { ...body, matter: matter.id });
      if (flagsCrisis(text) || (probe && flagsCrisis(probe.answer))) {
        store.addEvent(null, 'crisis', { where: 'restate-server' });
        return reply({ crisis: true });
      }
      if (declineOf(text) || (probe && declineOf(probe.answer))) {
        store.setDeclined(matter.id);
        store.addEvent(user.id, 'decline', { where: 'server' });
        return reply({ decline: declineOf(text) || declineOf(probe.answer) });
      }
      const out = await modelJob(user, 'restate', cfg.limits.restatePerDay, (useModel) => {
        if (useModel) store.countRestate(matter.id);
        return restate(llm, { door: b.door, shadow: b.shadow, text, probe, rejected, today, useModel });
      }, { allowed: matter.restates < MATTER_LIMITS.restate && consented(store.consentOf(user.id)) });
      if (out.crisis) store.addEvent(null, 'crisis', { where: 'restate-model' });
      if (out.decline) {
        store.setDeclined(matter.id);
        store.addEvent(user.id, 'decline', { where: 'model' });
      }
      if (out.route) store.setRoute(matter.id, out.route);
      return reply(out);
    }

    if (route === 'POST /api/reading') {
      const b = await readJson(req);
      const line = str(b.line, 300);
      const text = str(b.text, 800);
      const object = b.object == null ? null : b.object;
      if (!shadowOf(b.door, b.shadow) || !line || !text || !(b.grade in GRADES)
        || (object !== null && !OBJECTS.has(object)) || typeof b.still !== 'boolean') {
        throw new HttpError(400, 'input');
      }
      if (flagsCrisis(text) || flagsCrisis(line)) {
        store.addEvent(null, 'crisis', { where: 'reading-server' });
        return send(res, 200, { crisis: true });
      }
      const matter = store.matter(b.matter, user.id) || store.newMatter(user.id);
      if (declineOf(text) || declineOf(line)) {
        store.setDeclined(matter.id);
        store.addEvent(user.id, 'decline', { where: 'server' });
        return send(res, 200, { decline: declineOf(text) || declineOf(line), matter: matter.id });
      }
      // The reading is where a new matter needs its lamp (doc 07 §9.1). Never before the help page.
      if (store.wallet(user.id).balance < 1) throw new HttpError(402, 'lamp');
      const out = await modelJob(user, 'reading', cfg.limits.readingPerDay, (useModel) => {
        if (useModel) store.countReading(matter.id);
        return reading(llm, { door: b.door, shadow: b.shadow, grade: b.grade, line, text, object, still: b.still, useModel });
      }, { allowed: matter.readings < MATTER_LIMITS.reading && consented(store.consentOf(user.id)) });
      if (out.crisis) store.addEvent(null, 'crisis', { where: 'reading-model' });
      return send(res, 200, { ...out, matter: matter.id });
    }

    if (route === 'POST /api/lamp') {
      const b = await readJson(req);
      const sealed = parseDayKey(b.sealedDay);
      const near = sealed && Math.abs(daysBetween(civilOf(new Date(), 0), sealed)) <= 2;
      if (!near || !shadowOf(b.door, b.shadow) || !(b.block in BLOCK_NAMES) || !REMEDY_KEYS.includes(b.remedy)
        || !Number.isInteger(b.lot) || b.lot < 1 || b.lot > 64 || !(b.grade in GRADES)
        || !Number.isInteger(b.loosenNight) || b.loosenNight < 2 || b.loosenNight > 7) {
        throw new HttpError(400, 'input');
      }
      // One lamp burns at a time. One left untended for LAPSE_DAYS no longer counts, and is closed as lapsed.
      const burning = store.litLamp(user.id);
      if (burning) {
        const last = store.lastTend(burning.id);
        const idle = daysBetween(parseDayKey(last?.day || burning.sealed_day), sealed);
        if (idle <= LAPSE_DAYS) throw new HttpError(409, 'lit');
        store.closeLamp(burning.id, 'lapsed', dayKey(sealed));
      }
      if (store.wallet(user.id).balance < 1) throw new HttpError(402, 'lamp');
      const id = store.addLamp(user.id, {
        sealedDay: dayKey(sealed), door: b.door, shadow: b.shadow, block: b.block, remedy: b.remedy,
        lot: b.lot, grade: b.grade, loosenNight: b.loosenNight, matterId: store.matter(b.matter, user.id)?.id,
      });
      return send(res, 201, { id, night: 1 });
    }

    if (route === 'POST /api/lamp/tend') {
      const b = await readJson(req);
      const lamp = typeof b.id === 'string' ? store.lamp(b.id, user.id) : null;
      if (!lamp) throw new HttpError(404, 'lamp');
      // The lamp waits for her through missed nights, however many: it stops waiting only when another is
      // lit after LAPSE_DAYS untended, and then it is closed as lapsed and tends no more.
      if (lamp.status !== 'lit') throw new HttpError(409, lamp.status);
      const day = parseDayKey(b.day);
      const since = day ? daysBetween(parseDayKey(lamp.sealed_day), day) : -1;
      if (since < 0) throw new HttpError(400, 'input');
      const last = store.lastTend(lamp.id);
      if (last.day === dayKey(day)) return send(res, 200, { night: last.night, already: true });
      const gap = daysBetween(parseDayKey(last.day), day);
      if (gap < 0) throw new HttpError(400, 'input');
      if (last.night >= 7) return send(res, 200, { night: 7, done: true });
      const night = last.night + 1;
      store.addTend(lamp.id, night, dayKey(day));
      return send(res, 200, { night, missed: gap > 1 });
    }

    // A lamp closes once, after its seventh night: tied on that night ("Not yet"), or returned on a
    // night after it ("It has"). Returning the vow costs nothing.
    if (route === 'POST /api/lamp/close') {
      const b = await readJson(req);
      const lamp = typeof b.id === 'string' ? store.lamp(b.id, user.id) : null;
      if (!lamp) throw new HttpError(404, 'lamp');
      if (!['returned', 'tied'].includes(b.outcome)) throw new HttpError(400, 'input');
      if (lamp.status !== 'lit') return send(res, 200, { status: lamp.status, already: true });
      const last = store.lastTend(lamp.id);
      if (!last || last.night < 7) throw new HttpError(409, 'not yet');
      const day = parseDayKey(b.day);
      const after = day ? daysBetween(parseDayKey(last.day), day) : -1;
      if (after < (b.outcome === 'returned' ? 1 : 0)) throw new HttpError(400, 'input');
      store.closeLamp(lamp.id, b.outcome, dayKey(day));
      return send(res, 200, { status: b.outcome });
    }

    if (route === 'POST /api/event') {
      const b = await readJson(req);
      const allowed = EVENTS[b.name];
      if (!allowed) throw new HttpError(400, 'input');
      let props = null;
      if (b.props && typeof b.props === 'object') {
        props = {};
        for (const k of allowed) {
          const v = b.props[k];
          if (typeof v === 'number' && Number.isFinite(v)) props[k] = v;
          else if (typeof v === 'boolean') props[k] = v;
          else if (typeof v === 'string' && /^[a-z0-9_-]{1,24}$/i.test(v)) props[k] = v;
        }
      }
      store.addEvent(UNTIED.has(b.name) ? null : user.id, b.name, props);
      return send(res, 200, { ok: true });
    }

    throw new HttpError(404, 'not found');
  }

  return async function handle(req, res) {
    const t0 = Date.now();
    let path = '/';
    try {
      path = new URL(req.url, 'http://localhost').pathname;
      securityHeaders(res);
      if (path.startsWith('/api/')) {
        res.setHeader('Cache-Control', 'no-store');
        await api(req, res, path);
      } else {
        serveStatic(req, res, path);
      }
    } catch (e) {
      if (e instanceof HttpError) send(res, e.status, { error: e.code });
      else {
        log(`error ${req.method} ${path}: ${e?.message}`);
        if (!res.headersSent) send(res, 500, { error: 'server' });
      }
    } finally {
      if (path.startsWith('/api/')) log(`${req.method} ${path} ${res.statusCode} ${Date.now() - t0}ms`);
    }
  };
}

// ---------------------------------------------------------------- plumbing

function securityHeaders(res) {
  res.setHeader('Content-Security-Policy', [
    "default-src 'self'", "img-src 'self' data: blob:", "style-src 'self' 'unsafe-inline'", "font-src 'self'",
    "script-src 'self'", "connect-src 'self'", "frame-ancestors 'none'", "base-uri 'none'", "form-action 'self'",
  ].join('; '));
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
}

function send(res, status, body) {
  const json = JSON.stringify(body);
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Content-Length', Buffer.byteLength(json));
  res.end(json);
}

function readJson(req, limit = 16 * 1024) {
  return new Promise((resolve, reject) => {
    if (!String(req.headers['content-type'] || '').startsWith('application/json')) {
      reject(new HttpError(415, 'json only'));
      req.resume();
      return;
    }
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size <= limit) chunks.push(c);
      else if (size > 1024 * 1024) req.destroy();
    });
    req.on('end', () => {
      if (size > limit) return reject(new HttpError(413, 'too large'));
      try {
        const v = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
        resolve(v && typeof v === 'object' && !Array.isArray(v) ? v : {});
      } catch {
        reject(new HttpError(400, 'bad json'));
      }
    });
    req.on('error', () => reject(new HttpError(400, 'aborted')));
  });
}

const MIME = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.txt': 'text/plain; charset=utf-8',
};

const STATIC_ROOTS = [
  ['/assets/plates/', join(IOS_RESOURCES, 'Plates')],
  ['/assets/fonts/', join(IOS_RESOURCES, 'Fonts')],
];

function serveStatic(req, res, path) {
  if (req.method !== 'GET' && req.method !== 'HEAD') throw new HttpError(405, 'method');
  let root = WEB_DIR;
  let rel = path === '/' ? 'index.html' : path.slice(1);
  for (const [prefix, dir] of STATIC_ROOTS) {
    if (path.startsWith(prefix)) { root = dir; rel = path.slice(prefix.length); }
  }
  let decoded;
  try { decoded = decodeURIComponent(rel); } catch { throw new HttpError(400, 'path'); }
  if (decoded.split('/').some((seg) => seg.startsWith('.'))) throw new HttpError(404, 'not found');
  const full = normalize(join(root, decoded));
  if (!full.startsWith(root + sep)) throw new HttpError(404, 'not found');
  const type = MIME[extname(full).toLowerCase()];
  let stat;
  try { stat = statSync(full); } catch { stat = null; }
  if (!stat || !stat.isFile() || !type) throw new HttpError(404, 'not found');
  res.statusCode = 200;
  res.setHeader('Content-Type', type);
  res.setHeader('Content-Length', stat.size);
  res.setHeader('Cache-Control', root === WEB_DIR ? 'no-cache' : 'public, max-age=86400');
  if (req.method === 'HEAD') return res.end();
  createReadStream(full).pipe(res);
}
