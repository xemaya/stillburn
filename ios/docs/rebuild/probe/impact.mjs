import { readFileSync } from 'node:fs';
const MANSIONS = ['cluster','net','beak','three','well','ghost','willow','star','bow','wings','chariot','horn','neck','root','chamber','heart','tail','basket','ladle','maiden','void','rooftop','hall','wall','stride','tether','granary'];
const OPENS = ['hall','stride','granary','net','three','ghost','bow','horn','root','heart','ladle','void'].map((k) => MANSIONS.indexOf(k));
const parse = (f) => readFileSync(f, 'utf8').trim().split('\n').map((l) => { const [k, m, d, y] = l.split(' '); return { k, m: Math.min(12, Math.max(1, parseInt(m, 10) || 1)), d: parseInt(d, 10) || 1, y: +y }; });
const node = parse('node-lunar.txt');
const sys = readFileSync('jsc-lunar.txt', 'utf8').trim().split('\n').map((l) => { const [k, m, d, y] = l.split(' '); return { k, m: Math.min(12, Math.max(1, parseInt(m, 10) || 1)), d: parseInt(d, 10) || 1, y: +y }; });
const mansion = (x) => (OPENS[x.m - 1] + x.d - 1) % 27;
const branch = (x) => (((x.y - 4) % 12) + 12) % 12;
let md = 0, man = 0, br = 0; const manDays = [], brDays = [];
for (let i = 0; i < node.length; i++) {
  const a = node[i], b = sys[i];
  if (a.m !== b.m || a.d !== b.d) md++;
  if (mansion(a) !== mansion(b)) { man++; manDays.push(`${a.k} node:${MANSIONS[mansion(a)]} sys:${MANSIONS[mansion(b)]}`); }
  if (branch(a) !== branch(b)) { br++; brDays.push(a.k); }
}
console.log({ monthOrDayDiffers: md, mansionDiffers: man, yearBranchDiffers: br });
const byMonth = {};
for (const s of manDays) { const k = s.slice(0, 7); byMonth[k] = (byMonth[k] || 0) + 1; }
console.log('mansion differs, by month:', JSON.stringify(byMonth));
console.log('branch differs on:', brDays.join(' '));
console.log(manDays.filter((s) => s.startsWith('2027') || s.startsWith('2030') || s.startsWith('1987') || s.startsWith('1954') || s.startsWith('1999')).slice(0, 12).join('\n'));
