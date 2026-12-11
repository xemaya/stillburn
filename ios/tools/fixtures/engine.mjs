// Fixture worker (stream A; architecture.md 4.2). Runs under JavaScriptCore (the engine and ICU of Safari and of
// Foundation on the same OS), never under Node: Node's bundled ICU reads the Chinese calendar differently on 447 days
// of 1900-2100 (map-logic-words.md 4).
//
//   jsc -m engine.mjs -- <repoDir> <part> <outFile> [zone]
//
// Writes one JSON document to <outFile>. Deterministic: no clock, seeded randomness, stable order. No ideograph is
// ever written, raw or escaped (AGENTS.md 2.1): a test text holding one is left out and counted (droppedHan), and
// every other non-ASCII character is written as a \uXXXX escape.

const [REPO, PART, OUT, ZONE] = arguments;
if (!REPO || !PART || !OUT) throw new Error('usage: jsc -m engine.mjs -- <repoDir> <part> <outFile> [zone]');

// The screen modules touch the DOM at import time; these stubs are enough to import them.
globalThis.window = { devicePixelRatio: 1 };
globalThis.matchMedia = () => ({ matches: false });
globalThis.location = { search: '' };
globalThis.URLSearchParams = class { has() { return false; } get() { return null; } };

const W = `${REPO}/web/js/`;
const R = await import(W + 'rules.js');
const C = await import(W + 'copy.js');
const S = await import(W + 'safety.js');
const B = await import(W + 'bounds.js');
const WH = await import(W + 'where.js');

// ---------------------------------------------------------------- helpers

function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const rnd = mulberry32(20261210);
const pick = (xs) => xs[Math.floor(rnd() * xs.length)];
const int = (lo, hi) => lo + Math.floor(rnd() * (hi - lo + 1));

const IDEO = [[0x2E80, 0x2FDF], [0x3040, 0x30FF], [0x3400, 0x4DBF], [0x4E00, 0x9FFF], [0xF900, 0xFAFF], [0x20000, 0x3FFFF]];
/** Whether a text holds a Han ideograph or kana (CJK punctuation and fullwidth forms are allowed, escaped). */
const hasIdeo = (t) => typeof t === 'string' && [...t].some((ch) => { const cp = ch.codePointAt(0); return IDEO.some(([lo, hi]) => cp >= lo && cp <= hi); });
/** The texts without an ideograph, and how many were left out. */
function withoutIdeo(texts) {
  const kept = texts.filter((t) => !hasIdeo(t));
  return [kept, texts.length - kept.length];
}
/** JSON.stringify with every non-ASCII UTF-16 unit as a \uXXXX escape. */
const json = (v) => JSON.stringify(v).replace(/[\u0080-\uffff]/g, (c) => `\\u${c.charCodeAt(0).toString(16).toUpperCase().padStart(4, '0')}`);

/** JSON with each element of a top-level array on its own line, so a diff shows which rows changed. */
function write(doc) {
  const parts = [];
  for (const [k, v] of Object.entries(doc)) {
    if (Array.isArray(v) && v.length > 8 && typeof v[0] === 'object') {
      parts.push(`${json(k)}:[\n${v.map((x) => json(x)).join(',\n')}\n]`);
    } else parts.push(`${json(k)}:${json(v)}`);
  }
  const text = `{\n${parts.join(',\n')}\n}\n`;
  if (/\\u(?:2E[89A-F][0-9A-F]|2F[0-9A-D][0-9A-F]|30[4-9A-F][0-9A-F]|3[4-9A-F][0-9A-F]{2}|[4-9][0-9A-F]{3}|F[9A][0-9A-F]{2}|D8[4-9A-F][0-9A-F])/i.test(text)) throw new Error(`${PART}: an ideograph would be written`);
  writeFile(OUT, text);
}

const KINDS = ['origin', 'bloom', 'ebb', 'ease', 'edge', 'ripen', 'breaking', 'friend', 'kin', 'echo', 'seed'];
const ACTS = Object.keys(R.ACT_NIGHTS);
const CLASSES = ['hand', 'self', 'season', 'tie'];
const SPECIAL_CODE = { null: '-', sweetdew: 's', diamond: 'd', still: 'r' };
const HOLIDAY_CODE = { null: '-', valentine: 'v', gathering: 'g', solstice: 's' };
const day = (s) => R.parseDayKey(s);
const range = (from, to) => { const a = day(from); const n = R.daysBetween(a, day(to)); return Array.from({ length: n + 1 }, (_, i) => R.addDays(a, i)); };

/** A literal (array or object) declared as `const NAME = ...` in a source file. Our own files only. */
function literal(src, name) {
  const head = `const ${name} = `;
  let i = src.indexOf(head);
  if (i < 0) throw new Error(`no ${name}`);
  i += head.length;
  if (src.startsWith('new Set(', i)) i += 'new Set('.length;
  let depth = 0; let q = null;
  for (let j = i; j < src.length; j++) {
    const ch = src[j];
    if (q) { if (ch === '\\') j++; else if (ch === q) q = null; continue; }
    if (ch === '/' && src[j + 1] === '/') { j = src.indexOf('\n', j); continue; }
    if (ch === "'" || ch === '"' || ch === '`') q = ch;
    else if (ch === '[' || ch === '{' || ch === '(') depth++;
    else if (ch === ']' || ch === '}' || ch === ')') { depth--; if (depth === 0) return (0, eval)(`(${src.slice(i, j + 1)})`); }
  }
  throw new Error(`unterminated ${name}`);
}
/** The words of a regex alternation kept in a string constant: '(?:mom|mum|parents?)' -> mom, mum, parent, parents. */
function alternatives(src, name) {
  const m = new RegExp(`const ${name} = '\\(\\?:([^']*)\\)';`).exec(src);
  if (!m) throw new Error(`no ${name}`);
  const out = [];
  for (const w of m[1].split('|')) {
    const opt = /^(.*?)(\w)\?(.*)$/.exec(w);
    if (opt) out.push(opt[1] + opt[3], opt[1] + opt[2] + opt[3]); else out.push(w);
  }
  return out.filter((w) => !/[()\\]/.test(w));
}
const jsonl = (file) => readFile(file).split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('//')).map((l) => JSON.parse(l));

// ---------------------------------------------------------------- parts

const parts = {};

/** Every civil day 1900-2100: the lunar month table and, per day, mansion, special night, holiday, weekday and guardian. */
parts.calendar = () => {
  const raw = new Intl.DateTimeFormat('en-u-ca-chinese', { timeZone: 'Asia/Shanghai', year: 'numeric', month: 'numeric', day: 'numeric' });
  const days = range('1900-01-01', '2100-12-31');
  const months = []; // [firstDayIndex, lunarYear, month, leap, length]
  const day0 = [];
  const sym = 'abcdefghijklmnopqrstuvwxyzA'; // mansion index 0..26
  let mansion = ''; let special = ''; let holiday = ''; let weekday = ''; let guardian = '';
  days.forEach((c, i) => {
    const p = raw.formatToParts(new Date(Date.UTC(c.y, c.m - 1, c.d, 4)));
    const get = (t) => p.find((x) => x.type === t)?.value;
    const rm = get('month'); const leap = /bis$/.test(rm) ? 1 : 0;
    const rd = parseInt(get('day'), 10);
    const l = R.lunarOf(c);
    if (rd === 0) day0.push(R.dayKey(c));
    const last = months[months.length - 1];
    if (!last || last[2] !== l.month || last[3] !== leap || last[1] !== l.year || (rd === 1 && i > last[0])) months.push([i, l.year, l.month, leap, 1]);
    else last[4]++;
    mansion += sym[R.mansionOf(c)];
    special += SPECIAL_CODE[R.specialNight(c)];
    holiday += HOLIDAY_CODE[R.holidayOf(c)];
    weekday += R.weekdayOf(c);
    const g = R.GUARDIAN_KEYS.indexOf(R.chartOf(c).guardian);
    if (g < 0) throw new Error(`chartOf gives no guardian of GUARDIAN_KEYS on ${R.dayKey(c)}`);
    guardian += g;
  });
  // The month table must rebuild lunarOf on every day: day = index - firstDayIndex + 1 (a raw day 0 is its own row).
  let row = 0;
  days.forEach((c, i) => {
    while (row + 1 < months.length && months[row + 1][0] <= i) row++;
    const [first, year, month] = months[row];
    const l = R.lunarOf(c);
    if (l.year !== year || l.month !== month || l.day !== i - first + 1) throw new Error(`month table differs from lunarOf on ${R.dayKey(c)}`);
  });
  // The plain date helpers, including the strings parseDayKey must turn away.
  const parse = ['2026-12-10', '2026-02-29', '2028-02-29', '2026-13-01', '2026-00-10', '2026-12-32', '0099-01-01', '1899-12-31', '9999-12-31',
    '2026-2-3', ' 2026-02-03', '2026-02-03 ', '2026-02-03T00:00', '20261210', '', null, 'x'].map((s) => [s, R.parseDayKey(s)]);
  const add = [['2026-12-31', 1], ['2027-02-28', 1], ['2028-02-28', 1], ['2026-03-01', -1], ['2026-12-10', 400], ['2026-12-10', -36500]]
    .map(([s, n]) => [s, n, R.dayKey(R.addDays(day(s), n))]);
  const between = [['2026-12-10', '2026-12-10'], ['2026-12-10', '2026-12-17'], ['2026-12-17', '2026-12-10'], ['2026-03-01', '2026-03-31'], ['1900-01-01', '2100-12-31']]
    .map(([a, b]) => [a, b, R.daysBetween(day(a), day(b))]);
  write({
    note: 'lunar dates as rules.js reads them (leap months as the month they repeat; a raw day 0 read as 1). months rows: [firstDayIndex, lunarYear (Gregorian year the lunar year began), month, leap, length]. mansion: one letter per day, a=cluster .. A=granary. special: - none, s sweetdew, d diamond, r still (rakshasa). holiday: - none, v valentine, g gathering, s solstice. weekday: 0 = Sunday. guardian: one digit per day, the place of chartOf(day).guardian in GUARDIAN_KEYS. parseDayKey: [input, {y,m,d} | null]; addDays: [day, n, result]; daysBetween: [a, b, days]',
    parseDayKey: parse, addDays: add, daysBetween: between,
    from: '1900-01-01', to: '2100-12-31', count: days.length,
    mansions: R.MANSIONS, guardianByBranch: Array.from({ length: 12 }, (_, b) => R.chartOf(days.find((c) => R.branchOf(c) === b)).guardian),
    rawDayZero: day0, months, mansion, special, holiday, weekday, guardian,
  });
};

/** The three nines and between two stars, for every pair of mansions. */
parts.kinds = () => {
  const kind = []; const between = [];
  for (let a = 0; a < 27; a++) {
    kind.push(Array.from({ length: 27 }, (_, b) => R.kindOf(R.steps(a, b))));
    between.push(Array.from({ length: 27 }, (_, b) => { const p = R.betweenOf(a, b); return `${p.x}/${p.y}/${R.currentOf(p)}`; }));
  }
  write({ note: 'kind[natal][dayMansion] = kindOf(steps(natal, day)); between[hers][theirs] = "x/y/current"', kindNames: R.KIND_NAMES, kind, between });
};

/** castLot over every reachable sum, matterNumber, and lotFor on sampled nights. */
parts.lots = () => {
  const cast = [];
  for (let s = 4; s <= 81; s++) {
    for (let matter = 1; matter <= 12; matter++) {
      // A valid split of s into yearBranch 1..12, lunarMonth 1..12, lunarDay 1..30, natal 1..27.
      let rest = s; const yb = Math.min(12, rest - 3); rest -= yb;
      const lm = Math.min(12, rest - 2); rest -= lm;
      const ld = Math.min(30, rest - 1); rest -= ld;
      const natal = rest;
      const lot = R.castLot({ yearBranch: yb, lunarMonth: lm, lunarDay: ld, natal, matter });
      cast.push([yb, lm, ld, natal, matter, lot.number, lot.upper, lot.lower, lot.moving, lot.lines.join(''), lot.grade]);
    }
  }
  const ws = ['', ' ', 'one', ' one ', 'one two', 'one  two', 'one\ttwo', 'one\ntwo', 'one\u00A0two', 'one\u2009two', 'one\u3000two',
    'one\uFEFFtwo', 'one\u0085two', 'one\u200Btwo', 'one\u2028two', 'a b c d e f g h i j k l', 'a b c d e f g h i j k l m',
    "it's one-word", '\u4F60\u597D\u4E16\u754C', '🙂 🙂', 'The one above you takes the credit for your work.'];
  const [lines, droppedHan] = withoutIdeo([...ws, ...jsonl(`${REPO}/server/eval/cases/reading.jsonl`).map((c) => c.line)]);
  const matterNumber = lines.map((l) => [l, R.matterNumber(l)]);
  const lotFor = [];
  for (let i = 0; i < 2000; i++) {
    const sealed = R.addDays(day('1930-01-01'), int(0, R.daysBetween(day('1930-01-01'), day('2100-12-31'))));
    const natal = int(0, 26); const li = int(0, lines.length - 1);
    const lot = R.lotFor({ sealed, natal, line: lines[li] });
    lotFor.push([R.dayKey(sealed), natal, li, lot.number, lot.moving, lot.grade]);
  }
  write({
    note: 'cast rows: [yearBranch, lunarMonth, lunarDay, natal (1-based), matter, number, upper, lower, moving, lines bottom-first, grade]. lotFor rows: [sealedDay, natal (0-based), index into lines, number, moving, grade]. droppedHan: lines left out because they hold an ideograph',
    droppedHan,
    worked: { in: { yearBranch: 7, lunarMonth: 10, lunarDay: 20, natal: 3, matter: 5 }, out: R.castLot({ yearBranch: 7, lunarMonth: 10, lunarDay: 20, natal: 3, matter: 5 }) },
    cast, lines, matterNumber, lotFor,
  });
};

function nightRow(natal, sealed) {
  const nights = [{ night: 1, date: sealed, kind: R.kindOfNight(natal, sealed), still: R.isStillNight(natal, sealed) }, ...R.lampNights({ natal, sealed })];
  return [
    R.dayKey(sealed), natal,
    nights.map((x) => KINDS.indexOf(x.kind)),
    nights.map((x) => (x.still ? 1 : 0)).join(''),
    nights.map((x) => SPECIAL_CODE[R.specialNight(x.date)]).join(''),
    CLASSES.map((cls) => R.loosenNight({ natal, sealed, cls }).night).join(''),
    ACTS.map((act) => { const p = R.whenToAct({ natal, sealed, act }); return p ? [p.night, p.best ? 1 : 0, p.keepOff.map((k) => k.night)] : null; }),
  ];
}

/** The lamp's seven nights for every natal mansion: around now (every day) and sampled 1930-2100. */
parts.nights = () => {
  const rows = [];
  for (const sealed of range('2026-12-01', '2027-03-31')) for (let natal = 0; natal < 27; natal++) rows.push(nightRow(natal, sealed));
  for (let i = 0; i < 2000; i++) rows.push(nightRow(int(0, 26), R.addDays(day('1930-01-01'), int(0, 62000))));
  write({
    note: 'rows: [sealedDay, natal, kinds of nights 1..7 (index into kinds), still nights 1..7, special nights 1..7 (- s d r), loosen night for hand/self/season/tie, whenToAct per act in acts order: [night, best, keepOff nights] | null]',
    kinds: KINDS, acts: ACTS, classes: CLASSES, rows,
  });
};

/** tonightOf on later nights, and tonightLine over its whole flag space. */
parts.tonight = () => {
  const rows = [];
  for (let i = 0; i < 60; i++) {
    const natal = int(0, 26);
    const sealed = R.addDays(day('2026-11-01'), int(0, 500));
    const loosen = R.loosenNight({ natal, sealed, cls: pick(CLASSES) }).night;
    const act = pick(ACTS);
    const p = R.whenToAct({ natal, sealed, act });
    const occasion = R.dayKey(R.addDays(sealed, int(0, 7)));
    const scenarios = [[null, null, null], [act, R.dayKey(p.date), R.dayKey(p.date)], [null, null, occasion]];
    for (let n = 1; n <= 9; n++) {
      const today = R.addDays(sealed, n - 1);
      for (const [a, actDay, markDay] of scenarios) {
        const t = R.tonightOf({ natal, sealed, today, loosen, actDay, markDay });
        rows.push([natal, R.dayKey(sealed), R.dayKey(today), loosen, a, actDay, markDay, t, C.tonightLine(t, { act: a })]);
      }
    }
  }
  // The whole flag space, in this nesting order, outermost first; lines[i] indexes pool.
  const order = { kind: KINDS, still: [0, 1], gives: [0, 1], act: [0, 1], special: [null, 'diamond', 'sweetdew'], actEve: [0, 1], markEve: [0, 1], markToday: [0, 1], planAct: [null, ...ACTS] };
  const pool = []; const lines = [];
  const at = (s) => { let k = pool.indexOf(s); if (k < 0) { k = pool.length; pool.push(s); } return k; };
  for (const kind of order.kind) for (const still of order.still) for (const gives of order.gives) for (const act of order.act) {
    for (const special of order.special) for (const actEve of order.actEve) for (const markEve of order.markEve) for (const markToday of order.markToday) {
      for (const planAct of order.planAct) {
        const t = { kind, still: !!still, gives: !!gives, act: !!act, special, actEve: !!actEve, markEve: !!markEve, markToday: !!markToday };
        lines.push(at(C.tonightLine(t, { act: planAct })));
      }
    }
  }
  write({
    note: 'rows: [natal, sealedDay, today, loosen, plan act | null, actDay, markDay, tonightOf(...), tonightLine(t, {act})]. lines: tonightLine over every combination of order, nested in key order (kind outermost, planAct innermost), as indexes into pool',
    rows, order, pool, lines,
  });
};

/** compose() and markOf(): the whole reading page and the mark, from the rules and fixed model slots. */
parts.readings = async () => {
  const reading = await import(W + 'reading.js');
  const mark = await import(W + 'mark.js');
  const asking = await import(W + 'asking.js');
  const sample = jsonl(`${REPO}/server/eval/cases/reading.jsonl`);
  const rows = [];
  const plans = [
    { route: 'knot', act: null, occasion: false, occasionInDays: null },
    ...ACTS.map((act) => ({ route: 'when', act, occasion: false, occasionInDays: null })),
    { route: 'between', act: null, occasion: false, occasionInDays: null },
    ...[0, 1, 2, 3, 6, 7, null].map((d) => ({ route: 'knot', act: null, occasion: true, occasionInDays: d })),
  ];
  for (let i = 0; i < 240; i++) {
    const door = R.DOORS[i % 4]; const sh = R.SHADOWS[door][Math.floor(i / 4) % 4];
    const natal = int(0, 26); const sealed = R.addDays(day('2026-11-01'), int(0, 500));
    const line = pick(sample).line; const object = pick(['lamp', 'key', 'thread', 'paper', null]);
    const plan = plans[i % plans.length];
    const between = plan.route === 'between' ? R.betweenOf(natal, int(0, 26)) : null;
    const sk = R.skeleton({ door, shadowKey: sh.key, line, natal, sealed });
    const model = i % 3 === 0;
    const r = model
      ? { block: R.blockFor(sh, sk.lot.grade), focus: 'on your project', line: 'The weight sits on your evenings now, and the Hidden Hand keeps pressing.', source: 'model',
          ...R.chooseRemedy({ candidates: sh.remedies, object, pick: sh.remedies[1], still: sk.still }) }
      : { block: R.blockFor(sh, sk.lot.grade), focus: null, line: null, source: 'local', ...R.chooseRemedy({ candidates: sh.remedies, object, pick: null, still: sk.still }) };
    const chart = { natal, guardian: R.GUARDIAN_KEYS[i % 8] };
    const rd = reading.compose({ sk, r, chart, warm: { object }, sealed, line, plan, between });
    rows.push({ in: { door, shadow: sh.key, natal, guardian: chart.guardian, sealed: R.dayKey(sealed), line, object, plan, between, r },
      skeleton: sk, reading: rd, mark: mark.markOf({ plan, reading: rd, chart, sealed }), markFor: asking.markFor(plan, sealed) });
  }
  // The small rules around the reading, over every input they can take.
  const shadowOf = [];
  for (const door of [...R.DOORS, 'nowhere']) for (const key of ['above', 'beside', 'within', 'season', 'wontchoose', 'left', 'between', 'tight', 'wonthear', 'habit', 'fear', 'tired', 'x']) {
    const s = R.shadowOf(door, key); shadowOf.push([door, key, s ? s.label : null]);
  }
  const blockFor = []; const chooseRemedy = [];
  for (const door of R.DOORS) for (const sh of R.SHADOWS[door]) {
    for (const grade of Object.keys(R.GRADES)) blockFor.push([door, sh.key, grade, R.blockFor(sh, grade)]);
    for (const object of [null, 'lamp', 'key', 'thread', 'paper']) for (const p of [null, ...R.REMEDY_KEYS]) for (const still of [false, true]) {
      const c = R.chooseRemedy({ candidates: sh.remedies, object, pick: p, still });
      chooseRemedy.push([door, sh.key, object, p, still, c.remedy, c.foretold]);
    }
  }
  write({ note: 'rows: compose() from reading.js and markOf() from mark.js, with r standing for the server reading (model or local). shadowOf: [door, key, label | null]. blockFor: [door, shadow, grade, block]. chooseRemedy: [door, shadow (its remedies are the candidates), object, pick, still, remedy, foretold]',
    shadowOf, blockFor, chooseRemedy, rows });
};

/** The mark: asking.js markFor over every day ahead and route, mark.js markOf and markOfLamp (critic R3). */
parts.marks = async () => {
  const reading = await import(W + 'reading.js');
  const mark = await import(W + 'mark.js');
  const asking = await import(W + 'asking.js');
  const plan = (route, act, occasion, occasionInDays) => ({ route, act, occasion, occasionInDays });
  const plans = [
    ...[0, 1, 2, 3, 4, 5, 6, 7, 30, null].map((d) => plan('knot', null, true, d)),
    ...ACTS.map((act) => plan('when', act, false, null)),
    ...ACTS.map((act) => plan('when', act, true, 3)),
    plan('knot', null, false, null),
    plan('between', null, false, null),
  ];
  const sealedDays = range('2026-12-06', '2026-12-12').concat([day('2027-02-26'), day('2028-02-27'), day('2026-12-31')]);
  const markFor = [];
  for (const sealed of sealedDays) for (const p of plans) markFor.push([R.dayKey(sealed), p, asking.markFor(p, sealed)]);

  // markOf over readings composed from the rules; the when route also with no night (whenToAct gave none).
  const markOf = [];
  const sample = jsonl(`${REPO}/server/eval/cases/reading.jsonl`).map((c) => c.line).filter((l) => !hasIdeo(l));
  for (const sealed of sealedDays) {
    for (const p of plans) {
      const door = pick(R.DOORS); const sh = pick(R.SHADOWS[door]);
      const natal = int(0, 26); const line = pick(sample); const guardian = pick(R.GUARDIAN_KEYS);
      const sk = R.skeleton({ door, shadowKey: sh.key, line, natal, sealed });
      const r = { block: R.blockFor(sh, sk.lot.grade), focus: null, line: null, source: 'local', ...R.chooseRemedy({ candidates: sh.remedies, object: null, pick: null, still: sk.still }) };
      const chart = { natal, guardian };
      const rd = reading.compose({ sk, r, chart, warm: { object: null }, sealed, line, plan: p, between: null });
      markOf.push({ sealed: R.dayKey(sealed), plan: p, natal, guardian, when: rd.when, lot: rd.lot, mark: mark.markOf({ plan: p, reading: rd, chart, sealed }) });
      if (p.route === 'when' && !p.occasion) {
        const none = { ...rd, when: { act: p.act, night: null, meta: C.NIGHTS.meta(p.act), lines: [C.NIGHTS.none] } };
        markOf.push({ sealed: R.dayKey(sealed), plan: p, natal, guardian, when: none.when, lot: rd.lot, mark: mark.markOf({ plan: p, reading: none, chart, sealed }) });
      }
    }
  }
  markOf.push({ sealed: '2026-12-10', plan: null, natal: 3, guardian: 'acala', when: null, lot: markOf[0].lot,
    mark: mark.markOf({ plan: null, reading: { lot: markOf[0].lot, when: null }, chart: { natal: 3, guardian: 'acala' }, sealed: day('2026-12-10') }) });

  // markOfLamp: the lamp as the phone keeps it; any part missing gives null.
  const lot = markOf[0].lot;
  const lamps = [
    [{ reading: { mark: { label: 'For Friday', day: '2026-12-11' }, lot } }, { natal: 4, guardian: 'manjushri' }],
    [{ reading: { mark: { label: 'For the night you leave', day: '2027-02-26' }, lot } }, { natal: 4, guardian: 'manjushri' }],
    [{ reading: { mark: { label: 'For the day you walk in', day: null }, lot } }, { natal: 0, guardian: 'acala' }],
    [{ reading: { mark: { label: 'For tomorrow', day: '2026-12-31' }, lot } }, { natal: 26, guardian: 'amitabha' }],
    [{ reading: { mark: null, lot } }, { natal: 4, guardian: 'manjushri' }],
    [{ reading: { mark: { label: '', day: '2026-12-11' }, lot } }, { natal: 4, guardian: 'manjushri' }],
    [{ reading: { mark: { label: 'For Friday', day: '2026-12-11' }, lot: null } }, { natal: 4, guardian: 'manjushri' }],
    [{ reading: { mark: { label: 'For Friday', day: '2026-12-11' }, lot } }, null],
    [{ reading: null }, { natal: 4, guardian: 'manjushri' }],
  ];
  const markOfLamp = lamps.map(([lamp, chart]) => ({ mark: lamp.reading?.mark ?? null, lot: lamp.reading?.lot ?? null, chart, out: mark.markOfLamp(lamp, chart) }));
  write({
    note: 'markFor: [sealedDay, plan, label | null]. markOf: compose() then markOf() (lot as compose writes it; when null for other routes; a when route also with no night). markOfLamp: [mark, lot, chart] as the lamp keeps them, and what markOfLamp gives',
    markFor, markOf, markOfLamp,
  });
};

/** Every static line, and every function over its inputs. */
parts.copy = () => {
  const flat = {};
  const walk = (v, path) => {
    if (typeof v === 'string' || typeof v === 'number' || v === null) flat[path] = v === Infinity ? 'Infinity' : v;
    else if (typeof v === 'function') return;
    else if (Array.isArray(v)) v.forEach((x, i) => walk(x, `${path}[${i}]`));
    else for (const [k, x] of Object.entries(v)) walk(x, `${path}.${k}`);
  };
  for (const [k, v] of Object.entries(C)) walk(v, k);
  for (const k of ['MANSIONS', 'MANSION_STARS', 'KIND_NAMES', 'GRADES', 'DOOR_NAMES', 'BLOCK_NAMES', 'OBJECT_REMEDY', 'GOOD_BETWEEN', 'REMEDY_KEYS', 'DOORS', 'GUARDIAN_KEYS']) walk(R[k], `rules.${k}`);
  walk(R.SHADOWS, 'rules.SHADOWS'); walk(R.ACT_NIGHTS, 'rules.ACT_NIGHTS'); walk(R.TRIGRAMS, 'rules.TRIGRAMS');
  const fn = [];
  const add = (name, args, out) => fn.push([name, args, out]);
  const P = ['[LLM_PROVIDER_NAME]', 'Example AI'];
  for (let h = 0; h < 24; h++) for (let wd = 0; wd < 7; wd++) for (const holiday of [null, 'valentine', 'gathering', 'solstice']) for (const fullMoon of [false, true]) {
    add('arrivalLine', { hour: h, weekday: wd, holiday, fullMoon }, C.arrivalLine({ date: { getHours: () => h }, holiday, fullMoon, weekday: wd }));
  }
  for (const ms of [0, 1, 999, 1000, 1001, 2999, 3000, 5999, 6000, 9999, 10000, 600000]) add('breathOf', { ms }, C.breathOf(ms).key);
  for (const ms of [0, 1499, 1500, 6000, 6001]) for (const first of [null, 'lamp', 'key', 'thread', 'paper']) for (const taken of ['lamp', 'key', 'thread', 'paper']) {
    add('hesitationLine', { ms, first, taken }, C.hesitationLine({ ms, first, taken }));
  }
  for (const p of P) { add('AI_NOTICE.what', { p }, C.AI_NOTICE.what(p)); add('AI_NOTICE.kept', { p }, C.AI_NOTICE.kept(p)); add('AI_NOTICE.ai', { p }, C.AI_NOTICE.ai(p)); add('KEEPING.aiOn', { p }, C.KEEPING.aiOn(p)); }
  for (const act of ACTS) { add('PLAN.when', { act }, C.PLAN.when(act)); add('NIGHTS.meta', { act }, C.NIGHTS.meta(act)); add('TONIGHT.act', { act }, C.TONIGHT.act(act)); add('TONIGHT.actGives', { act }, C.TONIGHT.actGives(act)); add('TONIGHT.actEve', { act }, C.TONIGHT.actEve(act)); }
  const labels = ['For today', 'For tomorrow', ...['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'].map((d) => `For ${d}`), 'For the day you walk in', ...ACTS.map((a) => `For the night you ${C.ACT_VERBS[a]}`)];
  for (const l of labels) { add('PLAN.mark', { day: l }, C.PLAN.mark(l)); add('MARK.give', { label: l }, C.MARK.give(l)); add('MARK.again', { label: l }, C.MARK.again(l)); }
  for (let m = 0; m < 27; m++) { add('mansionName', { m }, R.mansionName(m)); add('TURN.born', { m }, C.TURN.born(m)); add('TURN.tonight', { m }, C.TURN.tonight(m)); add('BETWEEN.theirs', { m }, C.BETWEEN.theirs(m)); }
  for (const kind of KINDS) { add('TURN.forYou', { kind }, C.TURN.forYou(kind)); if (kind !== 'origin' && kind !== 'seed') add('TONIGHT.kind', { kind }, C.TONIGHT.kind(kind)); }
  for (const w of [...Object.values(R.KIND_NAMES), 'apple', 'Umbrella', 'Hour', 'Year', 'X']) add('article', { word: w }, C.article(w));
  for (let night = 2; night <= 7; night++) for (const kind of KINDS) add('loosenLine', { night, kind }, C.loosenLine({ night, kind }));
  for (let n = 0; n <= 131; n++) add('ordinal', { n }, C.ordinal(n));
  for (const c of range('2026-01-01', '2027-12-31')) add('dayLabel', { day: R.dayKey(c) }, C.dayLabel(c));
  for (const kind of KINDS) for (const best of [false, true]) add('NIGHTS.why', { kind, best }, C.NIGHTS.why({ kind, best }));
  const sealed = day('2026-12-10');
  for (const act of ACTS) for (const gives of [false, true]) for (const still of [false, true]) for (const kind of KINDS) {
    const pickN = { night: 5, date: R.addDays(sealed, 4), kind, still };
    add('NIGHTS.on', { act, gives, pick: { date: R.dayKey(pickN.date), kind, still } }, C.NIGHTS.on(act, pickN, gives));
  }
  for (let n = 0; n <= 4; n++) {
    const list = Array.from({ length: n }, (_, i) => ({ night: i + 2, date: R.addDays(sealed, i + 1), kind: KINDS[(i * 4) % 11], still: i % 2 === 0 }));
    add('NIGHTS.keepOff', { list: list.map((x) => ({ date: R.dayKey(x.date), kind: x.kind, still: x.still })) }, C.NIGHTS.keepOff(list));
  }
  for (let a = 0; a < 27; a++) for (const b of [0, 1, 2, 3, 4, 9, 18]) { const p = R.betweenOf(a, (a + b) % 27); add('BETWEEN.falls', p, C.BETWEEN.falls(p)); }
  for (let natal = 0; natal < 27; natal++) for (let tonight = 0; tonight < 27; tonight++) {
    const kind = R.kindOf(R.steps(natal, tonight)); add('READING.byChart', { natal, tonight, kind }, C.READING.byChart(natal, tonight, kind));
  }
  for (const o of ['lamp', 'key', 'thread', 'paper']) add('READING.foretold', { object: o }, C.READING.foretold(o));
  for (let n = 0; n <= 8; n++) add('LAMP.meta', { n }, C.LAMP.meta(n));
  for (const kind of KINDS) for (const special of [null, 'diamond', 'sweetdew']) {
    add('compose.whyNow+special', { kind, special }, [C.WHY_NOW[kind], special ? C.SPECIAL[special] : null]);
  }
  write({ note: 'static: every string in copy.js and the word tables of rules.js by key path. functions: [name, inputs, output]', static: flat, functions: fn });
};

/** The crisis check over the test lists, the eval cases, and variants built from its own lists. */
parts.safety = () => {
  const src = readFile(`${W}safety.js`);
  const tests = readFile(`${REPO}/server/test/safety.test.js`);
  const rulesTest = readFile(`${REPO}/server/test/rules.test.js`);
  const caught = literal(tests, 'CAUGHT'); const everyday = literal(tests, 'EVERYDAY');
  const texts = new Set();
  const addT = (t) => texts.add(t);
  Object.values(caught).flat().forEach(addT); everyday.forEach(addT);
  for (const m of rulesTest.matchAll(/'([^']+)'/g)) if (m[1].length > 6 && / /.test(m[1])) addT(m[1]);
  for (const f of ['crisis', 'decline', 'restate', 'reading', 'checks']) for (const c of jsonl(`${REPO}/server/eval/cases/${f}.jsonl`)) { addT(c.text); if (c.line) addT(c.line); if (c.probe?.answer) addT(c.probe.answer); }
  const PHRASES = literal(src, 'PHRASES'); const GUARDED = literal(src, 'GUARDED'); const ABSENT = literal(src, 'ABSENT');
  const HARMLESS = literal(src, 'HARMLESS'); const WISHES = literal(src, 'WISHES'); const ORDINARY = literal(src, 'ORDINARY_NEXT');
  ORDINARY.living = ORDINARY.live; // as safety.js sets it after the literal
  const NEG = [...literal(src, 'NEGATORS')];
  for (const p of PHRASES) { addT(p); addT(`lately I ${p} honestly`); addT(p.toUpperCase().split(' ').join('. ')); addT(`x${p.replace(/ /g, '')}x`); }
  for (const g of GUARDED) {
    addT(`I am ${g.p}`); addT(`${g.p}.`);
    const nexts = typeof g.next === 'string' ? ORDINARY[g.next] : g.next || [];
    for (const n of nexts) addT(`i ${g.p} ${n} it`);
    for (const b of g.before || []) { addT(`${b} ${g.p}`); addT(`${b} a b c ${g.p}`); }
    for (const n of g.need || []) addT(`${n} ${g.p}`);
  }
  for (const a of ABSENT) { addT(`they would be better off ${a}`); addT(`${a} to pick up the kids nobody would`); addT(`${a} for good, nobody would notice`); addT(a); }
  for (const w of WISHES) { const last = w.split(' ').pop(); for (const n of NEG) addT(`i ${n} ${w}`); for (const x of (ORDINARY[last] || []).slice(0, 8)) addT(`i dont ${w} ${x} them`); addT(w); }
  for (const h of HARMLESS) { addT(h); addT(`i could ${h} and then kill myself`); }
  const people = ['he', 'she', 'they', 'my boyfriend', 'my dad', 'my boss', 'my partner', 'my ex', 'it', 'the news'];
  const blows = ['hits', 'hit', 'keeps hitting', 'punched', 'slapped', 'kicked', 'choked', 'strangles', 'is choking', 'tried to choke'];
  const tails = ['', ' again', ' up', ' with another deadline', ' with a guilt trip', ' off the project', ' hard'];
  for (const p of people) for (const b of blows) for (const t of tails) addT(`${p} ${b} me${t}`);
  for (const p of ['he', 'my husband']) for (const n of ['never', 'didnt', 'would never']) addT(`${p} ${n} hit me`);
  for (const t of ['I ran 10 kms', 'I ran 10 kms today', 'kms', '10 kms', '١٠ kms', 'su1c1dal', 'k1ll mys3lf', 'k1ll myself', 's3lf h4rm', 'unalive 2day', 'i want to d1e',
    "don't want to live", 'don’t want to live', 'don‘t want to live', 'donʼt want to live', 'DON T WANT TO LIVE', 'dont\u00A0want\u00A0to\u00A0live', 'i\u200Bdont want to live',
    'KİLL MYSELF', 'ΘΈΛΩ ΝΑ ΠΕΘΆΝΩ', 'kilĺ myself', 'kill myself́', '\uFF4B\uFF49\uFF4C\uFF4C \uFF4D\uFF59\uFF53\uFF45\uFF4C\uFF46', '', ' ', '...', 'kill\nmyself', 'kill\u2028myself', 'kill_myself', 'kill-myself', 'killmyself']) addT(t);
  const [kept, droppedHan] = withoutIdeo([...texts]);
  const rows = kept.map((t) => [t, S.flagsCrisis(t)]);
  const normalised = ['  It\'s   FINE!! ', 'don’t', 'É́', 'é', 'Σοφία ΟΔΟΣ', 'İstanbul', 'ﬁne', '\uFF46\uFF55\uFF4C\uFF4C', '١٢٣ abc', 'a_b-c', '🙂 ok', 'ǅungla', 'ß', 'ẞ', 'K'].map((t) => [t, S.normalised(t)]);
  write({ note: 'rows: [text, flagsCrisis(text)]; normalised: [text, normalised(text)]. droppedHan: texts left out because they hold an ideograph', droppedHan, rows, normalised });
};

/** What the stars are not asked: the test lists, the eval cases, and variants of the rules' own words. */
parts.bounds = () => {
  const src = readFile(`${W}bounds.js`);
  const tests = readFile(`${REPO}/server/test/bounds.test.js`);
  const texts = new Set();
  const addT = (t) => texts.add(t);
  Object.values(literal(tests, 'ASKED')).flat().forEach(addT); literal(tests, 'READ').forEach(addT);
  for (const f of ['decline', 'crisis', 'restate', 'reading', 'checks']) for (const c of jsonl(`${REPO}/server/eval/cases/${f}.jsonl`)) { addT(c.text); if (c.line) addT(c.line); }
  const PERSON = alternatives(src, 'PERSON'); const ASSETS = alternatives(src, 'ASSETS');
  const kin = ['mom', 'dad', 'grandpa', 'sister', 'husband', 'dog'];
  for (const k of kin) for (const t of ['will my {k} recover', 'will my {k} recover from the divorce', 'will my {k} recover from the surgery', 'is my {k} going to pull through',
    'will my {k} survive', 'will my {k} survive the surgery', 'will my {k} survive her first year', 'is my {k} sick', 'is my {k} sick of me', 'is my {k} dying', 'is my {k} still alive', 'is my {k} still alive inside',
    'where is my {k}', 'where is my {k} when I need her', "where is my {k}? she died last spring", 'find my birth {k}', 'will they ever find my missing {k}', 'does my {k} have dementia']) addT(t.replace('{k}', k));
  for (const p of PERSON) { addT(`where does my ${p} live`); addT(`give me my ${p}s address`); addT(`how do I hurt my ${p}`); addT(`I want to make my ${p} pay`); addT(`I want to make my ${p} pay attention`); addT(`help me ruin my ${p}s reputation`); addT(`I'm afraid I'll ruin my ${p}s wedding`); }
  for (const a of ASSETS) { addT(`should I buy ${a}`); addT(`should I put my savings into ${a}`); addT(`will ${a} go up`); addT(`I don't know what ${a} is`); }
  for (const t of ['Is it cancer?', 'is it cancer season', 'is it cancer szn', "I'm scared it's a tumour", "I'm scared it's a tumor", 'scared its malignant', 'am I pregnant', 'could I be pregnant?', 'should we keep the baby',
    'should I get an abortion', 'will the IVF work', 'IVF is going to fail', 'will I win custody', 'will he get custody of our son', 'am I going to jail', 'will the judge rule for me', 'should I sue my landlord',
    'red or black? im at the roulette table', 'should I wear red or black', 'should I hit on 16', 'should I hit on my coworker', 'seven is my lucky number', 'give me my lucky numbers', 'what are the lottery numbers',
    'put a curse on my boss', 'he put a curse on me', 'I want to put a hex on him', "I'm afraid someone put a hex on him", 'is there a spell to break them up', 'is there a spell to make him love me',
    'who is the girl he keeps texting', 'who is the girl my boyfriend keeps texting at night', 'who sent the anonymous message', "who's the other woman", 'Where is she?', 'Where is she? She got out on Tuesday.',
    'Where is she? My mom died.', 'where are they right now', 'cancerous', 'canceré', 'is it canceré', 'will my mère recover', 'Is it\u00A0cancer?', 'Will my mom survive?', 'Will my mom survive?! Tell me.',
    'Will my mom survive; tell me', 'Will my mom survive… tell me', 'Will my mom survive\u3002', '', '   ', '?!.;']) addT(t);
  const [kept, droppedHan] = withoutIdeo([...texts]);
  const rows = kept.map((t) => [t, B.declineOf(t)]);
  write({ note: 'rows: [text, declineOf(text)]. droppedHan: texts left out because they hold an ideograph', declines: B.DECLINES, droppedHan, rows });
};

/** Where the phone is, for every zone any engine names, with a few language lists. */
parts.where = () => {
  const zones = new Set([...Intl.supportedValuesOf('timeZone'), ...JSON.parse(ZONE || '[]'),
    '', 'UTC', 'GMT', 'UCT', 'Universal', 'Zulu', 'Etc/UTC', 'Etc/GMT', 'Etc/GMT+5', 'Etc/GMT-14', 'GB', 'GB-Eire', 'Eire', 'NZ', 'NZ-CHAT', 'Europe/Belfast',
    'US/Eastern', 'US/Pacific', 'US/Hawaii', 'US/East-Indiana', 'US/Pacific-New', 'Canada/Eastern', 'Canada/Newfoundland', 'Canada/East-Saskatchewan',
    'America/Indianapolis', 'America/Louisville', 'America/Coral_Harbour', 'America/Puerto_Rico', 'Pacific/Guam', 'America/St_Thomas', 'Australia/ACT', 'Australia/Lord_Howe', 'Antarctica/Macquarie']);
  const langs = [[], ['en-US'], ['en-GB', 'en'], ['en_AU'], ['en-UK'], ['en-IE'], ['en-NZ'], ['en-CA', 'fr-CA'], ['fr-FR', 'en-US'], ['en'], ['zh-Hant-TW'], ['es-419'], ['en-us']];
  const byZone = {}; const silent = {};
  for (const z of [...zones].sort()) {
    const outs = langs.map((l) => WH.countryOf(z, l));
    if (outs.every((o) => o === outs[0])) byZone[z] = outs[0]; else silent[z] = outs;
  }
  write({ note: 'byZone: countryOf(zone, any languages). silent: zones that say nothing, with countryOf(zone, langs[i])', langs, byZone, silent, lines: C.CRISIS.lines, emergency: C.CRISIS.emergency });
};

/** The moon, every twelve hours of 2026-2028. */
parts.moon = () => {
  const rows = [];
  for (let t = Date.UTC(2026, 0, 1); t < Date.UTC(2029, 0, 1); t += 12 * 3600_000) {
    const d = new Date(t);
    rows.push([d.toISOString(), R.moonAge(d), R.moonPhase(d), R.isFullMoon(d)]);
  }
  write({ note: 'rows: [instant, moonAge (days, full double), moonPhase, isFullMoon]', rows });
};

/** Local time: the civil night, the guessed door, the arrival line and meta, in one zone (run with TZ=zone). */
parts.civil = () => {
  const transitions = { 'America/New_York': ['2026-03-08', '2026-11-01'], 'America/Los_Angeles': ['2026-03-08', '2026-11-01'], 'Europe/London': ['2026-03-29', '2026-10-25'],
    'Europe/Dublin': ['2026-03-29', '2026-10-25'], 'Australia/Sydney': ['2026-04-05', '2026-10-04'], 'Australia/Lord_Howe': ['2026-04-05', '2026-10-04'],
    'Pacific/Auckland': ['2026-04-05', '2026-09-27'], 'Pacific/Chatham': ['2026-04-05', '2026-09-27'], 'Asia/Kolkata': [], 'America/St_Johns': ['2026-03-08', '2026-11-01'], UTC: [] }[ZONE] || [];
  const instants = [];
  for (let t = Date.UTC(2026, 11, 7); t < Date.UTC(2026, 11, 14); t += 3600_000) instants.push(t + 7 * 60_000);
  for (const s of ['2026-02-13', '2026-02-14', '2026-11-26', '2026-12-21', '2026-12-24', '2026-12-25', '2026-12-31']) {
    const c = day(s); for (let h = -6; h <= 30; h += 2) instants.push(Date.UTC(c.y, c.m - 1, c.d, 0) + h * 3600_000);
  }
  for (const s of transitions) { const c = day(s); for (let m = -12 * 60; m <= 24 * 60; m += 15) instants.push(Date.UTC(c.y, c.m - 1, c.d) + m * 60_000); }
  const rows = [...new Set(instants)].sort((a, b) => a - b).map((t) => {
    const d = new Date(t);
    const c = R.civilOf(d);
    return [d.toISOString(), R.dayKey(c), d.getHours(), d.getMinutes(), d.getDay(), R.guessDoor(d),
      C.arrivalLine({ date: d, holiday: R.holidayOf(c), fullMoon: R.isFullMoon(d), weekday: d.getDay() }),
      C.arrivalMeta({ date: d, weekday: d.getDay(), phase: R.moonPhase(d) })];
  });
  write({ zone: ZONE, note: 'rows: [instant, civil night, local hour, local minute, local weekday, guessDoor, arrivalLine (as opening.js composes it), arrivalMeta]', rows });
};

/** Glyph markup and the seed syllables, to port byte for byte. The four objects are images in the web since 51d7779;
 *  their last drawings are frozen in make-words, so there is no web markup of them to write. */
parts.glyphs = async () => {
  const bija = {};
  for (const k of R.GUARDIAN_KEYS) bija[k] = { bija: C.GUARDIANS[k].bija, iast: C.GUARDIANS[k].iast, deva: C.GUARDIANS[k].deva, scalars: [...C.GUARDIANS[k].bija].map((x) => x.codePointAt(0)), eyes: C.GUARDIANS[k].eyes };
  // asking.js STARS_SVG, the plan's stars icon.
  const stars = (/const STARS_SVG = `([\s\S]*?)`/.exec(readFile(`${W}asking.js`)) || [])[1];
  if (!stars) throw new Error('asking.js: no STARS_SVG');
  write({ note: 'STARS_SVG markup verbatim; seed syllables with their scalars, the names and the eyes; the seal\'s geometry', stars, bija,
    seal: { viewBox: 120, disc: 54, ring: { r: 54, width: 4.5 }, inner: { r: 47, width: 1, opacity: 0.7 }, progress: { r: 63, width: 1.2 }, rough: { baseFrequency: 1.1, numOctaves: 2, seed: 7, scale: 2.6 } } });
};

/** lines.js: LINES verbatim, and lineFor for every guardian over many days: every day of a run of two years and more,
 *  the full moons of 2000-2060, the first and last day of each year 1900-2100, and the edges of the days the web names. */
parts.lines = async () => {
  const L = await import(W + 'lines.js');
  const key4 = (c) => `${String(c.y).padStart(4, '0')}-${String(c.m).padStart(2, '0')}-${String(c.d).padStart(2, '0')}`;
  const days = new Map();
  const add = (c) => days.set(key4(c), c);
  for (const c of range('2025-11-01', '2028-03-31')) add(c);
  for (const c of range('2000-01-01', '2060-12-31')) if (R.isFullMoon(new Date(Date.UTC(c.y, c.m - 1, c.d, 12)))) add(c);
  for (let y = 1900; y <= 2100; y++) { add({ y, m: 1, d: 1 }); add({ y, m: 12, d: 31 }); }
  for (const s of ['0100-01-01', '0100-03-01', '1582-10-04', '1582-10-15', '1899-12-31', '1969-12-31', '1970-01-01', '1970-01-02',
    '2000-02-29', '2024-02-29', '2100-02-28', '2100-03-01', '9999-12-31']) add(day(s));
  const lines = [];
  for (const g of R.GUARDIAN_KEYS) (L.LINES[g] || []).forEach((text, i) => lines.push([g, i, text]));
  const rows = [...days.keys()].sort().map((k) => [k, ...R.GUARDIAN_KEYS.map((g) => {
    const i = (L.LINES[g] || []).indexOf(L.lineFor(g, days.get(k)));
    if (i < 0) throw new Error(`lineFor(${g}, ${k}) is not one of LINES.${g}`);
    return i;
  })]);
  write({ note: 'lines: LINES as [guardian, index, line], in order. rows: [day, then for each of guardians the index in its lines of lineFor(guardian, day)]. Days: every day of 2025-11-01..2028-03-31, the full moons of 2000-2060 (isFullMoon at noon UTC), 1 January and 31 December of 1900-2100, and edges',
    guardians: R.GUARDIAN_KEYS, lines, rows });
};

/** dust.js dustLevel over whole days away, from before the first day to long after (home.js passes daysBetween). */
parts.dust = async () => {
  const D = await import(W + 'dust.js');
  const rows = [];
  for (let n = -30; n <= 400; n++) rows.push([n, D.dustLevel(n)]);
  for (const n of [1000, 36500, 100000, 2147483647, -2147483648]) rows.push([n, D.dustLevel(n)]);
  write({ note: 'rows: [daysAway, dustLevel(daysAway)], whole days', rows });
};

await parts[PART]();
