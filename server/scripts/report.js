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

const crisis = db.prepare("SELECT COUNT(*) AS n FROM events WHERE name = 'crisis'").get().n;
console.log(`\nCrisis page shown: ${crisis}`);
store.close();
