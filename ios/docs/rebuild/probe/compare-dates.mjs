import { readFileSync } from 'node:fs';
import * as R from '../../../../web/js/rules.js';
const guardians = JSON.parse(readFileSync(new URL('../../../../ios/StillburnKit/Sources/StillburnKit/Resources/guardians.json', import.meta.url), 'utf8'));
const BRANCH = ['Rat','Ox','Tiger','Rabbit','Dragon','Snake','Horse','Goat','Monkey','Rooster','Dog','Pig'];
// The Swift algorithm (Sukuyo.mansion, Almanac.natalBranch, GuardianLibrary.guardian(for:)) applied to Foundation's answers.
const sys = new Map(readFileSync('nscal-lunar.txt', 'utf8').trim().split('\n').map((l) => { const [k, m, d, y] = l.split(' '); return [k, { m: parseInt(m, 10), d: +d, cyc: +y }]; }));
const MONTH_OPENS = ['hall','stride','granary','net','three','ghost','bow','horn','root','heart','ladle','void'].map((k) => R.MANSIONS.indexOf(k));
function swift(key) {
  const s = sys.get(key);
  const month = Math.min(12, Math.max(1, s.m)), day = Math.max(1, s.d);
  const mansion = (((MONTH_OPENS[month - 1] + day - 1) % 27) + 27) % 27;
  const branch = (((s.cyc - 1) % 12) + 12) % 12;
  return { mansion, guardian: guardians.zodiac_branch_mapping[BRANCH[branch]], lunar: `${s.m}${s.m !== month ? '' : ''}/${s.d}` };
}
const dates = [
  // old Swift tests (CoreTests.swift) and server/test/rules.test.js
  '1998-01-27','1998-01-28','2000-02-04','2000-02-05','1996-06-01','2007-12-31','2024-02-10','2024-02-11','2026-02-17',
  '2024-09-17','2026-09-25','2026-12-08','2026-12-09','1984-06-01','2000-01-15','2000-02-10',
  // leap months
  '2020-05-23','2023-03-22','2025-07-25','2025-08-22','2033-12-22',
  // ordinary spread
  '1930-01-01','1949-10-01','1969-07-20','1979-03-15','1991-12-26','2008-12-10','2026-12-10','2026-12-31','2027-01-15','2028-06-30','2029-11-11',
  // where Node's ICU 78.3 and the system ICU disagree
  '1954-02-03','1955-03-01','1987-07-26','1987-08-15','1999-02-01','2012-08-17','2018-11-07','2027-02-06','2027-02-20','2027-03-07','2030-02-02','2030-02-15',
  // where the system ICU gives day 0
  '2057-09-28','2097-08-07',
];
let same = 0;
const rows = [];
for (const k of dates) {
  const c = R.parseDayKey(k);
  const l = R.lunarOf(c);
  const js = { mansion: R.mansionOf(c), guardian: R.chartOf(c).guardian };
  const sw = swift(k);
  const ok = js.mansion === sw.mansion && js.guardian === sw.guardian;
  if (ok) same++;
  rows.push(`| ${k} | ${l.month}/${l.day} ${l.year} | ${R.MANSIONS[js.mansion]} | ${js.guardian} | ${sys.get(k).m}/${sys.get(k).d} | ${R.MANSIONS[sw.mansion]} | ${sw.guardian} | ${ok ? 'same' : 'DIFFERS'} |`);
}
console.log('| date | node lunar | node mansion | node guardian | Foundation lunar | Swift mansion | Swift guardian | |');
console.log('|---|---|---|---|---|---|---|---|');
console.log(rows.join('\n'));
console.log(`\n${same}/${dates.length} same`);
