// The old rules, shared by the web app and the server. Pure: no DOM, no network.
//
// Sources (see docs/review-2026-12-08/10-the-old-rules.md):
// - the 27 lunar mansions and the "three nines" day kinds: the Sukuyo sutra (T1299),
//   ported from ios/StillburnKit/Sources/StillburnKit/Core/Mansions.swift;
// - the lot: one of 64 hexagrams, cast by the plum-blossom rule (Meihua Yishu):
//   year branch + lunar month + lunar day (+ natal mansion), plus the matter's number;
// - the grade: the body/use relation of the two trigrams. None of the five is a bad lot.

export const MANSIONS = [
  'cluster', 'net', 'beak', 'three', 'well', 'ghost', 'willow', 'star', 'bow', 'wings', 'chariot',
  'horn', 'neck', 'root', 'chamber', 'heart', 'tail', 'basket', 'ladle', 'maiden', 'void', 'rooftop',
  'hall', 'wall', 'stride', 'tether', 'granary',
];

export const MANSION_STARS = [
  'the Pleiades', 'the Hyades, around Aldebaran', 'the head of Orion', "Orion's Belt", 'the feet of Gemini',
  'the Beehive, in Cancer', 'the head of Hydra', 'Alphard, the solitary star', 'the body of Hydra',
  'the Cup', 'the Crow', 'Spica', 'the hem of Virgo', 'the scales of Libra',
  'the brow of Scorpius', 'Antares, the red star of Scorpius', 'the tail of Scorpius',
  'the bow of Sagittarius', 'the Milk Dipper, in Sagittarius', 'the western stars of Aquarius',
  'Sadalsuud, in Aquarius', 'the shoulder of Aquarius', 'the Great Square of Pegasus',
  'the far side of the Great Square', 'Andromeda', 'the head of Aries', 'the back of Aries',
];

/** "The Basket" */
export function mansionName(i) {
  const k = MANSIONS[i];
  return 'The ' + k[0].toUpperCase() + k.slice(1);
}

/** The mansion of the first day of each lunar month, first month first. */
const MONTH_OPENS = ['hall', 'stride', 'granary', 'net', 'three', 'ghost', 'bow', 'horn', 'root', 'heart', 'ladle', 'void']
  .map((k) => MANSIONS.indexOf(k));

// ---------------------------------------------------------------- civil dates

const pad = (n) => String(n).padStart(2, '0');

/** The local civil date of a moment. The night runs until 4 am. */
export function civilOf(date = new Date(), boundaryHour = 4) {
  const t = new Date(date.getTime() - boundaryHour * 3600_000);
  return { y: t.getFullYear(), m: t.getMonth() + 1, d: t.getDate() };
}

export function addDays(c, n) {
  const t = new Date(Date.UTC(c.y, c.m - 1, c.d + n));
  return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate() };
}

export const dayKey = (c) => `${c.y}-${pad(c.m)}-${pad(c.d)}`;

export function parseDayKey(s) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(s || ''));
  if (!m) return null;
  const c = { y: +m[1], m: +m[2], d: +m[3] };
  const t = new Date(Date.UTC(c.y, c.m - 1, c.d));
  if (t.getUTCFullYear() !== c.y || t.getUTCMonth() + 1 !== c.m || t.getUTCDate() !== c.d) return null;
  return c;
}

export const daysBetween = (a, b) =>
  Math.round((Date.UTC(b.y, b.m - 1, b.d) - Date.UTC(a.y, a.m - 1, a.d)) / 86400_000);

/** 0 = Sunday. */
export const weekdayOf = (c) => new Date(Date.UTC(c.y, c.m - 1, c.d)).getUTCDay();

// ---------------------------------------------------------------- lunar calendar

const lunarFormat = new Intl.DateTimeFormat('en-u-ca-chinese', {
  timeZone: 'Asia/Shanghai', year: 'numeric', month: 'numeric', day: 'numeric',
});

/** The old lunar date of a civil date, read at noon in China. A leap month counts as the month it repeats. */
export function lunarOf(c) {
  const parts = lunarFormat.formatToParts(new Date(Date.UTC(c.y, c.m - 1, c.d, 4)));
  const get = (type) => parts.find((p) => p.type === type)?.value;
  const month = Math.min(12, Math.max(1, parseInt(get('month'), 10) || 1));
  const day = parseInt(get('day'), 10) || 1;
  const year = parseInt(get('relatedYear') ?? get('year'), 10);
  return { year, month, day };
}

export function mansionOf(c) {
  const l = lunarOf(c);
  return (MONTH_OPENS[l.month - 1] + l.day - 1) % 27;
}

/** 0 = rat ... 11 = pig, by the lunar year. Never shown; it only picks the guardian. */
export function branchOf(c) {
  return (((lunarOf(c).year - 4) % 12) + 12) % 12;
}

const GUARDIAN_BY_BRANCH = [
  'sahasrabhuja', 'akasagarbha', 'akasagarbha', 'manjushri', 'samantabhadra', 'samantabhadra',
  'mahasthamaprapta', 'vairocana', 'vairocana', 'acala', 'amitabha', 'amitabha',
];

export const GUARDIAN_KEYS = [...new Set(GUARDIAN_BY_BRANCH)];

/** Everything the birth date decides. The date itself never leaves the phone. */
export function chartOf(birth) {
  return { natal: mansionOf(birth), guardian: GUARDIAN_BY_BRANCH[branchOf(birth)] };
}

// ---------------------------------------------------------------- the three nines

export const steps = (natal, day) => (((day - natal) % 27) + 27) % 27;

const KIND_BY_REMAINDER = [null, 'bloom', 'ebb', 'ease', 'edge', 'ripen', 'breaking', 'friend', 'kin'];

/** What kind of night a mansion is for someone: Return, Bloom, Ebb ... */
export function kindOf(s) {
  if (s === 0) return 'origin';
  if (s === 9) return 'echo';
  if (s === 18) return 'seed';
  return KIND_BY_REMAINDER[s % 9];
}

export const KIND_NAMES = {
  origin: 'Return', bloom: 'Bloom', ebb: 'Ebb', ease: 'Ease', edge: 'Edge', ripen: 'Ripen',
  breaking: 'Break', friend: 'Friend', kin: 'Kin', echo: 'Echo', seed: 'Seed',
};

export const kindOfNight = (natal, c) => kindOf(steps(natal, mansionOf(c)));

// Weekday + mansion pairs from the sutra, Sunday first.
const SWEET_DEW = ['chariot', 'net', 'tail', 'willow', 'ghost', 'chamber', 'star'];
const DIAMOND_PEAK = ['tail', 'heart', 'wall', 'cluster', 'well', 'bow', 'neck'];
const RAKSHASA = ['granary', 'ghost', 'wings', 'three', 'root', 'stride', 'willow'];

/** 'sweetdew' | 'diamond' | 'still' | null */
export function specialNight(c) {
  const m = MANSIONS[mansionOf(c)];
  const w = weekdayOf(c);
  if (RAKSHASA[w] === m) return 'still';
  if (DIAMOND_PEAK[w] === m) return 'diamond';
  if (SWEET_DEW[w] === m) return 'sweetdew';
  return null;
}

/** On the nights of one's own star, of the seed, and on rakshasa nights the sutra says to start nothing. */
export function isStillNight(natal, c) {
  const k = kindOfNight(natal, c);
  return k === 'origin' || k === 'seed' || specialNight(c) === 'still';
}

// ---------------------------------------------------------------- the lot

// Early-heaven numbers. Lines run bottom to top; 1 is a whole line.
export const TRIGRAMS = {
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
export function gradeOf(body, use) {
  if (body === use) return 'even';
  if (GENERATES[use] === body) return 'helping';
  if (OVERCOMES[body] === use) return 'hand';
  if (GENERATES[body] === use) return 'drawn';
  return 'tight'; // OVERCOMES[use] === body
}

export const GRADES = {
  helping: 'A Helping Wind',
  even: 'Even Ground',
  hand: 'Your Hand on It',
  drawn: 'Light Drawn Off',
  tight: 'A Tight Knot',
};

/** The matter's number: words in the confirmed line, by twelve. */
export function matterNumber(line) {
  const words = String(line || '').trim().split(/\s+/).filter(Boolean).length;
  return words % 12 || 12;
}

/**
 * Cast the lot by the plum-blossom rule.
 * yearBranch 1..12 (rat = 1), lunar month 1..12, lunar day 1..30, natal 1..27 (the Cluster = 1).
 */
export function castLot({ yearBranch, lunarMonth, lunarDay, natal, matter }) {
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
export function lotFor({ sealed, natal, line }) {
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

export const DOORS = ['work', 'love', 'family', 'myself'];
export const DOOR_NAMES = { work: 'Work', love: 'Love', family: 'Family', myself: 'Myself' };

// cls: hand (someone in the way), self (a knot within), season (the time), tie (a bond)
export const SHADOWS = {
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

export function shadowOf(door, key) {
  return (SHADOWS[door] || []).find((s) => s.key === key) || null;
}

export const BLOCK_NAMES = {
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
export function blockFor(shadow, grade) {
  if (shadow.cls === 'hand' && grade === 'drawn') return 'drinker';
  return shadow.block;
}

// ---------------------------------------------------------------- remedies

export const REMEDY_KEYS = ['burn', 'seal', 'untie', 'lamp', 'sendoff', 'callback'];

/** What each of the four warm-up objects foreshadows. */
export const OBJECT_REMEDY = { lamp: 'lamp', key: 'seal', thread: 'untie', paper: 'burn' };

/**
 * Pick the remedy. On a still night only the lamp. Otherwise the object she took, if it
 * fits this matter (the foreshadowing pays off); then the model's pick by feeling; then the first.
 */
export function chooseRemedy({ candidates, object, pick, still }) {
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
export function loosenNight({ natal, sealed, cls }) {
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
export const ACT_NIGHTS = {
  speak: { best: ['breaking'], then: ['echo', 'bloom'], avoid: ['ebb'] },
  leave: { best: ['ease'], then: ['echo', 'friend'], avoid: ['ebb', 'edge', 'breaking'] },
  mend: { best: ['edge', 'friend', 'kin'], then: ['echo', 'bloom'], avoid: ['breaking'] },
  finish: { best: ['ripen'], then: ['echo', 'bloom', 'friend'], avoid: [] },
  begin: { best: ['echo', 'bloom'], then: ['ease', 'friend'], avoid: ['ebb'] },
};

/** Nights 2..7 of a lamp sealed on `sealed`, with their kind for her and whether they are still. */
export function lampNights({ natal, sealed }) {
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
export function whenToAct({ natal, sealed, act }) {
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
export function tonightOf({ natal, sealed, today, loosen, actDay = null, markDay = null }) {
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
export const GOOD_BETWEEN = ['bloom', 'ease', 'ripen', 'friend', 'kin'];

/** x: the kind their star is for her. y: the kind hers is for them. Six pairs in all. */
export function betweenOf(hers, theirs) {
  return { x: kindOf(steps(hers, theirs)), y: kindOf(steps(theirs, hers)) };
}

/** 'both' | 'toHer' | 'fromHer' | 'still' | 'old' | 'forming' */
export function currentOf({ x, y }) {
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
export function skeleton({ door, shadowKey, line, natal, sealed }) {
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
export function moonAge(date = new Date()) {
  const days = (date.getTime() - NEW_MOON_REF) / 86400_000;
  return ((days % SYNODIC) + SYNODIC) % SYNODIC;
}

export function moonPhase(date = new Date()) {
  const a = moonAge(date);
  const names = ['New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', 'Full moon',
    'Waning gibbous', 'Last quarter', 'Waning crescent'];
  return names[Math.floor(((a / SYNODIC) * 8 + 0.5)) % 8];
}

export const isFullMoon = (date = new Date()) => Math.abs(moonAge(date) - SYNODIC / 2) <= 1.0;

function thanksgiving(year) {
  const first = new Date(Date.UTC(year, 10, 1)).getUTCDay(); // Nov 1
  return 1 + ((4 - first + 7) % 7) + 21;
}

/** 'valentine' | 'gathering' | 'solstice' | null, by the civil date of the night. */
export function holidayOf(c) {
  if (c.m === 2 && c.d === 14) return 'valentine';
  if (c.m === 12 && (c.d === 24 || c.d === 25 || c.d === 31)) return 'gathering';
  if (c.m === 11 && c.d === thanksgiving(c.y)) return 'gathering';
  if (c.m === 12 && c.d === 21) return 'solstice';
  return null;
}

/** The door the guardian guesses, from the hour alone. */
export function guessDoor(date = new Date()) {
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
