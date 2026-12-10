import './shim.mjs';
const W = new URL('../../../../web/js/', import.meta.url).pathname;
const R = await import(W + 'rules.js');
const C = await import(W + 'copy.js');
const { compose, actNight } = await import(W + 'reading.js');
const { markOf, markOfLamp } = await import(W + 'mark.js');
const { markFor } = await import(W + 'asking.js');

const chart = { birth: '1994-03-02', ...R.chartOf({ y: 1994, m: 3, d: 2 }) };
console.log('chart', chart);
const sealed = { y: 2026, m: 12, d: 10 };
const door = 'love', shadow = 'left';
const line = "Since they left, you keep the door open and call it hope, and it's wearing you down.";
const sk = R.skeleton({ door, shadowKey: shadow, line, natal: chart.natal, sealed });
console.log('skeleton', JSON.stringify(sk));
const sh = R.shadowOf(door, shadow);
const warm = { object: 'thread' };
const r = { block: R.blockFor(sh, sk.lot.grade), focus: 'in the open doorway', line: 'A door left open all year has kept the cold in you. It is not a failing.', source: 'model',
  ...R.chooseRemedy({ candidates: sh.remedies, object: warm.object, pick: null, still: sk.still }) };
for (const plan of [
  { route: 'knot', act: null, occasion: false, occasionInDays: null },
  { route: 'when', act: 'speak', occasion: false, occasionInDays: null },
  { route: 'when', act: 'leave', occasion: true, occasionInDays: 3 },
  { route: 'between', act: null, occasion: false, occasionInDays: null },
]) {
  const between = plan.route === 'between' ? R.betweenOf(chart.natal, 5) : null;
  const rd = { ...compose({ sk, r, chart, warm, sealed, line, plan, between }), plan, matter: 'm1' };
  const mark = markOf({ plan, reading: rd, chart, sealed });
  console.log('\n=== plan', JSON.stringify(plan));
  console.log('markFor', markFor(plan, sealed));
  console.log('reading', JSON.stringify(rd, null, 1));
  console.log('mark', JSON.stringify(mark));
  const lamp = { id: 'L1', night: 1, lastDay: rd.sealedDay, lastAt: 0, reading: { ...rd, mark: mark && { label: mark.label, day: mark.day } } };
  console.log('markOfLamp', JSON.stringify(markOfLamp(lamp, chart)));
  // Calendar nights 2..9
  for (let n = 2; n <= 9; n++) {
    const today = R.addDays(sealed, n - 1);
    const t = R.tonightOf({ natal: chart.natal, sealed, today, loosen: rd.loosen.night, actDay: rd.when?.day || null, markDay: lamp.reading.mark?.day || null });
    console.log(`night ${n} ${R.dayKey(today)}`, JSON.stringify(t), '|', C.tonightLine(t, { act: rd.when?.act }));
  }
}
