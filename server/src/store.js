// SQLite storage. What is kept: invitations, anonymous accounts, sessions (hashed), the derived
// chart (mansion and guardian, never the birth date), lamps (door, shadow, block, remedy, lot:
// no words), nights tended, usage counters, and funnel events with small enumerated props.
// Nothing she types is ever stored.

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
`;

export function openStore(path) {
  if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true });
  const db = new DatabaseSync(path);
  if (path !== ':memory:') db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec(SCHEMA);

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
    insertLamp: q(`INSERT INTO lamps (id, user_id, created_at, sealed_day, door, shadow, block, remedy, lot, grade, loosen_night)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`),
    lamp: q('SELECT * FROM lamps WHERE id = ? AND user_id = ?'),
    lampsOf: q('SELECT id, sealed_day, door, shadow, block, remedy, lot, grade, loosen_night, status FROM lamps WHERE user_id = ? ORDER BY created_at'),
    lastTend: q('SELECT * FROM tends WHERE lamp_id = ? ORDER BY night DESC LIMIT 1'),
    insertTend: q('INSERT INTO tends (lamp_id, night, day, at) VALUES (?, ?, ?, ?)'),
    insertEvent: q('INSERT INTO events (user_id, at, name, props) VALUES (?, ?, ?, ?)'),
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

    addLamp(userId, l) {
      const id = randomUUID();
      s.insertLamp.run(id, userId, Date.now(), l.sealedDay, l.door, l.shadow, l.block, l.remedy, l.lot, l.grade, l.loosenNight);
      s.insertTend.run(id, 1, l.sealedDay, Date.now());
      return id;
    },
    lamp: (id, userId) => s.lamp.get(id, userId) || null,
    lampsOf: (userId) => s.lampsOf.all(userId),
    lastTend: (lampId) => s.lastTend.get(lampId) || null,
    addTend: (lampId, night, day) => s.insertTend.run(lampId, night, day, Date.now()),

    addEvent: (userId, name, props) => s.insertEvent.run(userId, Date.now(), name, props ? JSON.stringify(props) : null),
  };
}
