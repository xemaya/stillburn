// The funnel of the first run, and how many come back to tend the lamp.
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

const vows = db.prepare(`SELECT json_extract(props, '$.answer') AS a, COUNT(*) AS n FROM events WHERE name = 'vow' GROUP BY a`).all();
console.log(`  seventh night: ${vows.map((r) => `${r.a} ${r.n}`).join(', ') || 'none yet'}; vows returned ${count.get('returned').n}; burned down ${count.get('burned').n}`);

// The phone logs where:'phone' when its own check catches it; the server logs its own catches.
const crisis = db.prepare("SELECT COUNT(DISTINCT user_id || '/' || date(at / 1000, 'unixepoch')) AS n FROM events WHERE name = 'crisis'").get().n;
console.log(`\nCrisis page shown (people-days): ${crisis}`);
store.close();
