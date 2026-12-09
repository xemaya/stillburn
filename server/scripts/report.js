// The funnel of the first run, and how many come back to tend the lamp.
//   node server/scripts/report.js

import { configFrom, loadDotEnv } from '../src/config.js';
import { openStore } from '../src/store.js';

loadDotEnv();
const store = openStore(configFrom().dbPath);
const { db } = store;

const steps = ['join', 'arrive', 'breath', 'take', 'birth', 'wipe', 'eyes', 'seal', 'door', 'shadow', 'tell',
  'restate', 'confirm', 'turn', 'reading', 'clear', 'lamp'];
const count = db.prepare('SELECT COUNT(DISTINCT user_id) AS n FROM events WHERE name = ?');
const joined = count.get('join').n || 0;
console.log('First run (people who reached each step)');
for (const s of steps) {
  const n = count.get(s).n;
  const pct = joined ? ` ${Math.round((100 * n) / joined)}%` : '';
  console.log(`  ${s.padEnd(8)} ${String(n).padStart(4)}${pct}`);
}

const lamps = db.prepare('SELECT COUNT(*) AS n FROM lamps').get().n;
console.log(`\nLamps lit: ${lamps}`);
for (let night = 2; night <= 7; night++) {
  const n = db.prepare('SELECT COUNT(*) AS n FROM tends WHERE night = ?').get(night).n;
  const pct = lamps ? ` ${Math.round((100 * n) / lamps)}%` : '';
  console.log(`  night ${night}: ${String(n).padStart(4)}${pct}`);
}

// How the lamps ended, and what she said on the way (doc 12 §7, §13).
const byValue = (name, key) => db.prepare(
  `SELECT json_extract(props, '$.${key}') AS v, COUNT(*) AS n FROM events WHERE name = ? GROUP BY v ORDER BY n DESC`,
).all(name);
const list = (rows) => rows.map((r) => `${r.v ?? r.status} ${r.n}`).join(', ') || 'none';
console.log(`\nLamps by status: ${list(db.prepare('SELECT status, COUNT(*) AS n FROM lamps GROUP BY status').all())}`);
console.log(`  "Has it given?": ${list(byValue('vow', 'answer'))}`);
console.log(`  at the shop: ${list(byValue('shop', 'choice'))}`);
console.log(`Nightly answers: ${list(byValue('night', 'answer'))}`);
console.log(`Routes planned: ${list(byValue('plan', 'route'))}`);

const one = (sql) => db.prepare(sql).get().n;
console.log(`\nTurned away: ${one("SELECT COUNT(*) AS n FROM events WHERE name = 'decline'")}`);
console.log(`Crisis page shown: ${one("SELECT COUNT(*) AS n FROM events WHERE name = 'crisis'")}`);
store.close();
