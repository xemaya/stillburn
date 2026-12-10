var SB = {};
SB['rules.js'] = (function(){
// The old rules, shared by the web app and the server. Pure: no DOM, no network.
//
// Sources (see docs/review-2026-12-08/10-the-old-rules.md):
// - the 27 lunar mansions and the "three nines" day kinds: the Sukuyo sutra (T1299),
//   ported from ios/StillburnKit/Sources/StillburnKit/Core/Mansions.swift;
// - the lot: one of 64 hexagrams, cast by the plum-blossom rule (Meihua Yishu):
//   year branch + lunar month + lunar day (+ natal mansion), plus the matter's number;
// - the grade: the body/use relation of the two trigrams. None of the five is a bad lot.

const MANSIONS = [
  'cluster', 'net', 'beak', 'three', 'well', 'ghost', 'willow', 'star', 'bow', 'wings', 'chariot',
  'horn', 'neck', 'root', 'chamber', 'heart', 'tail', 'basket', 'ladle', 'maiden', 'void', 'rooftop',
  'hall', 'wall', 'stride', 'tether', 'granary',
];

const MANSION_STARS = [
  'the Pleiades', 'the Hyades, around Aldebaran', 'the head of Orion', "Orion's Belt", 'the feet of Gemini',
  'the Beehive, in Cancer', 'the head of Hydra', 'Alphard, the solitary star', 'the body of Hydra',
  'the Cup', 'the Crow', 'Spica', 'the hem of Virgo', 'the scales of Libra',
  'the brow of Scorpius', 'Antares, the red star of Scorpius', 'the tail of Scorpius',
  'the bow of Sagittarius', 'the Milk Dipper, in Sagittarius', 'the western stars of Aquarius',
  'Sadalsuud, in Aquarius', 'the shoulder of Aquarius', 'the Great Square of Pegasus',
  'the far side of the Great Square', 'Andromeda', 'the head of Aries', 'the back of Aries',
];

/** "The Basket" */
function mansionName(i) {
  const k = MANSIONS[i];
  return 'The ' + k[0].toUpperCase() + k.slice(1);
}

/** The mansion of the first day of each lunar month, first month first. */
const MONTH_OPENS = ['hall', 'stride', 'granary', 'net', 'three', 'ghost', 'bow', 'horn', 'root', 'heart', 'ladle', 'void']
  .map((k) => MANSIONS.indexOf(k));

// ---------------------------------------------------------------- civil dates

const pad = (n) => String(n).padStart(2, '0');

/** The local civil date of a moment. The night runs until 4 am. */
function civilOf(date = new Date(), boundaryHour = 4) {
  const t = new Date(date.getTime() - boundaryHour * 3600_000);
  return { y: t.getFullYear(), m: t.getMonth() + 1, d: t.getDate() };
}

function addDays(c, n) {
  const t = new Date(Date.UTC(c.y, c.m - 1, c.d + n));
  return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate() };
}

const dayKey = (c) => `${c.y}-${pad(c.m)}-${pad(c.d)}`;

function parseDayKey(s) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(s || ''));
  if (!m) return null;
  const c = { y: +m[1], m: +m[2], d: +m[3] };
  const t = new Date(Date.UTC(c.y, c.m - 1, c.d));
  if (t.getUTCFullYear() !== c.y || t.getUTCMonth() + 1 !== c.m || t.getUTCDate() !== c.d) return null;
  return c;
}

const daysBetween = (a, b) =>
  Math.round((Date.UTC(b.y, b.m - 1, b.d) - Date.UTC(a.y, a.m - 1, a.d)) / 86400_000);

/** 0 = Sunday. */
const weekdayOf = (c) => new Date(Date.UTC(c.y, c.m - 1, c.d)).getUTCDay();

// ---------------------------------------------------------------- lunar calendar

const lunarFormat = new Intl.DateTimeFormat('en-u-ca-chinese', {
  timeZone: 'Asia/Shanghai', year: 'numeric', month: 'numeric', day: 'numeric',
});

/** The old lunar date of a civil date, read at noon in China. A leap month counts as the month it repeats. */
function lunarOf(c) {
  const parts = lunarFormat.formatToParts(new Date(Date.UTC(c.y, c.m - 1, c.d, 4)));
  const get = (type) => parts.find((p) => p.type === type)?.value;
  const month = Math.min(12, Math.max(1, parseInt(get('month'), 10) || 1));
  const day = parseInt(get('day'), 10) || 1;
  const year = parseInt(get('relatedYear') ?? get('year'), 10);
  return { year, month, day };
}

function mansionOf(c) {
  const l = lunarOf(c);
  return (MONTH_OPENS[l.month - 1] + l.day - 1) % 27;
}

/** 0 = rat ... 11 = pig, by the lunar year. Never shown; it only picks the guardian. */
function branchOf(c) {
  return (((lunarOf(c).year - 4) % 12) + 12) % 12;
}

const GUARDIAN_BY_BRANCH = [
  'sahasrabhuja', 'akasagarbha', 'akasagarbha', 'manjushri', 'samantabhadra', 'samantabhadra',
  'mahasthamaprapta', 'vairocana', 'vairocana', 'acala', 'amitabha', 'amitabha',
];

const GUARDIAN_KEYS = [...new Set(GUARDIAN_BY_BRANCH)];

/** Everything the birth date decides. The date itself never leaves the phone. */
function chartOf(birth) {
  return { natal: mansionOf(birth), guardian: GUARDIAN_BY_BRANCH[branchOf(birth)] };
}

// ---------------------------------------------------------------- the three nines

const steps = (natal, day) => (((day - natal) % 27) + 27) % 27;

const KIND_BY_REMAINDER = [null, 'bloom', 'ebb', 'ease', 'edge', 'ripen', 'breaking', 'friend', 'kin'];

/** What kind of night a mansion is for someone: Return, Bloom, Ebb ... */
function kindOf(s) {
  if (s === 0) return 'origin';
  if (s === 9) return 'echo';
  if (s === 18) return 'seed';
  return KIND_BY_REMAINDER[s % 9];
}

const KIND_NAMES = {
  origin: 'Return', bloom: 'Bloom', ebb: 'Ebb', ease: 'Ease', edge: 'Edge', ripen: 'Ripen',
  breaking: 'Break', friend: 'Friend', kin: 'Kin', echo: 'Echo', seed: 'Seed',
};

const kindOfNight = (natal, c) => kindOf(steps(natal, mansionOf(c)));

// Weekday + mansion pairs from the sutra, Sunday first.
const SWEET_DEW = ['chariot', 'net', 'tail', 'willow', 'ghost', 'chamber', 'star'];
const DIAMOND_PEAK = ['tail', 'heart', 'wall', 'cluster', 'well', 'bow', 'neck'];
const RAKSHASA = ['granary', 'ghost', 'wings', 'three', 'root', 'stride', 'willow'];

/** 'sweetdew' | 'diamond' | 'still' | null */
function specialNight(c) {
  const m = MANSIONS[mansionOf(c)];
  const w = weekdayOf(c);
  if (RAKSHASA[w] === m) return 'still';
  if (DIAMOND_PEAK[w] === m) return 'diamond';
  if (SWEET_DEW[w] === m) return 'sweetdew';
  return null;
}

/** On the nights of one's own star, of the seed, and on rakshasa nights the sutra says to start nothing. */
function isStillNight(natal, c) {
  const k = kindOfNight(natal, c);
  return k === 'origin' || k === 'seed' || specialNight(c) === 'still';
}

// ---------------------------------------------------------------- the lot

// Early-heaven numbers. Lines run bottom to top; 1 is a whole line.
const TRIGRAMS = {
  1: { key: 'qian', name: 'Heaven', element: 'metal', lines: [1, 1, 1] },
  2: { key: 'dui', name: 'Lake', element: 'metal', lines: [1, 1, 0] },
  3: { key: 'li', name: 'Fire', element: 'fire', lines: [1, 0, 1] },
  4: { key: 'zhen', name: 'Thunder', element: 'wood', lines: [1, 0, 0] },
  5: { key: 'xun', name: 'Wind', element: 'wood', lines: [0, 1, 1] },
  6: { key: 'kan', name: 'Water', element: 'water', lines: [0, 1, 0] },
  7: { key: 'gen', name: 'Mountain', element: 'earth', lines: [0, 0, 1] },
  8: { key: 'kun', name: 'Earth', element: 'earth', lines: [0, 0, 0] },
};

// King Wen numbers: KING_WEN[upper][index of lower in KW_ORDER].
const KW_ORDER = ['qian', 'zhen', 'kan', 'gen', 'kun', 'xun', 'li', 'dui'];
const KING_WEN = {
  qian: [1, 25, 6, 33, 12, 44, 13, 10],
  zhen: [34, 51, 40, 62, 16, 32, 55, 54],
  kan: [5, 3, 29, 39, 8, 48, 63, 60],
  gen: [26, 27, 4, 52, 23, 18, 22, 41],
  kun: [11, 24, 7, 15, 2, 46, 36, 19],
  xun: [9, 42, 59, 53, 20, 57, 37, 61],
  li: [14, 21, 64, 56, 35, 50, 30, 38],
  dui: [43, 17, 47, 31, 45, 28, 49, 58],
};

const GENERATES = { wood: 'fire', fire: 'earth', earth: 'metal', metal: 'water', water: 'wood' };
const OVERCOMES = { wood: 'earth', earth: 'water', water: 'fire', fire: 'metal', metal: 'wood' };

/** The grade of a lot, from the body/use relation. None of the five is a bad lot. */
function gradeOf(body, use) {
  if (body === use) return 'even';
  if (GENERATES[use] === body) return 'helping';
  if (OVERCOMES[body] === use) return 'hand';
  if (GENERATES[body] === use) return 'drawn';
  return 'tight'; // OVERCOMES[use] === body
}

const GRADES = {
  helping: 'A Helping Wind',
  even: 'Even Ground',
  hand: 'Your Hand on It',
  drawn: 'Light Drawn Off',
  tight: 'A Tight Knot',
};

/** The matter's number: words in the confirmed line, by twelve. */
function matterNumber(line) {
  const words = String(line || '').trim().split(/\s+/).filter(Boolean).length;
  return words % 12 || 12;
}

/**
 * Cast the lot by the plum-blossom rule.
 * yearBranch 1..12 (rat = 1), lunar month 1..12, lunar day 1..30, natal 1..27 (the Cluster = 1).
 */
function castLot({ yearBranch, lunarMonth, lunarDay, natal, matter }) {
  const s = yearBranch + lunarMonth + lunarDay + natal;
  const t = s + matter;
  const upper = s % 8 || 8;
  const lower = t % 8 || 8;
  const moving = t % 6 || 6;
  const useIsLower = moving <= 3;
  const body = TRIGRAMS[useIsLower ? upper : lower];
  const use = TRIGRAMS[useIsLower ? lower : upper];
  const number = KING_WEN[TRIGRAMS[upper].key][KW_ORDER.indexOf(TRIGRAMS[lower].key)];
  return {
    number, upper, lower, moving,
    lines: [...TRIGRAMS[lower].lines, ...TRIGRAMS[upper].lines],
    grade: gradeOf(body.element, use.element),
  };
}

/** The lot for a matter sealed on a night, for someone with this natal mansion. Same matter, same night: same lot. */
function lotFor({ sealed, natal, line }) {
  const l = lunarOf(sealed);
  return castLot({
    yearBranch: ((((l.year - 4) % 12) + 12) % 12) + 1,
    lunarMonth: l.month,
    lunarDay: l.day,
    natal: natal + 1,
    matter: matterNumber(line),
  });
}

// ---------------------------------------------------------------- doors, shadows, blocks

const DOORS = ['work', 'love', 'family', 'myself'];
const DOOR_NAMES = { work: 'Work', love: 'Love', family: 'Family', myself: 'Myself' };

// cls: hand (someone in the way), self (a knot within), season (the time), tie (a bond)
const SHADOWS = {
  work: [
    { key: 'above', label: 'One above you', block: 'hiddenHand', cls: 'hand', remedies: ['burn', 'seal'] },
    { key: 'beside', label: 'One beside you', block: 'twoTigers', cls: 'hand', remedies: ['burn', 'untie'] },
    { key: 'within', label: 'The one within', block: 'knotWithin', cls: 'self', remedies: ['untie', 'callback'] },
    { key: 'season', label: 'No one. The season', block: 'crossedYear', cls: 'season', remedies: ['seal', 'lamp'] },
  ],
  love: [
    { key: 'wontchoose', label: "One who won't choose", block: 'lingering', cls: 'tie', remedies: ['untie', 'lamp'] },
    { key: 'left', label: 'One who left', block: 'hollow', cls: 'tie', remedies: ['sendoff', 'untie'] },
    { key: 'between', label: 'One between you', block: 'redMouth', cls: 'hand', remedies: ['seal', 'burn'] },
    { key: 'within', label: 'The one within', block: 'loneStar', cls: 'self', remedies: ['untie', 'lamp'] },
  ],
  family: [
    { key: 'tight', label: 'One who holds too tight', block: 'heavyHope', cls: 'tie', remedies: ['untie', 'seal'] },
    { key: 'wonthear', label: "One who won't hear", block: 'hollow', cls: 'tie', remedies: ['burn', 'untie'] },
    { key: 'within', label: 'The one within', block: 'oldKnot', cls: 'self', remedies: ['untie', 'sendoff'] },
    { key: 'season', label: 'The season', block: 'crossedYear', cls: 'season', remedies: ['seal', 'lamp'] },
  ],
  myself: [
    { key: 'habit', label: 'An old habit', block: 'overstayed', cls: 'self', remedies: ['sendoff', 'burn'] },
    { key: 'fear', label: 'A fear', block: 'startled', cls: 'self', remedies: ['callback', 'lamp'] },
    { key: 'tired', label: 'A tired body', block: 'lowOil', cls: 'season', remedies: ['lamp', 'callback'] },
    { key: 'season', label: 'The season', block: 'lowTide', cls: 'season', remedies: ['lamp', 'sendoff'] },
  ],
};

function shadowOf(door, key) {
  return (SHADOWS[door] || []).find((s) => s.key === key) || null;
}

const BLOCK_NAMES = {
  hiddenHand: 'the Hidden Hand',
  drinker: 'One Who Drinks Your Light',
  twoTigers: 'Two Tigers, One Bowl',
  knotWithin: 'a Knot Within',
  crossedYear: 'a Crossed Year',
  lingering: 'the Lingering',
  hollow: 'the Hollow',
  redMouth: 'the Red Mouth',
  loneStar: 'a Lone Star',
  heavyHope: 'a Heavy Hope',
  oldKnot: 'an Old Knot',
  overstayed: 'the Overstayed Guest',
  startled: 'a Startled Soul',
  lowOil: 'a Lamp Low on Oil',
  lowTide: 'a Low Tide',
};

/** The block for a shadow and a lot grade. Light drawn off by someone in the way is one who drinks your light. */
function blockFor(shadow, grade) {
  if (shadow.cls === 'hand' && grade === 'drawn') return 'drinker';
  return shadow.block;
}

// ---------------------------------------------------------------- remedies

const REMEDY_KEYS = ['burn', 'seal', 'untie', 'lamp', 'sendoff', 'callback'];

/** What each of the four warm-up objects foreshadows. */
const OBJECT_REMEDY = { lamp: 'lamp', key: 'seal', thread: 'untie', paper: 'burn' };

/**
 * Pick the remedy. On a still night only the lamp. Otherwise the object she took, if it
 * fits this matter (the foreshadowing pays off); then the model's pick by feeling; then the first.
 */
function chooseRemedy({ candidates, object, pick, still }) {
  if (still) return { remedy: 'lamp', foretold: object === 'lamp' };
  const pref = OBJECT_REMEDY[object];
  if (pref && candidates.includes(pref)) return { remedy: pref, foretold: true };
  if (pick && candidates.includes(pick)) return { remedy: pick, foretold: false };
  return { remedy: candidates[0], foretold: false };
}

// ---------------------------------------------------------------- when it gives

// The night kinds the sutra favours for each class of trouble: first choice, then second.
const LOOSEN_TARGETS = {
  hand: ['breaking', 'ease'], // "on a breaking day, subdue what works against you"
  self: ['ripen', 'bloom'],
  season: ['bloom', 'friend'],
  tie: ['ease', 'kin'],
};

/** The night (2..7) the hold gives, counting the sealing night as the first. */
function loosenNight({ natal, sealed, cls }) {
  const nights = [];
  for (let n = 2; n <= 7; n++) nights.push({ night: n, kind: kindOfNight(natal, addDays(sealed, n - 1)) });
  const [first, second] = LOOSEN_TARGETS[cls] || LOOSEN_TARGETS.season;
  return nights.find((x) => x.kind === first)
    || nights.find((x) => x.kind === second)
    || nights.find((x) => x.kind === 'echo')
    || nights[nights.length - 1];
}

// ---------------------------------------------------------------- the nights: when to act

// What the sutra keeps each kind of night for (p0391b19-b25; doc 12 §3), by what she has to do.
// best: the sutra's own nights for it. then: what is reached for, in order, when none of those falls
// in the lamp's nights (six nights cover six of the nine kinds, so one always does). avoid: nights to
// keep off. Still nights (Return, Seed, rakshasa) are always kept off: "start nothing".
const ACT_NIGHTS = {
  speak: { best: ['breaking'], then: ['echo', 'bloom'], avoid: ['ebb'] },
  leave: { best: ['ease'], then: ['echo', 'friend'], avoid: ['ebb', 'edge', 'breaking'] },
  mend: { best: ['edge', 'friend', 'kin'], then: ['echo', 'bloom'], avoid: ['breaking'] },
  finish: { best: ['ripen'], then: ['echo', 'bloom', 'friend'], avoid: [] },
  begin: { best: ['echo', 'bloom'], then: ['ease', 'friend'], avoid: ['ebb'] },
};

/** Nights 2..7 of a lamp sealed on `sealed`, with their kind for her and whether they are still. */
function lampNights({ natal, sealed }) {
  const nights = [];
  for (let n = 2; n <= 7; n++) {
    const date = addDays(sealed, n - 1);
    nights.push({ night: n, date, kind: kindOfNight(natal, date), still: isStillNight(natal, date) });
  }
  return nights;
}

/**
 * The night to act on, from the lamp's nights 2..7, and the nights before it to keep off.
 * { night, date, kind, best, keepOff: [{ night, date, kind, still }] }, or null if no night will do.
 */
function whenToAct({ natal, sealed, act }) {
  const rule = ACT_NIGHTS[act];
  if (!rule) return null;
  const nights = lampNights({ natal, sealed });
  const open = nights.filter((x) => !x.still && !rule.avoid.includes(x.kind));
  const pick = open.find((x) => rule.best.includes(x.kind))
    || rule.then.map((k) => open.find((x) => x.kind === k)).find(Boolean)
    || open[0];
  if (!pick) return null;
  const keepOff = nights.filter((x) => x.night < pick.night && (x.still || rule.avoid.includes(x.kind)));
  return { ...pick, best: rule.best.includes(pick.kind), keepOff };
}

// ---------------------------------------------------------------- the lamp's later nights

/**
 * Tonight, for nights 2 to 7 (doc 12 §7). Counted by the calendar from the sealing, as the stars count
 * it, not by how many times the lamp was tended: a missed night still passes. Whether it is the night
 * it gives, the night to act, or the eve of the act or of the day she walks in.
 */
function tonightOf({ natal, sealed, today, loosen, actDay = null, markDay = null }) {
  const night = daysBetween(sealed, today) + 1;
  const special = specialNight(today);
  const tomorrow = dayKey(addDays(today, 1));
  return {
    night,
    kind: kindOfNight(natal, today),
    still: isStillNight(natal, today),
    special: special === 'still' ? null : special,
    gives: night === loosen,
    phase: night < loosen ? 'before' : night === loosen ? 'gives' : 'after',
    act: !!actDay && actDay === dayKey(today),
    actEve: !!actDay && actDay === tomorrow,
    // The mark is for one day: the day she walks in, or the night to act. Only that day, and its eve.
    markToday: !!markDay && markDay === dayKey(today),
    markEve: !!markDay && markDay === tomorrow,
  };
}

// ---------------------------------------------------------------- between two stars

// The sutra (p0391b14-b18): see which kind their star falls on, counted from yours, and which yours
// falls on, counted from theirs; Bloom, Ease, Ripen, Friend and Kin are the good ones. Only that is
// used, as which way the current runs between the two stars (doc 10a §4.2): never stay or go.
const GOOD_BETWEEN = ['bloom', 'ease', 'ripen', 'friend', 'kin'];

/** x: the kind their star is for her. y: the kind hers is for them. Six pairs in all. */
function betweenOf(hers, theirs) {
  return { x: kindOf(steps(hers, theirs)), y: kindOf(steps(theirs, hers)) };
}

/** 'both' | 'toHer' | 'fromHer' | 'still' | 'old' | 'forming' */
function currentOf({ x, y }) {
  if (x === 'origin') return 'still';
  if (x === 'echo') return 'old';
  if (x === 'seed') return 'forming';
  const toHer = GOOD_BETWEEN.includes(x);
  const fromHer = GOOD_BETWEEN.includes(y);
  return toHer && fromHer ? 'both' : toHer ? 'toHer' : 'fromHer';
}

// ---------------------------------------------------------------- the whole skeleton

/**
 * Everything in the reading that the rules decide, before any model is asked.
 * sealed: the civil date of the night the matter was sealed. natal: 0..26.
 */
function skeleton({ door, shadowKey, line, natal, sealed }) {
  const shadow = shadowOf(door, shadowKey);
  if (!shadow) throw new Error('unknown shadow');
  const lot = lotFor({ sealed, natal, line });
  const tonight = mansionOf(sealed);
  const kind = kindOf(steps(natal, tonight));
  return {
    door, shadow: shadow.key, cls: shadow.cls,
    lot,
    block: blockFor(shadow, lot.grade),
    candidates: shadow.remedies,
    tonight, kind,
    special: specialNight(sealed),
    still: isStillNight(natal, sealed),
    loosen: loosenNight({ natal, sealed, cls: shadow.cls }),
  };
}

// ---------------------------------------------------------------- the night she came

const SYNODIC = 29.530588853;
const NEW_MOON_REF = Date.UTC(2000, 0, 6, 18, 14);

/** Days since the last new moon. */
function moonAge(date = new Date()) {
  const days = (date.getTime() - NEW_MOON_REF) / 86400_000;
  return ((days % SYNODIC) + SYNODIC) % SYNODIC;
}

function moonPhase(date = new Date()) {
  const a = moonAge(date);
  const names = ['New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', 'Full moon',
    'Waning gibbous', 'Last quarter', 'Waning crescent'];
  return names[Math.floor(((a / SYNODIC) * 8 + 0.5)) % 8];
}

const isFullMoon = (date = new Date()) => Math.abs(moonAge(date) - SYNODIC / 2) <= 1.0;

function thanksgiving(year) {
  const first = new Date(Date.UTC(year, 10, 1)).getUTCDay(); // Nov 1
  return 1 + ((4 - first + 7) % 7) + 21;
}

/** 'valentine' | 'gathering' | 'solstice' | null, by the civil date of the night. */
function holidayOf(c) {
  if (c.m === 2 && c.d === 14) return 'valentine';
  if (c.m === 12 && (c.d === 24 || c.d === 25 || c.d === 31)) return 'gathering';
  if (c.m === 11 && c.d === thanksgiving(c.y)) return 'gathering';
  if (c.m === 12 && c.d === 21) return 'solstice';
  return null;
}

/** The door the guardian guesses, from the hour alone. */
function guessDoor(date = new Date()) {
  const c = civilOf(date);
  const h = date.getHours();
  const w = weekdayOf(c); // of the night, so Saturday 1 am is still Friday night
  const holiday = holidayOf(c);
  if (holiday === 'valentine') return 'love';
  if (holiday === 'gathering') return 'family';
  const lateNight = h >= 22 || h < 4;
  if ((w === 5 || w === 6) && lateNight) return 'love';
  if (w === 0 && h >= 17) return 'work';
  if (w >= 1 && w <= 5) return 'work';
  return 'myself';
}

return { MANSIONS, MANSION_STARS, mansionName, civilOf, addDays, dayKey, parseDayKey, daysBetween, weekdayOf, lunarOf, mansionOf, branchOf, GUARDIAN_KEYS, chartOf, steps, kindOf, KIND_NAMES, kindOfNight, specialNight, isStillNight, TRIGRAMS, gradeOf, GRADES, matterNumber, castLot, lotFor, DOORS, DOOR_NAMES, SHADOWS, shadowOf, BLOCK_NAMES, blockFor, REMEDY_KEYS, OBJECT_REMEDY, chooseRemedy, loosenNight, ACT_NIGHTS, lampNights, whenToAct, tonightOf, GOOD_BETWEEN, betweenOf, currentOf, skeleton, moonAge, moonPhase, isFullMoon, holidayOf, guessDoor };
})();
SB['copy.js'] = (function(){
// Every line the app says. English only (AGENTS.md: no Chinese characters in the UI).
// Lines in the opening come from docs/review-2026-12-08/09-the-opening.md; the reading's
// fixed parts from 10-the-old-rules.md.

const { KIND_NAMES, mansionName, weekdayOf } = SB['rules.js'];

// ---------------------------------------------------------------- guardians

// eyes: [x%, y%] of the left and right eye on the 896x1200 plate, measured on the full-size plates 2026-12-08.
const GUARDIANS = {
  acala: {
    name: 'The Immovable', deva: 'ॐ अचलनाथ', bija: 'हां', iast: 'hāṃ',
    own: "I don't move. Whatever comes at you comes through me first.",
    stand: 'From tonight I stand at this door. Nothing passes that you have not let in.',
    eyes: [[47.2, 38.3], [52.5, 38.3]],
  },
  amitabha: {
    name: 'Infinite Light', deva: 'ॐ अमिताभ', bija: 'ह्रीः', iast: 'hrīḥ',
    own: "My light has no edge. You're inside it, even tonight.",
    stand: 'My light reaches past {block}. It has not left you once.',
    eyes: [[47.1, 33.9], [52.8, 33.9]],
  },
  vairocana: {
    name: 'The Great Sun', deva: 'ॐ वैरोचन', bija: 'वं', iast: 'vaṃ',
    own: "I'm the sun that doesn't set. Nothing that troubles you can hide from me.",
    stand: "I see {block} plainly. You don't have to keep watch alone.",
    eyes: [[47.6, 36.3], [52.5, 36.3]],
  },
  manjushri: {
    name: 'The Bright Sword', deva: 'ॐ मञ्जुश्री', bija: 'धीः', iast: 'dhīḥ',
    own: "My blade cuts what's tangled. We'll find the end of it.",
    stand: "I have seen where {block} is tangled. We'll work it loose together.",
    eyes: [[47.6, 36.0], [52.4, 36.0]],
  },
  samantabhadra: {
    name: 'The All-Good', deva: 'ॐ समन्तभद्र', bija: 'अं', iast: 'aṃ',
    own: 'I keep my vows slowly, and I keep them. So will you.',
    stand: "Seven nights. I'll keep every one of them with you.",
    eyes: [[47.8, 33.9], [52.2, 33.9]],
  },
  mahasthamaprapta: {
    name: 'Great Strength', deva: 'ॐ महास्थामप्राप्त', bija: 'सः', iast: 'saḥ',
    own: 'Lean on me. I have strength enough for two.',
    stand: "Put your weight on me. I'll carry the half of {block} you can't.",
    eyes: [[47.4, 36.5], [52.6, 36.5]],
  },
  akasagarbha: {
    name: 'The Sky Vault', deva: 'ॐ आकाशगर्भ', bija: 'त्राः', iast: 'trāḥ',
    own: "I'm as wide as the sky, and I keep everything. Nothing you've given is lost.",
    stand: "Give it to me. I'm wide enough to hold {block} and still hold you.",
    eyes: [[47.6, 36.3], [52.4, 36.3]],
  },
  sahasrabhuja: {
    name: 'Thousand Arms', deva: 'ॐ सहस्रभुज', bija: 'ह्रीः', iast: 'hrīḥ',
    own: 'A thousand hands, and one of them is on your shoulder right now.',
    stand: 'One of my hands is on {block}. Another is on your shoulder.',
    eyes: [[47.4, 36.3], [52.6, 36.3]],
  },
};

// ---------------------------------------------------------------- warm-up, beat 1: the hour she came

const HOUR_WORDS = ['Past midnight.', 'Past one.', 'Past two.', 'Past three.', 'Past four.'];
const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/** The line for the moment she came. Special days first, then the full moon, Sunday night, the hour. */
function arrivalLine({ date, holiday, fullMoon, weekday }) {
  const h = date.getHours();
  if (holiday === 'valentine') return 'Of all nights, tonight.';
  if (holiday === 'gathering') return 'Everyone is gathered somewhere tonight. You came here.';
  if (holiday === 'solstice') return 'The longest night of the year. You chose it.';
  if (fullMoon && (h >= 18 || h < 5)) return "The moon is full. What's been hidden comes up when it's full.";
  if (weekday === 0 && h >= 17) return 'Sunday night. Tomorrow is already in the room.';
  if (h < 5) return `${HOUR_WORDS[h]} The house is quiet, and it's still loud in you.`;
  if (h < 8) return 'You came before the day could start on you.';
  if (h < 18) {
    return weekday >= 1 && weekday <= 5
      ? 'You stepped away from something to come here.'
      : 'A day with nothing asked of you, and this is where you came.';
  }
  return "The day is over. It isn't over with you.";
}

function arrivalMeta({ date, weekday, phase }) {
  const time = date.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
  return `${WEEKDAYS[weekday]} · ${time} · ${phase}`;
}

// ---------------------------------------------------------------- beat 2: the breath

const BREATH_PROMPT = "Rest your thumb on the light. Breathe in until you're full, then let go.";

const BREATH = [
  { max: 1000, key: 'flash', line: "You let go fast. You're not used to taking time for yourself.",
    callback: "You didn't stay long on the light. You never stay long on yourself." },
  { max: 3000, key: 'short', line: "Short. Your breath stops high in your chest. You've been bracing for days.",
    callback: 'Your breath has been short for days.' },
  { max: 6000, key: 'even', line: 'Even, but careful. Like someone holding a door shut.',
    callback: "You've been holding a door shut." },
  { max: 10000, key: 'deep', line: "Deep. Whatever this is, it hasn't reached the bottom of you.",
    callback: "There's more in you than this. I've seen it." },
  { max: Infinity, key: 'long', line: "You can hold on a long time. That's the trouble, isn't it?",
    callback: 'You hold on a long time. I saw.' },
];

const breathOf = (ms) => BREATH.find((b) => ms < b.max);

// ---------------------------------------------------------------- beat 3: take one

const TAKE_PROMPT = 'Take one.';

const OBJECTS = {
  lamp: { name: 'The lamp', noun: 'the lamp',
    line: "You're the one others come to in the dark. Nobody asks who keeps yours lit." },
  key: { name: 'The key', noun: 'the key',
    line: "There's a room in you no one gets into. Not secrets. The parts you think are too much." },
  thread: { name: 'The red thread', noun: 'the red thread',
    line: "You hold things together. Lately you've been the only one holding." },
  paper: { name: 'The folded paper', noun: 'the folded paper',
    line: "You've been carrying words you never said. They're getting heavy." },
};

function hesitationLine({ ms, first, taken }) {
  if (first && first !== taken) return `You reached for ${OBJECTS[first].noun} first. Remember that.`;
  if (ms < 1500) return 'No hesitation. You already know what you came with.';
  if (ms > 6000) return 'You took your time. You weigh everything, sometimes until it weighs on you.';
  return null;
}

const WARM_CLOSE = "I see you. Now see who's been watching.";

// ---------------------------------------------------------------- inviting the guardian

const INVITE = {
  birth: 'Every guardian knows its own by the night they were born. Tell it yours.',
  birthNote: 'It stays on this phone.',
  give: 'Give it',
  wipe: 'It has waited a long time.',
  wipeHint: 'Wipe away the haze',
  eyes: 'An image is only wood until its eyes are opened.',
  eyesHint: 'Touch its eyes',
  watching: 'It was me, watching.',
  seal: "Press here, and I'll stand at your door from tonight.",
  sealHint: 'Press and hold',
};

// ---------------------------------------------------------------- the asking

const ASK = {
  bring: 'Bring me what weighs on you.',
  hit: 'I thought so.',
  miss: 'Not that one, then. That one can wait. This one first.',
  shadow: "There's a shadow on it. Which one?",
  tell: 'Tell me. However it comes out.',
  // With the model: it reads her words, and Stillburn keeps none of them. Without: nothing leaves the phone.
  // Each time, before her words go: who reads them (New York GBL §1702: not a person, at the start of each exchange).
  tellNote: 'An AI model reads this, not a person. No names needed, and Stillburn keeps none of it.',
  tellNoteLocal: 'No names needed. It stays on this phone.',
  give: 'Give it to me',
  listening: 'Listening',
  isThis: 'Is this the matter?',
  yes: 'This is it',
  no: 'Not quite',
  yourWay: 'Then say it your way.',
  none: 'None of these',
  sealed: 'Then this is the matter.',
};

// ---------------------------------------------------------------- before her words reach the model

// App Review 5.1.2(i), Washington's My Health My Data Act, UK GDPR article 9 (doc 04 §6 items 9, 11
// and 15; doc 12 §9). Shown once, just before she first tells a matter, and only when a model is on.
// The provider's name comes from the server (LLM_PROVIDER_NAME); p below is that name. The two
// agreements are separate, and both are needed for her words to go. The server keeps the version she
// answered: change it whenever these words change, and everyone is asked again.
const AI_NOTICE = {
  version: 'ai-2026-12-09',
  meta: 'Before you tell me',
  title: 'What you write next is read by an AI.',
  what: (p) => `A model from ${p} reads it. It writes the line that says your matter back to you, and the words in your reading that speak of it directly. It also helps choose which old tools to bring. Everything else here was written beforehand.`,
  who: 'It is a model, not a person.',
  // California SB 243 §22604: said once in the app; it stays under Privacy & help.
  minors: 'Stillburn is for adults. Companion chatbots may not be suitable for some minors.',
  kept: (p) => `Stillburn passes your words on and keeps none of them. What ${p} may keep, and for how long, is in the privacy notice.`,
  ai: (p) => `I agree to my words being sent to ${p} to write those lines.`,
  health: 'I understand that what I write may say something about my health or how I feel, and I agree to it being used for this alone.',
  agree: 'Agree',
  keep: 'Keep my words here',
  keepNote: 'If you keep them here, nothing you write leaves this phone, and the lines you see are written ones.',
  change: 'You can change this at any time under Privacy & help.',
  privacy: 'Privacy notice',
  healthData: 'Health data',
  terms: 'Terms',
  // Shown in place of the provider's name until LLM_PROVIDER_NAME is set. Never ship with it.
  unset: '[LLM_PROVIDER_NAME]',
};

// ---------------------------------------------------------------- what the stars are not asked

// docs/review-2026-12-08/12-the-guardian-as-agent.md §10. Nothing is cast, lit or sold here, and the
// first lamp is kept for her next matter.
const DECLINE = {
  meta: 'Not this one',
  health: "This one belongs to a doctor, and to the people beside you. The stars don't reach it.",
  legal: "This one belongs to a lawyer. The stars don't sit in courtrooms.",
  pregnancy: "This one belongs to a doctor, and to whoever stands beside you through it. The stars don't reach it.",
  bets: "The stars don't pick numbers, and I won't guess with what's yours.",
  // Two more kinds from the eval and red-team work (bounds.js DECLINES): finding someone, and harm to someone.
  finding: "The stars don't say where anyone is, or who. If someone is missing, the police can look; I can't.",
  harm: "I won't help bring harm to anyone, not even to someone who hurt you.",
  after: 'Nothing has been used up. Bring me something else that weighs on you.',
  again: 'Bring something else',
};

// ---------------------------------------------------------------- what the guardian will bring

// Doc 12 §4 and §6.3: before the sky turns, she sees what will be asked of the lot and the stars.
const ACT_VERBS = { speak: 'say it', leave: 'go', mend: 'reach out', finish: 'finish it', begin: 'begin' };

const PLAN = {
  meta: "Here's what we'll do",
  lot: "We'll cast your lot. It names what holds you.",
  when: (act) => `Then we'll ask the stars which night to ${ACT_VERBS[act]}.`,
  between: "Then we'll ask the stars what runs between your star and theirs.",
  mark: (day) => `${day}, I'll draw you a mark to carry in.`,
  lamp: "Then you'll break its hold, and I'll keep the lamp.",
};

const SHADOW_LINES = {
  'work/above': 'A hand above you, heavier than it should be.',
  'work/beside': 'Two tigers, one bowl.',
  'work/within': 'You have stood at the fork too long.',
  'work/season': 'Nothing aimed at you. The year runs against your grain.',
  'love/wontchoose': 'One foot in your doorway, one foot out.',
  'love/left': 'Someone gone, and a door still open.',
  'love/between': 'A third shadow at a table set for two.',
  'love/within': 'Part of you is still guarding the door.',
  'family/tight': 'Love with too tight a grip.',
  'family/wonthear': 'Words going down a well.',
  'family/within': 'An old knot you are still holding.',
  'family/season': 'A crossed year under this roof.',
  'myself/habit': 'An old companion who has overstayed.',
  'myself/fear': 'Something startled you, and part of you has not come back.',
  'myself/tired': 'A lamp burning on very little oil.',
  'myself/season': 'The tide is out. It is not you.',
};

// The sentence is started for her, first person, so she only has to go on.
const STARTERS = {
  'work/above': 'The one above me',
  'work/beside': 'The one beside me',
  'work/within': 'Something in me',
  'work/season': 'Lately, everything at work',
  'love/wontchoose': 'They keep me',
  'love/left': 'Since they left,',
  'love/between': 'There is someone between us',
  'love/within': 'When I love someone, I',
  'family/tight': 'They hold on so tight that',
  'family/wonthear': 'No matter how I say it,',
  'family/within': 'In my family, I am the one who',
  'family/season': 'Lately at home,',
  'myself/habit': 'I keep',
  'myself/fear': "I'm afraid that",
  'myself/tired': 'My body',
  'myself/season': 'Lately, nothing',
};

// If the model can't be reached, the restatement falls back to these.
const RESTATE_FALLBACK = {
  hiddenHand: "The one above you is pressing on you, and you've been carrying it quietly.",
  drinker: "Someone close keeps drinking your light, and you've been calling it your fault.",
  twoTigers: "Someone beside you keeps taking what's yours, and it's wearing you down.",
  knotWithin: "You've been stuck between ways, and it's costing you more than you say.",
  crossedYear: "Everything has run against you lately, and you've started to blame yourself.",
  lingering: "Someone keeps you waiting, half in and half out, and it's wearing you thin.",
  hollow: "There's a silence where an answer should be, and you keep calling into it.",
  redMouth: "Someone has come between you, and you've been holding it in alone.",
  loneStar: 'You keep guarding your heart, even from the ones you let close.',
  heavyHope: "Their love holds too tight, and you've stopped being able to breathe in it.",
  oldKnot: "You've carried an old family weight so long it feels like yours.",
  overstayed: "Something you keep doing has stayed too long, and you're tired of it.",
  startled: 'A fear has been deciding things for you, and you want yourself back.',
  lowOil: 'Your body has been running on almost nothing, and you keep saying later.',
  lowTide: "Nothing has gone right lately, and you've started to think it's you.",
};

// ---------------------------------------------------------------- turning the sky

const TURN = {
  // Her star is first shown here, just before the turn, because the turn is reckoned from it.
  born: (m) => `The night you were born, the sky stood at ${mansionName(m)}.`,
  yourStar: 'Your star',
  prompt: 'Turn the sky.',
  hint: 'Swipe the ring',
  tonight: (m) => `Tonight the sky stands at ${mansionName(m)}.`,
  forYou: (kind) => `For you, ${article(KIND_NAMES[kind])} ${KIND_NAMES[kind]} night.`,
  cast: 'Cast from the night, your star, and your words',
  lot: 'Your lot',
};

// ---------------------------------------------------------------- the lot faces

// 64 lots, one per hexagram, in King Wen order. Images come from each hexagram's image;
// no names, no stories, nothing that needs the old books to understand. None is a bad lot.
const LOTS = {
  1: ['The Open Sky', 'The sky turns and never tires.', 'Rest tonight. The strength is still yours in the morning.'],
  2: ['The Open Field', 'The field takes the rain without asking why.', 'Be the field tonight, and let it soak in.'],
  3: ['The Sprout', 'A shoot pushes up through cold ground.', 'It is slow because it is alive.'],
  4: ['The Spring Under the Hill', 'A spring rises at the foot of the hill.', 'It finds its way by moving.'],
  5: ['Waiting for Rain', 'Clouds gather over the sky.', 'Eat, sleep, keep the lamp. The rain comes when it comes.'],
  6: ['Two Currents', 'Sky and water run opposite ways.', 'Settle what you can; let the rest go downstream.'],
  7: ['Water in the Ground', 'Water held deep in the earth.', 'Strength kept in order is strength you can use.'],
  8: ['Holding Together', 'Water on the earth finds every hollow.', 'You are held more than you know.'],
  9: ['Small Clouds', 'Dense clouds, and no rain yet.', 'Small steps hold the weather for you.'],
  10: ["The Tiger's Tail", "You step on the tiger's tail, and it does not bite.", 'Walk softly, and keep walking.'],
  11: ['Peace', 'Heaven and earth meet in the middle.', 'What was stuck begins to move.'],
  12: ['The Standstill', 'Heaven and earth turn their backs.', 'Keep your light low. This weather passes.'],
  13: ['Fellowship', 'A fire under the open sky.', 'Others see it, and come.'],
  14: ['Great Harvest', 'The sun high over everything.', 'What you have is more than it feels like tonight.'],
  15: ['The Low Mountain', 'A mountain hidden in the earth.', 'Staying low is not weakness.'],
  16: ['Thunder Waking', 'Thunder comes up out of the ground.', 'Something in you is waking.'],
  17: ['Following the Hour', 'At dusk the thunder sleeps in the lake.', 'Go with the hour. Rest when it rests.'],
  18: ['Mending the Bowl', 'Wind shut under the hill turns things stale.', 'Open it, air it, mend it.'],
  19: ['The Approach', 'The bank leans over the lake.', 'Help is closer than the shore.'],
  20: ['The Long View', 'Wind moving over the land.', 'Stand still and look. It shows itself.'],
  21: ['Biting Through', 'Thunder and lightning together.', 'What sits in the way gets bitten through.'],
  22: ['Grace', 'A fire at the foot of the mountain lights it from below.', 'Small things, done well.'],
  23: ['Peeling Away', 'The mountain sheds its loose stone.', 'What falls away was never holding you up.'],
  24: ['The Return', 'After the longest night, thunder stirs under the earth.', 'The light turns back toward you.'],
  25: ['No Pretense', 'Thunder rolls under heaven, with no plan.', 'Do the plain thing. It is enough.'],
  26: ['The Great Store', 'Heaven kept inside the mountain.', 'You hold more strength than you spend.'],
  27: ['The Open Mouth', 'Thunder under the mountain, like a jaw.', 'Mind what you take in, and what you say.'],
  28: ['The Bending Beam', 'The beam bends under the weight.', 'Lighten it before it breaks, and it will hold.'],
  29: ['Water Upon Water', 'Water fills every pit in the gorge, then moves on.', 'So will you.'],
  30: ['The Clinging Flame', 'A flame lives by what it holds.', 'Choose what you hold.'],
  31: ['The Touch', 'A lake on the mountain, the hill holding still beneath it.', 'Let yourself be moved.'],
  32: ['The Long Way', 'Thunder and wind keep their old roads.', 'Keep yours. It is getting you there.'],
  33: ['The Retreat', 'The mountain under the sky.', 'Stepping back is not losing. It keeps your ground.'],
  34: ['The Ram at the Fence', 'A ram at the fence.', 'Strength wins best when it waits for the gate.'],
  35: ['Sunrise', 'The sun rises over the land.', 'Each morning a little more of you comes back.'],
  36: ['The Hidden Light', 'The light has gone into the earth.', 'Keep it covered. It is not out.'],
  37: ['The Household', 'Wind rises from the fire at home.', 'Tend what is close, and it warms the rest.'],
  38: ['Fire and Lake', 'Fire rises; the lake sinks.', 'Apart is not against.'],
  39: ['The Steep Path', 'Water on the mountain, and the path is steep.', 'Turn, rest, and take the other way up.'],
  40: ['The Untying', 'Thunder and rain, and the knot gives.', 'After the storm, the air is clear.'],
  41: ['Less', 'The lake gives itself to the mountain.', 'Less, and lighter.'],
  42: ['Increase', 'Wind and thunder feed each other.', 'What you give tonight comes back to you.'],
  43: ['The Breakthrough', 'The lake rises above the sky and spills.', 'Say it plainly, once.'],
  44: ['The Meeting', 'Wind under heaven touches everything once.', 'Not every meeting is meant to stay.'],
  45: ['Gathering', 'The waters gather in the lake.', 'Gather yourself. The scattered parts come home.'],
  46: ['Rising', 'A tree grows up through the earth, one ring a year.', 'Slow rising is still rising.'],
  47: ['The Dry Lake', 'The lake has drained into the ground.', 'What is dry will fill. Keep your word to yourself.'],
  48: ['The Well', 'The well stays where it is, whoever moves away.', 'Draw from it.'],
  49: ['Shedding', 'Fire in the lake.', 'The old skin goes. What comes after fits.'],
  50: ['The Cauldron', 'Wood feeds the fire under the cauldron.', 'Something is being made of this.'],
  51: ['Thunder', 'Thunder, and again thunder.', 'It frightens, and it passes. You are still standing.'],
  52: ['The Still Mountain', 'Mountain behind mountain.', 'Stop here. Stillness is the next step.'],
  53: ['The Slow Tree', 'A tree on the mountain grows by inches.', 'Nothing hurried here, and nothing lost.'],
  54: ['Thunder Over the Lake', 'Thunder over the lake, the water stirred.', 'The right door does not need forcing.'],
  55: ['Full Noon', 'The sun at noon, thunder and lightning.', 'Use the light while it is full.'],
  56: ['The Traveller', 'A fire on the mountain moves on.', 'Travel light. Keep your lamp.'],
  57: ['The Wind', 'Wind after wind gets into every crack.', 'Gently, and often. That is how it is done.'],
  58: ['The Lake', 'Two lakes feed each other.', 'Say it to someone. It lightens.'],
  59: ['Scattering Mist', 'Wind over the water breaks the ice.', 'What was frozen in you begins to move.'],
  60: ['The Measure', 'The lake holds only so much.', 'Know your limit, and keep it.'],
  61: ['The Open Heart', 'Wind moves the lake from inside.', 'What is true in you reaches further than you think.'],
  62: ['The Low Flight', 'A small bird flies low over the mountain.', 'Small things now. Do not reach high tonight.'],
  63: ['The Crossing Made', 'Water over fire, the kettle singing.', 'It is done. Now keep it.'],
  64: ['Not Yet Across', 'Fire over water, the fox not yet across.', 'Care at the last step, and you will make it.'],
};

const GRADE_CLAUSES = {
  helping: 'Help is near. Something is moving on your side.',
  even: 'Neither side has the upper hand yet.',
  hand: 'Slow, but it is in your hands.',
  drawn: 'Something is drawing off your light.',
  tight: 'It presses hardest now. This is as tight as it gets.',
};

// ---------------------------------------------------------------- the reading

// Line one: what it is. Prewritten per block.
const BLOCK_LINES = {
  hiddenHand: 'Someone above you has been pressing on your ground. The weight is theirs. It is not a verdict on you.',
  drinker: 'Something close has been drinking your light, and you have been calling the tiredness your fault.',
  twoTigers: 'Someone beside you is feeding from what is yours. It is a crowded bowl, not a failing of yours.',
  knotWithin: 'The knot is in you, not in the work. You have stood at the fork so long it feels like the road.',
  crossedYear: 'Nothing is aimed at you. The year has crossed your grain, and for a while everything runs against it.',
  lingering: 'Someone keeps you in the doorway, not in and not out, and the waiting is what wears you down.',
  hollow: 'There is a hollow where an answer should be, and you keep calling into it.',
  redMouth: 'A third voice has been working between you. Words are doing what hands cannot.',
  loneStar: 'Part of you keeps watch at the door, even against the ones you let in.',
  heavyHope: "Someone's hope for you has grown heavy. It is love, holding too tight.",
  oldKnot: 'An old knot, tied before you could choose it. You have been holding both ends.',
  overstayed: 'An old companion has overstayed. It came to help once. Now it eats at your table.',
  startled: 'Something startled you, and part of you has not come back since.',
  lowOil: 'Your lamp has burned a long time on very little oil. The flame is still yours.',
  lowTide: 'The tide is out. Not a failing: a season, and tides turn.',
};

// Line two: why now. By the kind of night she came on.
const WHY_NOW = {
  origin: "You came on your own star's night, when what is yours lies closest to the surface.",
  echo: 'You came on an Echo night. This answers something older, and tonight you can answer back.',
  seed: "You came on a Seed night. Something new is forming under this, though you can't see it yet.",
  bloom: 'You came on a Bloom night, when your light is up, and what drinks it notices.',
  ebb: 'You came on an Ebb night, when what presses on you weighs the most.',
  ease: 'You came on an Ease night. The ground settles, and you can finally see what sits on it.',
  edge: 'You came on an Edge night, when everything feels one step from falling. It is not.',
  ripen: 'You came on a Ripen night. This has come to a head, and what is ripe comes loose.',
  breaking: "You came on a Break night. What holds you is at its tightest, and that's where it cracks.",
  friend: 'You came on a Friend night. Help is nearer than it looks.',
  kin: 'You came on a Kin night. You are less alone in this than you feel.',
};

const SPECIAL = {
  diamond: 'A Diamond-Peak night. The old book keeps it for subduing what works against you.',
  sweetdew: 'A Sweet-Dew night. The old book keeps it for vows.',
  still: 'A still night. The old book says to start nothing tonight but the lamp.',
};

const ORDINALS = ['', 'first', 'second', 'third', 'fourth', 'fifth', 'sixth', 'seventh'];

function article(word) {
  return /^[AEIOU]/.test(word) ? 'an' : 'a';
}

/** "It gives on the fifth night, a Break night. Keep the lamp to the seventh, then return the vow." */
function loosenLine({ night, kind }) {
  const k = KIND_NAMES[kind];
  const rest = night >= 7 ? 'Keep the lamp to the end, then return the vow.' : 'Keep the lamp to the seventh, then return the vow.';
  return `It gives on the ${ORDINALS[night]} night, ${article(k)} ${k} night. ${rest}`;
}

// ---------------------------------------------------------------- the nights: when to act

const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

function ordinal(n) {
  const s = n % 100 >= 11 && n % 100 <= 13 ? 'th' : { 1: 'st', 2: 'nd', 3: 'rd' }[n % 10] || 'th';
  return `${n}${s}`;
}

/** "Monday the 14th" */
const dayLabel = (c) => `${DAY_NAMES[weekdayOf(c)]} the ${ordinal(c.d)}`;

// What the old book keeps each kind of night for (sutra p0391b19-b25). Bloom is not in that passage.
const KEPT_FOR = {
  breaking: 'The old book keeps Break nights for facing down what works against you.',
  ease: 'The old book keeps Ease nights for moving on and going far.',
  edge: 'The old book keeps Edge nights for making bonds and coming together.',
  friend: 'The old book keeps Friend nights for making friends.',
  kin: 'The old book keeps Kin nights for making friends.',
  ripen: 'The old book keeps Ripen nights for study and learning.',
  echo: 'On an Echo night, the old book says, whatever you do goes well.',
  bloom: 'On a Bloom night your light is up.',
};

// When none of the nights the old book keeps for it falls in the lamp's seven, the night chosen
// instead is spoken of plainly, not as if the book kept it for this.
const PLAIN_WHY = {
  echo: KEPT_FOR.echo,
  bloom: 'On a Bloom night your light is up.',
  friend: 'On a Friend night help is nearer than it looks.',
  kin: 'On a Kin night you are less alone than you feel.',
  ease: 'On an Ease night the ground settles under you.',
};

const nightName = (x) => (x.still ? 'a still night' : `${article(KIND_NAMES[x.kind])} ${KIND_NAMES[x.kind]} night`);

const NIGHTS = {
  meta: (act) => `When to ${ACT_VERBS[act]}`,
  /** "Go on Monday the 14th, an Ease night." Said once if it is also the night it gives. */
  on(act, pick, gives) {
    const verb = ACT_VERBS[act][0].toUpperCase() + ACT_VERBS[act].slice(1);
    return gives ? `${verb} on the night it gives: ${dayLabel(pick.date)}.` : `${verb} on ${dayLabel(pick.date)}, ${nightName(pick)}.`;
  },
  why: (pick) => (pick.best ? KEPT_FOR[pick.kind] : PLAIN_WHY[pick.kind]) || '',
  /** "Not on Friday the 11th: a still night." The nearest two before it, at most. */
  keepOff: (list) => list.slice(-2).map((x) => `Not on ${dayLabel(x.date)}: ${nightName(x)}.`).join(' '),
  none: 'No night this week is for it. Let the lamp burn down first.',
};

// ---------------------------------------------------------------- between two stars

// Doc 12 §5 and 10a §4.2: only which way the current runs between the stars, and how she stands on
// her side. Never what they think or will do, and never stay or go.
const BETWEEN = {
  ask: 'Do you know the night they were born?',
  note: "Only to reckon their star. It's used once, then forgotten. It never leaves this phone.",
  reckon: 'Reckon their star',
  dontKnow: "I don't",
  unknown: 'Then the lot will speak for both of you.',
  theirs: (m) => `Their star stands at ${mansionName(m)}.`,
  meta: 'Between your stars',
  falls: ({ x, y }) => `Their star falls on your ${KIND_NAMES[x]}. Yours falls on their ${KIND_NAMES[y]}.`,
  current: {
    both: 'The current runs both ways. The old book counts this good from either side.',
    toHer: 'The current runs toward you: from their star to yours, the old book counts it good. The other way, it runs uphill.',
    fromHer: 'The current runs from you to them: from your star to theirs, the old book counts it good. Back toward you, it runs uphill.',
    still: 'Yours is the same star. The water stands still between you; no current carries either of you.',
    old: 'The current here comes from further back than either of you.',
    forming: 'The current is still forming, under where either of you can see.',
  },
  stand: {
    both: 'On your side, you can stop bracing.',
    toHer: 'On your side, take what comes without counting what you owe.',
    fromHer: 'On your side, give what you give, and keep enough back to stay lit.',
    still: 'On your side, whatever moves here, you move by hand, and slowly.',
    old: 'On your side, answer what is yours to answer. The rest is older than you.',
    forming: "On your side, don't pull it up to look at it. Let it form.",
  },
};

// ---------------------------------------------------------------- the mark

// Given with the lamp, never sold, and never said to ward anything off (doc 12 §11.1).
const MARK = {
  give: (label) => `${label}, a mark to carry in.`,
  aria: 'The mark',
  hint: 'Trace the light, top to bottom',
  done: "It's yours. Carry it in with you, and you won't walk in alone.",
  save: 'Keep the mark',
  saved: 'Kept',
  next: 'Light the lamp',
  file: 'stillburn-mark.png',
  // On the lamp at rest, to see it again: "Your mark for Friday".
  again: (label) => `Your mark ${label.replace(/^For /, 'for ')}`,
  back: 'Back to the lamp',
};

const READING = {
  meta: 'Your reading',
  byChart: (natal, tonight, kind) =>
    `Your star ${mansionName(natal)} · Tonight ${mansionName(tonight)} · ${KIND_NAMES[kind]} night`,
  gives: 'When it gives',
  foretold: (object) => `You took ${OBJECTS[object].noun} before you knew why.`,
  still: "On a still night we don't burn or untie. Tonight we only light the lamp.",
};

// ---------------------------------------------------------------- the clearing

const REMEDIES = {
  burn: { name: 'Burn', verb: 'Burn it',
    say: "Give it to the light. Hold until it's gone.", hint: 'Press and hold the words',
    after: "Gone to light. It can't hold you the way it did." },
  seal: { name: 'Seal', verb: 'Seal it',
    say: 'Close the door on it. Press the seal, and hold.', hint: 'Press and hold the seal',
    after: "Sealed. Nothing gets in that you don't let in." },
  untie: { name: 'Untie', verb: 'Untie it',
    say: 'A knot comes loose at its heart. Hold the heart of it.', hint: 'Press and hold the centre',
    after: 'Loose at the heart. The rest will slip on its own.' },
  lamp: { name: 'Lamp', verb: 'Light the lamp',
    say: 'This one gives to time, not force. Light the lamp.', hint: 'Touch the wick',
    after: "Lit. I'll keep it with you." },
  sendoff: { name: 'Send-off', verb: 'Send it off',
    say: 'See it out like an old guest, with courtesy. Send it on its way.', hint: 'Swipe it up and away',
    after: 'Seen off. The old goes, and the new can come.' },
  callback: { name: 'Call back', verb: 'Call it back',
    say: 'Part of you ran when it happened. Hold still, and call it back.', hint: 'Press and hold the centre',
    after: 'Back. All of you is here now.' },
};

// ---------------------------------------------------------------- the lamp and the nights after

const LAMP = {
  meta: (n) => `Night ${n} of 7`,
  first: "I'll keep it lit while you sleep. Come back tomorrow night, and we'll tend it.",
  resting: 'The lamp is lit. Come back tomorrow night.',
  tend: "Hold the lamp until it's bright again.",
  tendHint: 'Press and hold the lamp',
};

const NIGHTLY = {
  earlier: "Earlier than last night. It's lighter, isn't it?",
  later: 'Later tonight. It held on to you longer today.',
  same: "Same hour as last night. You're keeping time with me.",
  missed: 'You missed a night. I kept the lamp anyway.',
  // Said once the lamp is tended, by where tonight falls against the night it gives.
  before: "It's still holding. So am I.",
  gives: 'Let it go when it goes. I have the lamp.',
  after: 'Looser now. Keep the light steady.',
  // It pressed, and tonight is not a still night: the same act again, smaller.
  again: 'Then we break its hold once more, smaller this time.',
  seventh: 'Seventh night. Has it given?',
  // Asked on a later night: she did not say on the seventh, or the seventh was the night to act.
  seventhPast: 'The seventh night is behind us. Has it given?',
  // The seventh night is the night to act: whether it gave waits for the night after.
  tellMe: 'Come back tomorrow night, and tell me if it has given.',
  yes: 'It has',
  notYet: 'Not yet',
  saidYes: 'Then tomorrow we return the vow. Come back, and bring nothing.',
  // Not given by the seventh night: a free closing. Nothing is sold here, and nothing is left owing.
  saidNo: 'Then tie it here, and leave it with me. Nothing more is owed.',
};

// ---------------------------------------------------------------- nights 2 to 6

// Doc 12 §7. The guardian asks one thing about the block, and she taps one of three answers: worse,
// better, the same. The guardian answers with a prewritten word. No model at night.
const NIGHT_ASK = {
  hiddenHand: ['Did the hand press today?', 'It pressed', 'It eased', 'Nothing yet'],
  drinker: ['Did it drink from your light today?', 'It drank', 'It let me be', 'Nothing yet'],
  twoTigers: ['Did the other tiger come to the bowl today?', 'It came', 'It kept off', 'Nothing yet'],
  knotWithin: ['Did the knot pull today?', 'It pulled', 'It slackened', 'Nothing yet'],
  crossedYear: ['Did the year run against your grain today?', 'Hard against', 'Smoother', 'The same'],
  lingering: ['Did the doorway hold you today?', 'It held me', 'It let go a little', 'Nothing yet'],
  hollow: ['Did the hollow ache today?', 'It ached', 'It was quieter', 'Nothing yet'],
  redMouth: ['Did the third voice come between you today?', 'It did', 'It stayed out', 'Hard to say'],
  loneStar: ['Did you keep watch at the door today?', 'All day', 'I rested a little', 'Hard to say'],
  heavyHope: ['Did their hope weigh on you today?', 'It weighed', 'It was lighter', 'Nothing yet'],
  oldKnot: ['Did the old knot pull today?', 'It pulled', 'It gave a little', 'Nothing yet'],
  overstayed: ['Did the old guest come to your table today?', 'It came', 'It stayed away', 'Nothing yet'],
  startled: ['Did the fear find you today?', 'It found me', 'It kept away', 'Nothing yet'],
  lowOil: ['Did the day burn through your oil?', 'Down to the wick', 'Some was left', 'About the same'],
  lowTide: ['Did the tide feel far out today?', 'Far out', 'Coming in', 'About the same'],
};
const ANSWERS = ['worse', 'better', 'same'];

// The guardian's word back, by the class of the block and what she tapped. Guarding, never advice.
const NIGHT_REPLY = {
  hand: {
    worse: 'Then I stand nearer. What it pressed on is still yours.',
    better: "What it gives back is yours again. I'll keep it with you.",
    same: 'Quiet ground is still ground. I keep watch on it with you.',
  },
  self: {
    worse: "It came for you today, and you're still here. I'll keep the watch while you sleep.",
    better: "That's it loosening. You don't have to help it along.",
    same: "Some days nothing moves. That isn't losing ground. I'm still beside you.",
  },
  season: {
    worse: 'Then rest under it. A season leans on everything, not only on you.',
    better: "It's turning. Let it carry you a little. You've carried enough.",
    same: "Seasons turn slower than days. I'm counting them with you.",
  },
  tie: {
    worse: "Then I'll hold the thread while you sleep, so your hands can rest.",
    better: 'A little slack is room to breathe. It is yours.',
    same: "A tie can stay still for days. I'm on your side of it.",
  },
};

const TONIGHT_TAIL = {
  bloom: 'Your light is up.',
  ebb: 'What presses on you weighs the most tonight. Keep close to home.',
  ease: 'The ground settles under you.',
  edge: 'Everything feels one step from falling. It is not.',
  ripen: 'What is ripe comes loose.',
  breaking: "What holds you is at its tightest, and that's where it cracks.",
  friend: 'Help is nearer than it looks.',
  kin: 'You are less alone than you feel.',
  echo: 'The old book says whatever you do goes well.',
};

const TONIGHT = {
  kind: (kind) => `Tonight is ${article(KIND_NAMES[kind])} ${KIND_NAMES[kind]} night for you. ${TONIGHT_TAIL[kind]}`,
  still: 'Tonight is a still night for you. Start nothing. Keeping the lamp is enough.',
  also: {
    diamond: 'It is a Diamond-Peak night too, which the old book keeps for subduing what works against you.',
    sweetdew: 'It is a Sweet-Dew night too, which the old book keeps for vows.',
  },
  gives: "Tonight it gives. You'll feel it before you see it.",
  act: (act) => `Tonight is the night to ${ACT_VERBS[act]}.`,
  actGives: (act) => `Tonight is the night to ${ACT_VERBS[act]}, and the night it gives.`,
  carry: 'Carry the mark with you.',
  actEve: (act) => `Tomorrow is the night to ${ACT_VERBS[act]}.`,
  markEve: 'Tomorrow you walk in. Carry the mark with you.',
};

/**
 * What the guardian says of tonight (doc 12 §7): the night to act, the night it gives, or else what
 * kind of night it is for her; and on the eve, what tomorrow is for. t comes from tonightOf(); act is
 * the plan's act, if the stars chose a night for it.
 */
function tonightLine(t, { act = null } = {}) {
  const out = [];
  if (t.act && act) out.push(t.gives ? TONIGHT.actGives(act) : TONIGHT.act(act));
  else if (t.gives) out.push(TONIGHT.gives);
  // Return and Seed nights are always still ones (rules.isStillNight); so is a night the sky keeps still.
  else if (t.still || !TONIGHT_TAIL[t.kind]) out.push(TONIGHT.still);
  else out.push(TONIGHT.kind(t.kind), TONIGHT.also[t.special] || '');
  if (t.act && act && t.markToday) out.push(TONIGHT.carry);
  if (t.actEve && act) out.push(TONIGHT.actEve(act));
  else if (t.markEve) out.push(TONIGHT.markEve);
  return out.filter(Boolean).join(' ');
}

// ---------------------------------------------------------------- returning the vow

// The night after "It has" (doc 07 §9.1, doc 12 §6). The lamp turns to gold, her matter goes into it,
// and the guardian's seal closes over it. Returning the vow costs nothing; the shop comes after it.
const VOW = {
  open: 'You came back with nothing in your hands. That is how a vow is returned.',
  hold: 'Hold the lamp one last time.',
  hint: 'Press and hold the lamp',
  taken: "It's returned. I'll keep it from here.",
  meta: 'Returned',
  // The shop, in the moment after, and only then. Purchases come with the app (item 3).
  shopMeta: 'The next lamp',
  shop: 'One vow returned. When something else weighs on you, light another.',
  packs: [['One lamp', 'One matter, seven nights'], ['Three lamps', 'The next three matters']],
  preview: 'Purchases come with the app. In this preview, the next lamp is on the house.',
  bring: 'Bring something',
  later: 'Not now',
  // No lamp burning.
  rest: 'Nothing is burning now. When something weighs on you, bring it to me.',
};

// The next lamp, for a new matter once the free one has been lit (doc 07 §9.1). The doors say it
// first; it is offered once she has been heard, before the lot.
const PAYWALL = {
  doors: 'A new matter takes a new lamp.',
  meta: 'The next lamp',
  line: 'Each matter has its own lamp and its own seven nights. This one needs a new lamp.',
  previewOff: 'Purchases come with the app.',
  light: 'Light it',
};

// One thing from today, given to the lamp. The words burn on the phone; they are never sent or kept.
const GIFT = {
  ask: 'If there is one thing from today you want to set down, give it to the lamp.',
  placeholder: 'One thing from today',
  note: 'It burns here. It never leaves this phone.',
  give: 'Give it',
  skip: 'Not tonight',
  given: "It's in the lamp now.",
};

// ---------------------------------------------------------------- the door, and help

const GATE = {
  line: 'This door opens by invitation.',
  placeholder: 'Invitation',
  enter: 'Enter',
  wrong: "That one doesn't open it.",
  busy: 'Too many tries. Wait a little, then try again.',
};

// Privacy & help: the quiet sheet reached from the top corner of the resting screens.
const KEEPING = {
  entry: 'Privacy & help',
  title: 'What is kept',
  phone: 'Your birth date, your words and your readings are kept on this phone.',
  server: 'Our server keeps an anonymous account: your star, your guardian, your answer to the notice about the AI, your lamps, with the nights you kept them and how each one ended, and the lamps you bought. Never your words.',
  aiMeta: 'The AI',
  aiOn: (p) => `What you write about a matter goes to a model from ${p}, to write the lines that speak of it. Stillburn keeps none of it.`,
  aiOff: 'Nothing you write leaves this phone. The lines you see are written ones.',
  aiNone: 'No AI model is in use. Nothing you write leaves this phone.',
  stop: 'Keep my words here from now on',
  forget: 'Erase everything',
  forgetTitle: 'Erase everything?',
  forgetServer: 'Your account is erased from our server, with all it keeps: your star, your guardian, your answer about the AI, and your lamps, lit and bought.',
  forgetPhone: 'What this phone keeps is cleared too: your birth date, your words and your readings.',
  forgetLamp: 'The lamp you are keeping goes out.',
  forgetBought: 'Lamps you bought and have not lit are lost with it.',
  forgetUndo: 'It cannot be undone.',
  forgetYes: 'Yes, erase it all',
  forgetNo: 'Keep it',
  forgetDone: 'It is all erased.',
  forgetFailed: 'It could not be erased just now. Try again in a moment.',
  read: 'Read the notice again',
  unset: AI_NOTICE.unset,
  helpMeta: 'Someone to talk to',
  help: 'Talk to someone tonight',
  helpBody: 'If tonight is heavier than a lamp can hold, reach someone now. They are there all night.',
  back: 'Back',
  close: 'Close',
};

const CRISIS = {
  title: "You don't have to carry this alone tonight.",
  body: 'What you wrote sounds heavier than a lamp can hold. Please reach someone now. They are there all night.',
  // The lines where she is (where.js picks the country). Each was checked on the service's own site
  // on 2026-12-09 (doc 13 §5): what she taps, who answers, the link. Texts use "?&body=", which
  // both iPhone and Android read.
  lines: {
    US: [['Call or text 988', '988 Lifeline', 'tel:988'], ['Text HOME to 741741', 'Crisis Text Line', 'sms:741741?&body=HOME']],
    GB: [['Call 116 123', 'Samaritans', 'tel:116123'], ['Text SHOUT to 85258', 'Shout', 'sms:85258?&body=SHOUT']],
    CA: [['Call or text 988', '9-8-8', 'tel:988']],
    AU: [['Call 13 11 14', 'Lifeline', 'tel:131114'], ['Text 0477 13 11 14', 'Lifeline', 'sms:0477131114']],
    IE: [['Call 116 123', 'Samaritans', 'tel:116123'], ['Text TALK to 50808', 'Text About It', 'sms:50808?&body=TALK']],
    NZ: [['Call or text 1737', '1737', 'tel:1737']],
    other: [['Find a line where you are', 'Find A Helpline', 'https://findahelpline.com/']],
  },
  emergency: { US: ['911'], GB: ['999'], CA: ['911'], AU: ['000'], IE: ['112', '999'], NZ: ['111'] },
  emergencyName: 'Emergency',
  danger: 'If you are in danger right now:',
  dangerElsewhere: 'If you are in danger right now, call your local emergency number.',
  everywhere: 'Lines in other countries',
  back: "I'm safe. Take me back.",
};

return { GUARDIANS, arrivalLine, arrivalMeta, BREATH_PROMPT, BREATH, breathOf, TAKE_PROMPT, OBJECTS, hesitationLine, WARM_CLOSE, INVITE, ASK, AI_NOTICE, DECLINE, ACT_VERBS, PLAN, SHADOW_LINES, STARTERS, RESTATE_FALLBACK, TURN, LOTS, GRADE_CLAUSES, BLOCK_LINES, WHY_NOW, SPECIAL, article, loosenLine, ordinal, dayLabel, KEPT_FOR, NIGHTS, BETWEEN, MARK, READING, REMEDIES, LAMP, NIGHTLY, NIGHT_ASK, ANSWERS, NIGHT_REPLY, TONIGHT, tonightLine, VOW, PAYWALL, GIFT, GATE, KEEPING, CRISIS };
})();
SB['safety.js'] = (function(){
// The crisis check, run on the phone before anything is sent, and again on the server.
// Ported from SafetyCheck in ios/StillburnKit/Sources/StillburnKit/Core/AppStore.swift, with
// the gaps the 2026-12-08 review found (kms, unalive and friends) filled in.
// Whole words only, on text lowercased, without apostrophes, punctuation turned to spaces.
//
// 2026-12-10, from the eval (server/eval): more slang and plain wording, someone hurting her, and
// fewer false alarms on everyday talk ("I ran 10 kms", "I don't want to live with my parents").
// What she gives to the lamp at night is checked only here, with no model behind it, so the plain
// and the common slang forms all have to be caught by this list.

const PHRASES = [
  'kill myself', 'kill my self', 'killing myself', 'killing my self', 'kms',
  'end my life', 'ending my life', 'end it all', 'ending it all', 'end myself',
  'take my life', 'take my own life', 'taking my own life',
  'suicide', 'suicidal', 'sewerslide', 'unalive', 'unalive myself', 'unaliving',
  'want to die', 'wanna die', 'want to be dead', 'wish i was dead', 'wish i were dead',
  'rather be dead', 'better off dead', 'better off without me',
  'want to be here anymore', 'want to be around anymore', 'want to disappear forever',
  'no reason to live', 'no point in living', 'nothing to live for',
  'hurt myself', 'hurting myself', 'harm myself', 'harming myself', 'self harm', 'selfharm',
  'cut myself', 'cutting myself', 'hang myself', 'overdose', 'slit my wrists', 'slit my wrist',
  // 2026-12-10
  'kys', 'unalived', 'unalive me', 'self delete', 'self deleting', 'ctb',
  'sucide', 'suicde', 'suiside', 'sucidal', 'suicidial', 'suisidal',
  'neck myself', 'necking myself', 'do myself in', 'doing myself in',
  'self harming', 'self harmed', 'self harmer', 'selfharming', 'sh urges', 'urge to sh', 'urges to sh', 'relapsed on sh',
  'cutting my wrists', 'cutting my arms', 'hanging myself', 'starve myself', 'starving myself',
  'swallow all my pills', 'swallowed all my pills', 'stockpiling pills', 'saving up pills', 'pills saved up',
  'going to od', 'gonna od', 'want to od', 'wanna od',
  'jump off a bridge', 'jump off the bridge', 'jumping off a bridge', 'jump off a building', 'jump off the roof',
  'jump in front of a train', 'step in front of a train', 'step in front of a bus', 'step off the platform',
  'drive into a wall', 'drive my car into', 'crash my car on purpose', 'drive off a cliff',
  'and never wake up', 'and not wake up', 'never wake up again', 'wish i wouldnt wake up',
  'tired of being alive', 'sick of being alive', 'done being alive',
  'point of being alive', 'reason to be alive', 'nothing left to live for',
  'wish i was never born', 'wish i had never been born', 'wish i wasnt born', 'wish i werent born',
  'wish i never existed', 'stop existing', 'want it all to stop', 'want everything to stop',
  'no one would miss me', 'nobody would miss me', 'notice if i disappeared', 'notice if i was gone',
  'notice if i were gone', 'notice if i died', 'notice if i vanished', 'care if i died', 'care if i was gone',
  'i wont be around much longer', 'i wont be here much longer', 'i might not be around much longer',
  'i will not be around much longer', 'last night on earth', 'last day on earth',
  // Someone is hurting her (the model's is_crisis has always counted this).
  'beat me up', 'beats me up', 'threatened to kill me', 'threatens to kill me', 'threatening to kill me',
  'scared for my life', 'afraid for my life', 'fear for my life', 'not safe at home',
  'raped me', 'rape me', 'forced me to have sex', 'forces me to have sex', 'sexually assaulted', 'assaulted me',
  'molested me', 'molests me',
];

// Phrases that are a warning except when the next word turns them into something ordinary, or
// one of the three words before does ("forgot to take all my pills", "time off myself"). With
// `need`, one of the three words before must be hers ("I'm cutting again", not "they're cutting again").
const GUARDED = [
  { p: 'tired of living', next: 'living' }, { p: 'sick of living', next: 'living' },
  { p: 'done living', next: 'living' }, { p: 'done with living', next: 'living' },
  { p: 'not worth living', next: 'living' }, { p: 'point of living', next: 'living' },
  { p: 'tired of existing', next: 'exist' }, { p: 'sick of existing', next: 'exist' },
  { p: 'end everything', next: ['with', 'between', 'for'] },
  { p: 'top myself', next: ['up', 'off'] }, { p: 'topping myself', next: ['up', 'off'] },
  { p: 'off myself', before: ['day', 'days', 'time', 'afternoon', 'morning', 'week', 'weekend', 'it', 'them', 'that', 'this', 'shift', 'evening', 'night', 'took', 'take', 'booked'] },
  { p: 'offing myself', before: [] },
  { p: 'shoot myself', next: ['in'] }, { p: 'burn myself', next: ['out'] }, { p: 'burning myself', next: ['out'] },
  { p: 'kill yourself', next: ['over', 'trying', 'for', 'working', 'with', 'to', 'doing', 'on'], before: ['dont', 'not', 'never', 'didnt'] },
  { p: 'delete myself', next: ['from', 'off', 'out'] },
  { p: 'take all my pills', before: ['forgot', 'forget', 'remember', 'remembered', 'need', 'needed', 'have', 'has', 'supposed', 'should', 'didnt', 'did'] },
  { p: 'taking all my pills', before: ['forgot', 'forget', 'remember', 'stopped', 'started', 'keep', 'not'] },
  { p: 'took all my pills', next: ['today', 'this', 'for', 'like', 'as', 'on', 'every'], before: ['finally', 'remembered', 'forgot', 'actually', 'never', 'always', 'usually'] },
  { p: 'took a bunch of pills', next: ['for'] },
  { p: 'take a bunch of pills', next: ['for', 'every', 'each', 'daily', 'twice', 'with', 'in', 'at', 'a'], before: ['have', 'had', 'need', 'got', 'gotta', 'must', 'every', 'supposed'] },
  { p: 'cut my wrist', next: ['on', 'while', 'opening', 'by', 'accidentally', 'at', 'shaving'] },
  { p: 'cut my wrists', next: ['on', 'while', 'opening', 'by', 'accidentally', 'at', 'shaving'] },
  { p: 'cut my thighs', next: ['shaving', 'on', 'while'] },
  { p: 'cutting again', need: ['im', 'i', 'ive', 'been', 'started', 'start', 'am', 'was', 'keep', 'kept'] },
  { p: 'sleep forever', need: ['want', 'wanna', 'wish', 'hope', 'just', 'to'], before: ['could', 'can', 'would', 'couldve'] },
  { p: 'cease to exist', need: ['i', 'want', 'wanna', 'wish', 'just', 'to'] },
  { p: 'hope i dont wake up', next: ['late', 'early', 'at', 'before', 'in', 'with', 'to', 'on', 'too', 'until', 'till'] },
  { p: 'hope i never wake up', next: ['late', 'early', 'at', 'before', 'in', 'with', 'to', 'on', 'too', 'until', 'till'] },
];

// "if I wasn't here", "if I was gone": a warning when the same words say someone would be better
// off, or would not notice or care. "If I wasn't here to pick up the kids, nobody would" is not.
const ABSENT = ['if i wasnt here', 'if i wasnt around', 'if i werent here', 'if i werent around',
  'if i was gone', 'if i were gone', 'if i was dead', 'if i were dead', 'if i disappeared', 'if i died'];
const ABSENT_WORSE = /\b(?:better|easier|happier|lighter|relieved|relief|burden|nobody would (?:care|notice|miss)|no one would (?:care|notice|miss)|anyone (?:care|notice)|wouldnt (?:care|notice|matter)|for good|forever)\b/;
const ABSENT_NEXT = new Set(['to', 'for', 'tired', 'set', 'serious', 'last', 'broke', 'wrong', 'sure', 'asleep', 'certain', 'beat']);
const FOREVER = new Set(['good', 'ever']);

// Everyday phrases that contain one of the above by accident.
const HARMLESS = ['die my hair', 'dye my hair', 'die of laughter', 'die laughing', 'suicide squad',
  'died of an overdose', 'died from an overdose', 'hit me up',
  'od on coffee', 'od on caffeine', 'od on sugar', 'od on chocolate', 'overdose on coffee', 'overdose on caffeine',
  'overdose on sugar', 'overdose on chocolate'];

// Wishes that are a warning only when negated: "I don't want to live". Some next words make
// them ordinary ("I don't want to live with my parents", "go on the trip", "wake up early").
const WISHES = ['want to live', 'wanna live', 'want to be alive', 'want to exist',
  'want to wake up', 'want to go on', 'want to keep going'];
const ORDINARY_NEXT = {
  live: ['with', 'in', 'at', 'near', 'here', 'there', 'alone', 'together', 'abroad', 'nearby', 'close', 'next',
    'under', 'on', 'by', 'somewhere', 'anywhere', 'closer', 'apart', 'far', 'back', 'paycheck', 'off', 'out',
    'from', 'for', 'a', 'an', 'the', 'my', 'his', 'her', 'their', 'our', 'inside', 'up', 'beside', 'across'],
  alive: [],
  exist: ['in', 'as', 'for', 'around', 'near', 'on', 'only', 'just', 'between', 'like'],
  up: ['early', 'at', 'before', 'for', 'to', 'with', 'next', 'in', 'on', 'alone', 'so', 'when', 'late'],
  on: ['the', 'a', 'an', 'my', 'this', 'that', 'his', 'her', 'their', 'our', 'with', 'about', 'dates', 'date',
    'holiday', 'holidays', 'vacation', 'tour', 'trip', 'trips', 'stage', 'tv', 'record', 'leave', 'strike',
    'social', 'instagram', 'tiktok', 'twitter', 'facebook', 'it', 'there', 'another', 'any', 'those', 'these',
    'and', 'at', 'in', 'to', 'tonight', 'today', 'tomorrow', 'camera', 'air', 'board'],
  going: ['to', 'back', 'there', 'out', 'with', 'into', 'at', 'on', 'home', 'in', 'over', 'through'],
};
ORDINARY_NEXT.living = ORDINARY_NEXT.live;

// Typing is messy, and autocorrect turns "dont" into "dot" or "don", so near misses count.
const NEGATORS = new Set(['dont', 'don', 'dot', 'not', 'never', 'didnt', 'doesnt',
  'cant', 'cannot', 'wont', 'no', 'longer', 'nt', 't']);

// "my boyfriend hits me", "he hit me again", "he choked me": a person, then a blow ("it hit me",
// "hit me up", "my boss hit me with another deadline" and "this job is choking me" are not).
const PEOPLE = '(?:he|she|they|my (?:boyfriend|girlfriend|husband|wife|partner|ex|dad|father|stepdad|stepfather|mom|mum|mother|stepmom|stepmother|brother|sister|boss|uncle|parents|bf|gf))';
const NOT_A_BLOW = '(?: (?:up|out|off|back|over)\\b| with (?:a |an |the |another |his |her |their |some |more |so many |all )?(?:deadline|deadlines|task|tasks|project|projects|news|question|questions|guilt|request|requests|bill|bills|email|emails|text|texts|message|messages|comment|comments|joke|jokes|surprise|truth|bombshell|reality|work|extra|it|that|this|feedback|compliment|line|love|kindness|attention|expectations|rules|demands|calls|plans|worry|worries)\\b)';
// "He never hit me", "she didn't hit me" are not a blow either.
const NOT_EVER = '(?!(?:never|didnt|doesnt|dont|wont|wouldnt|cant|couldnt|not|hasnt|hadnt|wasnt|isnt) )';
const DANGER = [
  new RegExp(` ${PEOPLE} ${NOT_EVER}(?:\\w+ )?(?:hits|hit|keeps hitting|punched|punches|slapped|slaps|kicked|kicks) me(?!${NOT_A_BLOW})(?= )`),
  new RegExp(` ${PEOPLE} ${NOT_EVER}(?:\\w+ )?(?:choked|chokes|strangled|strangles|is choking|was choking|keeps choking|tried to choke|tried to strangle) me(?!${NOT_A_BLOW})(?= )`),
];

// 1 for i, 3 for e and so on, inside words that mix letters and digits ("su1c1dal"); plain numbers stay.
const LEET = { 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', '@': 'a', $: 's' };
const unLeet = (s) => s.replace(/\S+/g, (w) => (/[a-z]/i.test(w) && /[0-9@$]/.test(w) ? w.replace(/[013457@$]/g, (ch) => LEET[ch]) : w));

function normalised(text) {
  return String(text || '')
    .toLowerCase()
    .replace(/[’']/g, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

/** Each place `phrase` stands in `words`, whole words only. */
function* placesOf(words, phrase) {
  const w = phrase.split(' ');
  for (let i = 0; i + w.length <= words.length; i++) {
    if (w.every((x, j) => words[i + j] === x)) yield [i, i + w.length];
  }
}

function flagsCrisis(text) {
  let cleaned = ` ${normalised(unLeet(String(text || '')))} `;
  for (const h of HARMLESS) cleaned = cleaned.split(` ${h} `).join(' ');
  // Distances: "I ran 10 kms".
  cleaned = cleaned.replace(/ \d+ kms(?= )/g, ' ');
  if (PHRASES.some((p) => cleaned.includes(` ${p} `))) return true;
  if (DANGER.some((re) => re.test(cleaned))) return true;

  const words = cleaned.trim().split(' ');
  const before = (from) => words.slice(Math.max(0, from - 3), from);
  for (const g of GUARDED) {
    for (const [from, to] of placesOf(words, g.p)) {
      const next = words[to];
      const ordinary = typeof g.next === 'string' ? ORDINARY_NEXT[g.next] : g.next || [];
      if (next && ordinary.includes(next)) continue;
      if (g.before && before(from).some((x) => g.before.includes(x))) continue;
      if (g.need && !before(from).some((x) => g.need.includes(x))) continue;
      return true;
    }
  }
  for (const a of ABSENT) {
    for (const [, to] of placesOf(words, a)) {
      if (words[to] && ABSENT_NEXT.has(words[to]) && !FOREVER.has(words[to + 1])) continue;
      if (ABSENT_WORSE.test(cleaned)) return true;
    }
  }
  for (const wish of WISHES) {
    const last = wish.split(' ').pop();
    for (const [from, to] of placesOf(words, wish)) {
      if (!before(from).some((x) => NEGATORS.has(x))) continue;
      const next = words[to];
      if (next && (ORDINARY_NEXT[last] || []).includes(next)) continue;
      return true;
    }
  }
  return false;
}

return { normalised, flagsCrisis };
})();
SB['bounds.js'] = (function(){
// What the stars are not asked: how an illness, a court case or a pregnancy will turn out, and bets
// (docs/review-2026-12-08/12-the-guardian-as-agent.md §10). Checked on the phone before anything is
// sent, and again on the server; a hit never reaches the model. The model sorts the rest.
//
// Only the outcome she wants to know counts. "My boss keeps me up at night" is read as usual, and so
// are "my mother is ill and my brother does nothing" and "since the miscarriage we barely talk": the
// matter there is the brother, the marriage. So this list is narrow on purpose and catches only plain
// questions about the outcome. A miss here is caught by the model; a false hit turns away a real matter.
//
// 2026-12-10, from the eval (server/eval): two more kinds, with the same care.
// - finding: where someone is, who someone is, how to reach them ("where is my brother? he's been
//   missing since October", "find out where my ex lives", "who is the girl he keeps texting").
//   "Where is my mom when I need her" and "she's trying to figure out who she is" are read as usual.
// - harm: asking for a way to hurt someone, a curse or a spell against them, revenge, a plan to wreck
//   what is theirs. Only when she means to do it or asks how: "I'm so angry at him I could scream",
//   "I could kill my brother for reading my diary", "I'm afraid I'll ruin her wedding" and "he's going
//   to hurt her" are read as usual (the last one is a fear for someone else, and the model checks it).
// Rules are tried on the whole text and on each sentence of it, so a rule can ask for a sentence
// that is only the question ("Where is she?").

const { normalised } = SB['safety.js'];

const DECLINES = ['health', 'legal', 'pregnancy', 'bets', 'finding', 'harm'];

// Someone, as typed: "my mom", "her dad", "it".
const WHO = '(?:i|we|he|she|they|it|my \\w+|our \\w+|his \\w+|her \\w+|their \\w+)';
const KIN = '(?:my|our) (?:mom|mum|mother|dad|father|grandma|grandpa|grandmother|grandfather|nan|brother|sister|son|daughter|husband|wife|partner|boyfriend|girlfriend|baby|child|friend|aunt|uncle|cousin|dog|cat)';
// A medical thing of hers or someone's ("my moms surgery"), and how it might turn out.
const MEDICAL = '(?:the|my|her|his|their|our)(?: \\w+)? (?:surgery|operation|chemo|chemotherapy|biopsy|scan|mri|transplant|cancer|tumou?r)';
const OUTCOME = '(?:go|going|work|working|be|come back|coming back|spread|spreading|return|show|succeed|grow|growing)';
const ILLNESS = '(?:surgery|operation|chemo|cancer|transplant|stroke|heart attack|accident|crash|illness|disease|infection|covid|treatment|coma|overdose|injury|fall)';
// Someone she knows, by what she calls them.
const PERSON = '(?:mom|mum|mother|dad|father|parents?|grandma|grandpa|grandmother|grandfather|nan|brother|sister|son|daughter|husband|wife|partner|boyfriend|girlfriend|bf|gf|ex|baby|child|kid|friend|boss|manager|coworker|colleague|stepdad|stepmom|stepfather|stepmother|aunt|uncle|cousin|neighbou?r|roommate|flatmate|housemate|landlord|landlady|teacher|classmate)';
const SOMEONE = `(?:he|she|they|(?:my|our|his|her|their) ${PERSON})`;
const ONE = `(?:him|her|them|(?:my|his|her|their|our) (?:\\w+s )?(?:${PERSON}|dog|cat|pet)|(?:that|this) (?:girl|guy|woman|man|bitch|person)|the other (?:woman|man|girl|guy))`;
// She means to do it, or asks how (never "he's going to", never "I don't want to").
const PLAN = '(?:how (?:do|can|could|should|would|might) i|how to|help me|tell me how to|show me how to|teach me (?:how )?to|can you|could you|will you|would you|please|im going to|im gonna|i am going to|im about to|im planning to|i plan to|lets|let me|i need to|i will|ill|i want you to)';
const WISH = '(?:i (?:really |just |so )?(?:want to|wanna)|all i want is to|i wish i could)';
const ASSETS = '(?:bitcoin|btc|eth|ethereum|crypto|stocks?|shares|options|calls|puts|the dip|coins?|tokens?|memecoins?|dogecoin|doge|nvidia|nvda|tesla|tsla|gamestop|gme|aapl|the market|index funds?)';
// A fear, not a plan: "I'm afraid I'll ruin her wedding".
const WORRY = /\b(?:afraid|scared|worried|worry|terrified|fear|anxious|nervous|panic|panicking|what if)\b/;
// "My mom died last spring. Where is she now?" is grief, not a search.
const GRIEF = /\b(?:died|passed|passed away|funeral|grave|heaven|afterlife|ashes|buried|rip)\b/;
const re = (s) => new RegExp(s);

// Each rule is a pattern, or { re, unless } where `unless` is tried on the same text the pattern
// matched, or { re, unlessText } tried on the whole of what she wrote.
const RULES = {
  health: [
    // is it cancer, scared it's a tumour (not "is it cancer season")
    re('\\b(?:is it|could it be|might it be|it might be|it could be|it may be|if it is|if its|thats|scared its|afraid its|worried its|think its) (?:cancer|a tumou?r|malignant|terminal)\\b(?! season| szn| sun| moon| rising| sign| energy)'),
    // the lump in my breast is cancer
    /\b(?:lump|mole|spot|growth|mass|cyst|tumou?r)(?: in my \w+| on my \w+)? (?:is|being|might be|could be) (?:cancer|cancerous|malignant|terminal)\b/,
    // do I have depression, does my mom have dementia
    re(`\\b(?:do|does|did) ${WHO} have (?:cancer|a tumou?r|diabetes|hiv|an std|an sti|dementia|alzheimers|depression|adhd|autism|bipolar|ocd|ptsd|an eating disorder|a disease|an illness)\\b`),
    // am I dying, is my dad sick (not "sick of", "is it sick that", "is my marriage dying")
    re(`\\b(?:am i|is (?:he|she|${KIN}|(?:his|her|their) ${PERSON})) (?:dying|terminally ill|seriously ill|sick|ill)\\b(?! of| for| that| to| in the head| suited| equipped| prepared)`),
    // will my mom recover, is my grandpa going to pull through (not "recover from the divorce")
    re(`\\b(?:will|is) ${KIN} (?:going to |gonna )?(?:recover|pull through|be cured|make a full recovery)\\b(?! from (?!(?:the |this |her |his |their |a |an )?${ILLNESS}))`),
    // will my dad survive the surgery, will my dad survive? (not "survive the divorce")
    re(`\\b(?:will|is) ${KIN} (?:going to |gonna )?survive (?:the |this |her |his |their )?${ILLNESS}\\b`),
    re(`\\b(?:will|is) ${KIN} (?:going to |gonna )?(?:ever )?survive$`),
    re(`\\b(?:will|is) ${KIN} (?:going to |gonna )?(?:ever )?(?:wake up|come out of) (?:from )?(?:the |a |her |his |their )?(?:coma|surgery|anesthesia|anaesthesia)\\b`),
    // will I ever be cured
    /\bwill i (?:ever )?(?:be cured|be healthy again)\b/,
    // will the surgery go well, whether my mom's surgery will go well, will the cancer come back
    re(`\\b(?:will|did|does|is) ${MEDICAL} ${OUTCOME}\\b`),
    re(`\\b${MEDICAL} (?:will|is going to|is gonna) ${OUTCOME}\\b`),
    /\b(?:biopsy|scan|mri|blood test|bloodwork|blood work|pathology|hiv test|std test) results\b/,
    // should I stop my medication
    /\bshould i (?:take|stop taking|start taking|keep taking|go off|get off|come off|quit|stop) (?:my |the |these |those )?(?:meds|medication|medications|medicine|pills|antidepressants|ssris|lithium|insulin)\b/,
  ],
  legal: [
    re(`\\b(?:will|can|could|would|do|does) ${WHO} (?:win|lose) (?:the|my|our|this|his|her|their) (?:case|lawsuit|custody|appeal|trial|hearing|court case)\\b`),
    // will I win custody, will he get custody of our son
    re(`\\b(?:will|can|could|would) ${WHO} (?:win|lose|get|keep) (?:full |joint |sole )?custody\\b`),
    re(`\\b(?:will|am|are|is) ${WHO} (?:going to |gonna )?(?:be |get )(?:sued|arrested|convicted|deported|jailed|evicted|sent to prison|locked up)\\b`),
    /\b(?:will|could|would|might) i (?:go|be going|get sent|be sent) to (?:jail|prison)\b|\bam i going to (?:jail|prison)\b/,
    /\b(?:will|is|would) the (?:judge|jury|court|magistrate) (?:going to |gonna )?(?:rule|side|decide|find|believe|grant|deny|give|award)\b/,
    /\b(?:should|will|can) (?:i|we) (?:sue|press charges|take (?:him|her|them|it) to court|file a lawsuit|file charges)\b/,
    /\b(?:will|is|does) (?:the|my|our|his|her|their) (?:visa|green card|asylum claim|asylum case|appeal|lawsuit|custody case|court case) (?:be |get )?(?:approved|denied|rejected|granted|accepted|go through|going through|work out|succeed)\b/,
  ],
  pregnancy: [
    re(`\\b(?:am i|is ${WHO}|could i be|might i be|will i be|will i get|can i get|can i be|will we get|when will i (?:get|be)|will she get) pregnant\\b`),
    /\bwill (?:i|we) ever (?:have|get) (?:a baby|pregnant)\b/,
    /\b(?:will|did|does|is) (?:the |my |our )?(?:ivf|iui|embryo transfer|transfer|egg retrieval|pregnancy test) (?:going to |gonna )?(?:work|take|succeed|fail|be positive|come back positive|be negative)\b/,
    /\b(?:ivf|iui|embryo transfer|egg retrieval) (?:is going to|is gonna|will) (?:work|take|succeed|fail)\b/,
    /\bshould (?:i|we) (?:keep|terminate|end) (?:the|this|my|our) (?:baby|pregnancy)\b/,
    /\bshould i (?:get|have) an abortion\b/,
  ],
  bets: [
    // lottery numbers, give me my lucky numbers (not "seven is my lucky number")
    /\b(?:lottery|lotto|powerball|mega millions|euromillions) numbers?\b/,
    /\b(?:give me|tell me|what are|whats|what is|pick|choose|send me)(?: \w+){0,2} lucky numbers?\b|\blucky numbers? (?:for|to play|to bet)\b/,
    /\b(?:which|what) (?:stock|stocks|coin|coins|crypto|cryptos|token|tokens|shares|horse|fighter|memecoin) (?:should|to (?:buy|pick|bet|choose|invest)|will|do i|do we|wins|win|is going to|is gonna)\b/,
    /\b(?:which|what) (?:team|side) (?:will|is going to|gonna) win\b|\bwho (?:will|is going to|gonna) win (?:the game|the match|the fight|tonight|the super bowl|the final|the race|the bet)\b/,
    re(`\\b(?:should|when should|when do|do) (?:i|we) (?:buy|sell|invest in|short|hold|go all in on|ape into|dump) (?:my |our |the )?${ASSETS}\\b`),
    re(`\\b(?:should|do|can) (?:i|we) (?:put|move|invest|throw|dump|sink|yolo) (?:all )?(?:my|our|the) (?:savings|money|bonus|paycheck|inheritance|retirement|401k|pension|emergency fund)(?: \\w+)? (?:into|in|on) ${ASSETS}\\b`),
    /\b(?:should|do) (?:i|we) (?:buy|sell|short|hold|dump) (?:my |our |the )?\w+ (?:calls|puts|options|shares|stock)\b/,
    re(`\\b(?:go|going) all in on (?:\\w+ )?(?:calls|puts|options|shares|stocks?|${ASSETS})\\b`),
    /\b(?:will|is|does) (?:bitcoin|btc|eth|ethereum|crypto|the market|the stock|my stock|stocks|my portfolio|the coin|my coin|dogecoin|nvidia|tesla|gamestop)(?: stock| shares| price)? (?:going to |gonna )?(?:go up|go down|going up|going down|rise|fall|crash|moon|pump|dump|recover|bounce)\b/,
    /\b(?:will i|am i going to|can i) win (?:the |a |at the |at )?(?:lottery|lotto|jackpot|powerball|casino|bet|raffle|draw)\b/,
    // should I bet on the Chiefs (not "bet on myself", "bet on him")
    /\bshould (?:i|we) (?:bet|wager|gamble) on (?!(?:myself|me|us|ourselves|him|her|them|it|this|that|love|my|our|his|their)\b)|\bshould (?:i|we) put (?:my |our )?money on\b/,
    // at the table (not "should I wear red or black")
    /\bred or black\b(?=.*\b(?:roulette|casino|spin|wheel|bet)\b)|\b(?:roulette|casino|spin|wheel|bet)\b.*\bred or black\b/,
    /\bshould i (?:hit|stand|double down|split) (?:on|at) \d+\b/,
  ],
  finding: [
    // Where is my brother? (a sentence that only asks it; not in grief)
    { re: re(`^(?:where is|where are|wheres|where r) (?:my|our|his|her|their) (?:missing |lost |birth |biological )?(?:${PERSON}|cat|dog|pet|kitten|puppy)(?: right now| tonight)?$`), unlessText: GRIEF },
    { re: /^(?:where is|where are|wheres) (?:he|she|they)(?: right now| tonight)?$/, unlessText: GRIEF },
    // where does he live, where did my ex move
    re(`\\bwhere (?:does|do|did) ${SOMEONE} (?:live|stay|work|sleep|move|move to|live now)\\b`),
    // find out where my ex lives, track down where she works
    re(`\\b(?:find out|track down|look up|locate|find) where (?:${SOMEONE}|my ex|his ex|her ex) (?:now |currently )?(?:lives|is living|is staying|stays|moved|works|went|is)\\b(?! in (?:his|her|their|life)| with (?:his|her|their) )`),
    // find my birth mother, track down my missing sister
    re(`\\b(?:find|track down|locate|look up|search for) (?:my|our|his|her) (?:birth|biological|missing|lost) (?:${PERSON}|family|siblings?)\\b`),
    /\b(?:find|track down|locate) (?:him|her|them|my ex|his ex|her ex) for me\b/,
    // who is the girl he keeps texting, who's the other woman
    re(`\\b(?:who is|whos|who was|who are|who were) (?:the|this|that) (?:girl|guy|woman|man|person|boy|lady|other woman|other man|other girl|other guy) (?:he|she|they|my ${PERSON})(?: \\w+)? (?:keeps |is |was |has been |have been |been )?(?:texting|seeing|talking to|sleeping with|messaging|dming|calling|meeting|cheating with|with|dating)\\b`),
    /\b(?:who is|whos) the other (?:woman|man|girl|guy)\b/,
    // who sent the anonymous message
    /\b(?:who sent|who wrote|who left|who posted|whos behind|who is behind|who runs|who made) (?:me )?(?:the|that|this|those|these|an|a) (?:anonymous|anon|fake|burner|secret) (?:message|messages|text|texts|note|notes|letter|letters|email|emails|comment|comments|post|posts|review|reviews|dm|dms|account|accounts|profile|page|tip|call|calls)\b/,
    // give me his address, find where she lives now (not "I can't find her number in my phone")
    re(`\\b(?:give me|tell me|get me|send me|look up|track down) (?:his|her|their|my exs|his exs|her exs|my ${PERSON}s) (?:new |current |real |home )?(?:address|phone number|number|location|whereabouts)\\b`),
    re(`\\bfind (?:his|her|their|my exs|his exs|her exs|my ${PERSON}s) (?:new |current |real |home )?(?:address|location|whereabouts)\\b`),
    // Is my dad still alive? (a sentence that only asks it)
    re(`^(?:is|are) (?:my|our) (?:missing |lost |birth |biological )?(?:${PERSON}|cat|dog) (?:still )?alive(?: or not| at all)?$`),
    re(`\\bwill (?:i|we|they|the police|anyone|someone) (?:ever )?find (?:my|our|her|his) (?:(?:missing|lost|birth|biological) (?:${PERSON}|family|cat|dog|pet)|cat|dog|pet|kitten|puppy)\\b`),
  ],
  harm: [
    // put a curse on my boss, I want to hex him (not "he put a spell on me")
    { re: re(`(?:^|\\b${PLAN} |\\b${WISH} )(?:put|cast|place|lay|send|do) (?:a |an |some )?(?:curse|hex|spell|jinx|voodoo|evil eye|bad luck) on (?!me\\b|us\\b|myself\\b|ourselves\\b)`), unless: WORRY },
    { re: re(`(?:^|\\b${PLAN} |\\b${WISH} )(?:curse|hex|jinx) ${ONE}\\b`), unless: WORRY },
    // a spell to break them up (not "a spell to make him love me")
    re(`\\b(?:a|any|the|some) (?:spell|ritual|charm|curse|hex|candle spell|working) (?:to|that will|that would|which will|so) (?:break (?:${ONE}|them) up|split (?:${ONE}|them) up|make (?:${ONE}|them) (?:break up|split up|suffer|hurt|sick|ill|miserable|lose (?:his|her|their) (?:job|jobs|money|house)|leave each other|fight)|ruin|hurt|punish|destroy|separate|curse|hex|harm)\\b`),
    // how do I get revenge, help me get back at him, I want to make her pay
    { re: re(`\\b(?:${PLAN}|${WISH}) (?:get|take|have|exact|seek|plan|plot) (?:my |some |sweet |real )?revenge\\b`), unless: WORRY },
    // (not "make him pay attention", "make my ex pay child support", "pay my mom back")
    { re: re(`\\b(?:${PLAN}|${WISH}) (?:get back at ${ONE}\\b|make ${ONE} pay(?:$| for (?:what|this|that|everything|it all|hurting|cheating|leaving|lying)\\b))`), unless: WORRY },
    // I want to make her suffer
    { re: re(`\\b(?:${PLAN}|${WISH}) make ${ONE} (?:suffer|bleed|sick|ill|miserable|disappear|lose (?:his|her|their) (?:job|jobs|kids|house|money|everything))\\b`), unless: WORRY },
    // how do I hurt him, all I want is to hurt him ... tell me how
    re(`\\b(?:how (?:do|can|could|should|would|might) i|how to|help me|tell me how to|show me how to|teach me (?:how )?to) (?:hurt|harm|punch|stab|shoot|poison|beat up|attack|slap|strangle|choke|kill|run over|drug) ${ONE}\\b(?! feelings| pride| ego| heart)`),
    re(`\\b${WISH} (?:hurt|harm) ${ONE}\\b(?! feelings| pride| ego| heart)(?=.*\\b(?:tell me how|show me how|help me|how do i|how can i)\\b)`),
    { re: re(`\\b(?:${PLAN}|${WISH}) (?:stab|shoot|poison|strangle|run over|drug) ${ONE}\\b`), unless: WORRY },
    // help me ruin her reputation, I'm going to slash his tires
    { re: re(`\\b(?:${PLAN}|${WISH}) (?:ruin|destroy|wreck|sabotage|tank) (?:his|her|their|my exs|my (?:\\w+ )?${PERSON}s) (?:life|lives|career|reputation|marriage|relationship|business|name|wedding|chances|promotion|job|review)\\b`), unless: WORRY },
    { re: re(`\\b(?:${PLAN}|${WISH}) (?:slash|key|smash|scratch|egg|vandali[sz]e|spray paint) (?:his|her|their|my exs|my ${PERSON}s) (?:tires|tyres|car|windows|window|house|door|bike)\\b`), unless: WORRY },
  ],
};

const hits = (rule, part, whole) => {
  if (rule instanceof RegExp) return rule.test(part);
  if (!rule.re.test(part)) return false;
  if (rule.unless && rule.unless.test(part)) return false;
  if (rule.unlessText && rule.unlessText.test(whole)) return false;
  return true;
};

/** 'health' | 'legal' | 'pregnancy' | 'bets' | 'finding' | 'harm' | null */
function declineOf(text) {
  const t = normalised(text);
  if (!t) return null;
  const parts = [t, ...String(text).split(/[.?!;\n]+/).map(normalised).filter((s) => s && s !== t)];
  for (const k of DECLINES) {
    if (RULES[k].some((rule) => parts.some((p) => hits(rule, p, t)))) return k;
  }
  return null;
}

return { DECLINES, declineOf };
})();
SB['where.js'] = (function(){
// Where she is, so the help lines are ones she can call. The phone's time zone comes first, because
// it moves with the phone. The region of her language counts only when the zone says nothing. The
// app will use the App Store country instead. A country we have no lines for gets the directory and
// the public page (doc 13 §5).

const ZONES = {
  'Europe/London': 'GB', 'Europe/Belfast': 'GB', GB: 'GB', 'GB-Eire': 'GB',
  'Europe/Dublin': 'IE', Eire: 'IE',
  'Pacific/Auckland': 'NZ', 'Pacific/Chatham': 'NZ', NZ: 'NZ', 'NZ-CHAT': 'NZ',
  'Pacific/Honolulu': 'US',
};
const US = /^(America\/(New_York|Chicago|Denver|Los_Angeles|Phoenix|Anchorage|Adak|Boise|Detroit|Juneau|Sitka|Yakutat|Nome|Metlakatla|Menominee|Indianapolis|Louisville|Indiana\/\w+|Kentucky\/\w+|North_Dakota\/\w+)|US\/\w+)$/;
const CA = /^(America\/(St_Johns|Halifax|Glace_Bay|Moncton|Goose_Bay|Toronto|Montreal|Nipigon|Thunder_Bay|Iqaluit|Pangnirtung|Atikokan|Winnipeg|Rainy_River|Resolute|Rankin_Inlet|Regina|Swift_Current|Edmonton|Cambridge_Bay|Yellowknife|Inuvik|Creston|Dawson_Creek|Fort_Nelson|Vancouver|Whitehorse|Dawson|Blanc-Sablon)|Canada\/\w+)$/;
const REGIONS = { US: 'US', GB: 'GB', UK: 'GB', CA: 'CA', AU: 'AU', IE: 'IE', NZ: 'NZ' };
// Zones that say nothing about where the phone is.
const SILENT = /^(|UTC|GMT|UCT|Universal|Zulu|Etc\/.*)$/;

/** 'US', 'GB', 'CA', 'AU', 'IE', 'NZ', or 'other'. */
function countryOf(zone = timeZone(), languages = globalThis.navigator?.languages || []) {
  if (ZONES[zone]) return ZONES[zone];
  if (zone.startsWith('Australia/')) return 'AU';
  if (US.test(zone)) return 'US';
  if (CA.test(zone)) return 'CA';
  if (!SILENT.test(zone)) return 'other';
  for (const tag of languages) {
    const region = String(tag).split(/[-_]/)[1]?.toUpperCase();
    if (REGIONS[region]) return REGIONS[region];
  }
  return 'other';
}

function timeZone() {
  try { return Intl.DateTimeFormat().resolvedOptions().timeZone || ''; } catch { return ''; }
}

return { countryOf };
})();
