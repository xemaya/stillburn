const R = await import('../../../../web/js/rules.js');
const show = (iso) => { const d = new Date(iso); console.log(iso, '->', d.toString().slice(0, 24), '-> civil', R.dayKey(R.civilOf(d))); };
// Ordinary night
show('2026-12-10T03:59:00'); show('2026-12-10T04:00:00'); show('2026-12-10T23:30:00'); show('2026-12-11T01:10:00');
// US spring forward 2026-03-08 and fall back 2026-11-01 (America/New_York)
show('2026-03-08T04:30:00'); show('2026-03-08T05:00:00');
show('2026-11-01T03:00:00'); show('2026-11-01T03:30:00');
// evening() and the opener
const evening = (d) => (d.getHours() * 60 + d.getMinutes() - 18 * 60 + 1440) % 1440;
const opener = (gap, now, lastAt) => { const diff = evening(now) - evening(lastAt); return gap > 1 ? 'missed' : Math.abs(diff) <= 30 ? 'same' : diff < 0 ? 'earlier' : 'later'; };
const at = (h, m) => new Date(2026, 11, 11, h, m);
for (const [a, b] of [[[22, 0], [22, 25]], [[22, 0], [22, 31]], [[23, 0], [1, 0]], [[1, 0], [23, 0]], [[17, 0], [19, 0]], [[19, 0], [17, 59]], [[3, 30], [4, 30]]]) {
  console.log(`last ${a} now ${b}: evening ${evening(at(...a))} -> ${evening(at(...b))} = ${opener(1, at(...b), at(...a))}`);
}
// wrap()
function wrap(text, n) { const out = []; let line = ''; for (const w of text.split(/\s+/)) { if (line && line.length + 1 + w.length > n) { out.push(line); line = w; } else line = line ? `${line} ${w}` : w; } if (line) out.push(line); return out; }
console.log(wrap('The meeting ran long and I said nothing again', 24));
console.log(wrap("Since they left, you keep the door open and call it hope, and it's wearing you down.", 26));
console.log(wrap('supercalifragilisticexpialidociousness and more', 24));
console.log(JSON.stringify(wrap('', 26)), JSON.stringify(wrap('  lead', 26)));
