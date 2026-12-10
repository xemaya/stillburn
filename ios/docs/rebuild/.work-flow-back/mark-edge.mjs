import './shim.mjs';
const W = new URL('../../../../web/js/', import.meta.url).pathname;
const R = await import(W + 'rules.js');
const C = await import(W + 'copy.js');
const { compose } = await import(W + 'reading.js');
const { markOf } = await import(W + 'mark.js');
const { markFor } = await import(W + 'asking.js');
const chart = R.chartOf({ y: 1994, m: 3, d: 2 });
const sealed = { y: 2026, m: 12, d: 10 };
const line = 'They keep me waiting at the door and I cannot tell what we are.';
const sk = R.skeleton({ door: 'love', shadowKey: 'wontchoose', line, natal: chart.natal, sealed });
const sh = R.shadowOf('love', 'wontchoose');
const r = { block: sk.block, focus: null, line: null, source: 'local', ...R.chooseRemedy({ candidates: sh.remedies, object: 'lamp', pick: null, still: sk.still }) };
for (const plan of [
  { route: 'when', act: 'mend', occasion: true, occasionInDays: null },
  { route: 'knot', act: null, occasion: true, occasionInDays: 0 },
  { route: 'knot', act: null, occasion: true, occasionInDays: 1 },
  { route: 'knot', act: null, occasion: true, occasionInDays: 9 },
  { route: 'when', act: 'finish', occasion: false, occasionInDays: null },
]) {
  const rd = compose({ sk, r, chart, warm: { object: 'lamp' }, sealed, line, plan });
  console.log(JSON.stringify(plan), '| label', markFor(plan, sealed), '| when', JSON.stringify(rd.when && { night: rd.when.night, day: rd.when.day, lines: rd.when.lines }), '| mark', JSON.stringify(markOf({ plan, reading: rd, chart, sealed }) && (({ label, day, stamp }) => ({ label, day, stamp }))(markOf({ plan, reading: rd, chart, sealed }))));
}
console.log('remedy with lamp object:', r.remedy, r.foretold, '| verb', C.REMEDIES[r.remedy].verb);
console.log('MARK.again', ['For Sunday', 'For the night you say it', 'For today', 'For the day you walk in'].map(C.MARK.again));
// a still night example: find a sealed day in Dec 2026 that is still for natal 15
for (let d = 1; d <= 31; d++) { const c = { y: 2026, m: 12, d }; if (R.isStillNight(chart.natal, c)) { console.log('still night for natal 15:', R.dayKey(c), R.kindOfNight(chart.natal, c), R.specialNight(c)); } }
for (let d = 1; d <= 31; d++) { const c = { y: 2026, m: 12, d }; const s = R.specialNight(c); if (s && s !== 'still') console.log('special', R.dayKey(c), s); }
