// The funnel of the first run, how many come back to tend the lamp, and the lamps bought and used.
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
console.log(`  where the next lamp is offered: ${list(byValue('paywall', 'choice'))}`);
console.log(`Nightly answers: ${list(byValue('night', 'answer'))}`);
console.log(`Routes planned: ${list(byValue('plan', 'route'))}`);
const marks = db.prepare(`SELECT COUNT(*) AS n, COALESCE(SUM(json_extract(props, '$.saved')), 0) AS kept
  FROM events WHERE name = ?`);
const marked = marks.get('mark');
const again = marks.get('markAgain');
console.log(`Marks given: ${marked.n}, kept ${marked.kept}; opened again from the lamp: ${again.n}, kept ${again.kept}`);

// Lamps bought and used (doc 07 §9.1). The first lamp is free; 'Preview' lamps were given in the web preview.
const row = (sql) => db.prepare(sql).get();
const bought = row(`SELECT COALESCE(SUM(lamps), 0) AS lamps, COALESCE(SUM(revoked_lamps), 0) AS refunded,
  COUNT(*) AS n, COUNT(DISTINCT user_id) AS people FROM purchases WHERE environment != 'Preview'`);
const given = row("SELECT COALESCE(SUM(lamps), 0) AS lamps FROM purchases WHERE environment = 'Preview'").lamps;
const lit = row('SELECT COUNT(*) AS lamps, COUNT(DISTINCT user_id) AS people FROM lamps');
console.log(`\nLamps bought: ${bought.lamps} in ${bought.n} purchases by ${bought.people} people, ${bought.refunded} taken back by refunds`);
const byProduct = db.prepare(`SELECT product_id AS v, environment AS e, COUNT(*) AS n FROM purchases
  WHERE environment != 'Preview' GROUP BY product_id, environment ORDER BY n DESC`).all();
console.log(`  by product: ${byProduct.map((r) => `${r.v} (${r.e}) ${r.n}`).join(', ') || 'none'}`);
console.log(`Lamps given in the preview: ${given}`);
console.log(`Lamps used: ${lit.lamps} by ${lit.people} people, ${lit.lamps - lit.people} past their free one`);

const one = (sql) => db.prepare(sql).get().n;
console.log(`\nTurned away: ${one("SELECT COUNT(*) AS n FROM events WHERE name = 'decline'")}`);
console.log(`Crisis page shown: ${one("SELECT COUNT(*) AS n FROM events WHERE name = 'crisis'")}`);
console.log(`Accounts erased: ${one("SELECT COUNT(*) AS n FROM events WHERE name = 'deleted'")}`);
store.close();
