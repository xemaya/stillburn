// The funnel of the first run, how many come back to tend the lamp, and the lamps bought and used.
//   node server/scripts/report.js

import { configFrom, loadDotEnv } from '../src/config.js';
import { openStore } from '../src/store.js';

loadDotEnv();
const store = openStore(configFrom().dbPath);
const { db } = store;

const count = db.prepare('SELECT COUNT(DISTINCT user_id) AS n FROM events WHERE name = ?');
const pct = (n, of) => (of ? ` ${String(Math.round((100 * n) / of)).padStart(3)}%` : '');
const show = (title, steps, base) => {
  const of = count.get(base).n || 0;
  console.log(title);
  for (const s of steps) {
    const n = count.get(s).n;
    console.log(`  ${s.padEnd(8)} ${String(n).padStart(4)}${pct(n, of)}`);
  }
};

// The first run ends at the main screen ('home').
show('First run (people who reached each step, of those who joined)',
  ['join', 'arrive', 'breath', 'take', 'birth', 'appear', 'seal', 'home'], 'join');

// Coming back: on how many different days each person has opened the main screen.
const days = db.prepare(`SELECT user_id, COUNT(DISTINCT date(at / 1000, 'unixepoch', 'localtime')) AS d
  FROM events WHERE name = 'home' GROUP BY user_id`).all();
const homed = days.length;
console.log('\nComing back (people who opened the main screen on at least n days)');
for (const n of [2, 3, 7, 14]) {
  const k = days.filter((r) => r.d >= n).length;
  console.log(`  ${String(n).padStart(2)} days ${String(k).padStart(4)}${pct(k, homed)}`);
}
// The first main screen of each person's day: what she found, not the returns within a visit.
const dust = db.prepare(`SELECT json_extract(e.props, '$.dust') AS level, COUNT(*) AS n FROM events e
  JOIN (SELECT user_id, date(at / 1000, 'unixepoch', 'localtime') AS d, MIN(at) AS first FROM events
        WHERE name = 'home' GROUP BY user_id, d) f ON f.user_id = e.user_id AND f.first = e.at
  WHERE e.name = 'home' GROUP BY level ORDER BY level`).all();
console.log(`  dust on arrival: ${dust.map((r) => `level ${r.level ?? '?'} ${r.n}`).join(', ') || 'none yet'}`);

// The asking is optional, so it is counted from those who chose it.
console.log('');
show('Asking (of those who tapped "I have something on my mind")',
  ['ask', 'door', 'shadow', 'tell', 'restate', 'confirm', 'turn', 'reading', 'clear', 'lamp'], 'ask');
const notnow = db.prepare(`SELECT json_extract(props, '$.where') AS where_, COUNT(*) AS n FROM events
  WHERE name = 'notnow' GROUP BY where_`).all();
console.log(`  turned back: ${notnow.map((r) => `${r.where_} ${r.n}`).join(', ') || 'none'}`);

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
