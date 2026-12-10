import * as R from '../../../../web/js/rules.js';
const LT = { hand: ['breaking', 'ease'], self: ['ripen', 'bloom'], season: ['bloom', 'friend'], tie: ['ease', 'kin'] };
const stats = { combos: 0, nullAct: {}, bestAct: {}, loosenVia: {}, keepOffMax: 0, keepOffGt2: 0, sameNightAsLoosen: 0 };
const start = { y: 1990, m: 1, d: 1 };
const days = R.daysBetween(start, { y: 2060, m: 12, d: 31 });
for (let i = 0; i <= days; i += 1) {
  const sealed = R.addDays(start, i);
  for (let natal = 0; natal < 27; natal++) {
    stats.combos++;
    const nights = R.lampNights({ natal, sealed });
    for (const [cls, [a, b]] of Object.entries(LT)) {
      const l = R.loosenNight({ natal, sealed, cls });
      const via = nights.find((x) => x.kind === a) ? 'first' : nights.find((x) => x.kind === b) ? 'second' : nights.find((x) => x.kind === 'echo') ? 'echo' : 'last';
      stats.loosenVia[`${cls}:${via}`] = (stats.loosenVia[`${cls}:${via}`] || 0) + 1;
    }
    const loosenHand = R.loosenNight({ natal, sealed, cls: 'hand' });
    for (const act of Object.keys(R.ACT_NIGHTS)) {
      const p = R.whenToAct({ natal, sealed, act });
      if (!p) { stats.nullAct[act] = (stats.nullAct[act] || 0) + 1; continue; }
      if (p.best) stats.bestAct[act] = (stats.bestAct[act] || 0) + 1;
      stats.keepOffMax = Math.max(stats.keepOffMax, p.keepOff.length);
      if (p.keepOff.length > 2) stats.keepOffGt2++;
      if (p.night === loosenHand.night) stats.sameNightAsLoosen++;
    }
  }
}
const log = typeof print === 'function' && typeof process === 'undefined' ? print : console.log;
log(JSON.stringify(stats));
