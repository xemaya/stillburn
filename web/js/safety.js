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

export function normalised(text) {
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

export function flagsCrisis(text) {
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
