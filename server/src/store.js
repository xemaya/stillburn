// SQLite storage. What is kept: invitations, anonymous accounts, sessions (hashed), the derived
// chart (mansion and guardian, never the birth date), matters (only how many model calls each has
// had, and the route the guardian took), lamps (door, shadow, block, remedy, lot: no words), nights
// tended, usage counters, funnel events with small enumerated props, and her answers to the notice
// before her words go to the model (version, provider named, the two agreements, when).
// Nothing she types is ever stored, and nor is why a matter was turned away.
// Deleting an account removes its rows from every table (deleteUser); deleted rows are overwritten.

import { DatabaseSync } from 'node:sqlite';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { randomUUID } from 'node:crypto';

const SCHEMA = `
CREATE TABLE IF NOT EXISTS invites (
  code TEXT PRIMARY KEY,
  label TEXT,
  max_uses INTEGER NOT NULL DEFAULT 1,
  uses INTEGER NOT NULL DEFAULT 0,
  revoked INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  created_at INTEGER NOT NULL,
  invite_code TEXT REFERENCES invites(code),
  guardian TEXT,
  mansion INTEGER,
  last_seen INTEGER
);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS sessions_user ON sessions(user_id);
CREATE TABLE IF NOT EXISTS matters (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  restates INTEGER NOT NULL DEFAULT 0,
  readings INTEGER NOT NULL DEFAULT 0,
  route TEXT,
  declined INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS matters_user ON matters(user_id);
CREATE TABLE IF NOT EXISTS lamps (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  sealed_day TEXT NOT NULL,
  door TEXT NOT NULL,
  shadow TEXT NOT NULL,
  block TEXT NOT NULL,
  remedy TEXT NOT NULL,
  lot INTEGER,
  grade TEXT,
  loosen_night INTEGER,
  status TEXT NOT NULL DEFAULT 'lit'
);
CREATE INDEX IF NOT EXISTS lamps_user ON lamps(user_id);
CREATE TABLE IF NOT EXISTS tends (
  lamp_id TEXT NOT NULL REFERENCES lamps(id) ON DELETE CASCADE,
  night INTEGER NOT NULL,
  day TEXT NOT NULL,
  at INTEGER NOT NULL,
  PRIMARY KEY (lamp_id, night)
);
CREATE TABLE IF NOT EXISTS usage (
  user_id TEXT NOT NULL,
  day TEXT NOT NULL,
  kind TEXT NOT NULL,
  n INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, day, kind)
);
CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id TEXT,
  at INTEGER NOT NULL,
  name TEXT NOT NULL,
  props TEXT
);
-- Her answers to the notice before her words go to the model: which version of the notice, the
-- provider it named, each of the two agreements, and when. A new row each time she answers, so
-- what she agreed to can always be shown; the latest row is the one that counts.
CREATE TABLE IF NOT EXISTS consents (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  version TEXT NOT NULL,
  provider TEXT NOT NULL,
  ai INTEGER NOT NULL,
  health INTEGER NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS consents_user ON consents(user_id, id);
`;

export function openStore(path) {
  if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true });
  const db = new DatabaseSync(path);
  if (path !== ':memory:') db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');
  // What is deleted is overwritten, not left in free pages.
  db.exec('PRAGMA secure_delete = ON;');
  db.exec(SCHEMA);
  // Columns added after the first prototype.
  const has = (table, col) => db.prepare(`PRAGMA table_info(${table})`).all().some((c) => c.name === col);
  if (!has('lamps', 'matter_id')) db.exec('ALTER TABLE lamps ADD COLUMN matter_id TEXT');
  // status: lit, then returned (the vow, the night after "It has") or tied (the seventh night, "Not yet").
  if (!has('lamps', 'closed_day')) db.exec('ALTER TABLE lamps ADD COLUMN closed_day TEXT');

  const q = (sql) => db.prepare(sql);
  const s = {
    insertInvite: q('INSERT INTO invites (code, label, max_uses, created_at) VALUES (?, ?, ?, ?)'),
    redeem: q('UPDATE invites SET uses = uses + 1 WHERE code = ? AND revoked = 0 AND uses < max_uses'),
    openInvite: q('SELECT * FROM invites WHERE revoked = 0 AND uses < max_uses ORDER BY created_at LIMIT 1'),
    listInvites: q('SELECT * FROM invites ORDER BY created_at'),
    revoke: q('UPDATE invites SET revoked = 1 WHERE code = ?'),
    insertUser: q('INSERT INTO users (id, created_at, invite_code, last_seen) VALUES (?, ?, ?, ?)'),
    user: q('SELECT * FROM users WHERE id = ?'),
    touch: q('UPDATE users SET last_seen = ? WHERE id = ?'),
    profile: q('UPDATE users SET mansion = ?, guardian = ? WHERE id = ?'),
    insertSession: q('INSERT INTO sessions (token_hash, user_id, created_at, expires_at) VALUES (?, ?, ?, ?)'),
    session: q('SELECT * FROM sessions WHERE token_hash = ?'),
    deleteSession: q('DELETE FROM sessions WHERE token_hash = ?'),
    usage: q('SELECT n FROM usage WHERE user_id = ? AND day = ? AND kind = ?'),
    bump: q(`INSERT INTO usage (user_id, day, kind, n) VALUES (?, ?, ?, 1)
             ON CONFLICT (user_id, day, kind) DO UPDATE SET n = n + 1`),
    insertMatter: q('INSERT INTO matters (id, user_id, created_at) VALUES (?, ?, ?)'),
    matter: q('SELECT * FROM matters WHERE id = ? AND user_id = ?'),
    bumpRestates: q('UPDATE matters SET restates = restates + 1 WHERE id = ?'),
    bumpReadings: q('UPDATE matters SET readings = readings + 1 WHERE id = ?'),
    route: q('UPDATE matters SET route = ? WHERE id = ?'),
    decline: q('UPDATE matters SET declined = 1 WHERE id = ?'),
    insertLamp: q(`INSERT INTO lamps (id, user_id, created_at, sealed_day, door, shadow, block, remedy, lot, grade, loosen_night, matter_id)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`),
    lamp: q('SELECT * FROM lamps WHERE id = ? AND user_id = ?'),
    lampsOf: q('SELECT id, sealed_day, door, shadow, block, remedy, lot, grade, loosen_night, status FROM lamps WHERE user_id = ? ORDER BY created_at'),
    lastTend: q('SELECT * FROM tends WHERE lamp_id = ? ORDER BY night DESC LIMIT 1'),
    closeLamp: q("UPDATE lamps SET status = ?, closed_day = ? WHERE id = ? AND status = 'lit'"),
    insertTend: q('INSERT INTO tends (lamp_id, night, day, at) VALUES (?, ?, ?, ?)'),
    insertEvent: q('INSERT INTO events (user_id, at, name, props) VALUES (?, ?, ?, ?)'),
    insertConsent: q('INSERT INTO consents (user_id, version, provider, ai, health, at) VALUES (?, ?, ?, ?, ?, ?)'),
    consent: q('SELECT * FROM consents WHERE user_id = ? ORDER BY id DESC LIMIT 1'),
    // Everything kept for one account, table by table, the account last.
    forget: [
      q('DELETE FROM tends WHERE lamp_id IN (SELECT id FROM lamps WHERE user_id = ?)'),
      q('DELETE FROM lamps WHERE user_id = ?'),
      q('DELETE FROM matters WHERE user_id = ?'),
      q('DELETE FROM consents WHERE user_id = ?'),
      q('DELETE FROM usage WHERE user_id = ?'),
      q('DELETE FROM events WHERE user_id = ?'),
      q('DELETE FROM sessions WHERE user_id = ?'),
      q('DELETE FROM users WHERE id = ?'),
    ],
  };

  return {
    db,
    close: () => db.close(),

    createInvite({ code, label = null, maxUses = 1 }) {
      s.insertInvite.run(code, label, maxUses, Date.now());
      return { code, label, maxUses };
    },
    /** Use one seat of an invitation. True if there was one left. */
    redeemInvite: (code) => s.redeem.run(code).changes === 1,
    openInvite: () => s.openInvite.get() || null,
    listInvites: () => s.listInvites.all(),
    revokeInvite: (code) => s.revoke.run(code).changes === 1,

    createUser(inviteCode) {
      const id = randomUUID();
      const now = Date.now();
      s.insertUser.run(id, now, inviteCode, now);
      return s.user.get(id);
    },
    user: (id) => s.user.get(id) || null,
    touchUser: (id) => s.touch.run(Date.now(), id),
    setProfile: (id, mansion, guardian) => s.profile.run(mansion, guardian, id),

    createSession(tokenHash, userId, ttlMs) {
      const now = Date.now();
      s.insertSession.run(tokenHash, userId, now, now + ttlMs);
    },
    session(tokenHash) {
      const row = s.session.get(tokenHash);
      if (!row) return null;
      if (row.expires_at < Date.now()) {
        s.deleteSession.run(tokenHash);
        return null;
      }
      return row;
    },
    deleteSession: (tokenHash) => s.deleteSession.run(tokenHash),

    usage: (userId, day, kind) => s.usage.get(userId, day, kind)?.n || 0,
    bumpUsage: (userId, day, kind) => s.bump.run(userId, day, kind),

    /** One matter: from the first restatement to its lamp. The model is called a bounded number of times per matter. */
    newMatter(userId) {
      const id = randomUUID();
      s.insertMatter.run(id, userId, Date.now());
      return s.matter.get(id, userId);
    },
    matter: (id, userId) => (typeof id === 'string' && id.length <= 64 ? s.matter.get(id, userId) || null : null),
    countRestate: (id) => s.bumpRestates.run(id),
    countReading: (id) => s.bumpReadings.run(id),
    setRoute: (id, route) => s.route.run(route, id),
    setDeclined: (id) => s.decline.run(id),

    addLamp(userId, l) {
      const id = randomUUID();
      s.insertLamp.run(id, userId, Date.now(), l.sealedDay, l.door, l.shadow, l.block, l.remedy, l.lot, l.grade, l.loosenNight,
        l.matterId || null);
      s.insertTend.run(id, 1, l.sealedDay, Date.now());
      return id;
    },
    lamp: (id, userId) => s.lamp.get(id, userId) || null,
    lampsOf: (userId) => s.lampsOf.all(userId),
    lastTend: (lampId) => s.lastTend.get(lampId) || null,
    addTend: (lampId, night, day) => s.insertTend.run(lampId, night, day, Date.now()),
    closeLamp: (lampId, status, day) => s.closeLamp.run(status, day, lampId),

    addEvent: (userId, name, props) => s.insertEvent.run(userId, Date.now(), name, props ? JSON.stringify(props) : null),

    /** Her answer to the notice. Never overwritten: the latest one counts. */
    addConsent(userId, { version, provider, ai, health }) {
      s.insertConsent.run(userId, version, provider, ai ? 1 : 0, health ? 1 : 0, Date.now());
    },
    consentOf: (userId) => s.consent.get(userId) || null,

    /** Delete an account and every row kept for it, in one go: all of it, or nothing. */
    deleteUser(userId) {
      db.exec('BEGIN IMMEDIATE');
      try {
        for (const st of s.forget) st.run(userId);
        db.exec('COMMIT');
      } catch (e) {
        db.exec('ROLLBACK');
        throw e;
      }
    },
  };
}
