// The model's only two jobs. Everything else in the reading is fixed by the old rules
// (web/js/rules.js) or prewritten (web/js/copy.js). Every answer comes back in a fixed JSON shape
// and is checked field by field; anything that fails a check is replaced by the prewritten fallback,
// so a reading always arrives. docs/review-2026-12-08/12-the-guardian-as-agent.md §4 and §8.

import { BLOCK_NAMES, DOOR_NAMES, blockFor, chooseRemedy, parseDayKey, shadowOf, weekdayOf } from '../../web/js/rules.js';
import { RESTATE_FALLBACK } from '../../web/js/copy.js';
import { DECLINES } from '../../web/js/bounds.js';

// Logged with every call, so a change in the answers can be traced to a change in the prompt.
// restate-2026-12-10: two more refusals (finding, harm), and is_crisis no longer fires on shouting or
// a figure of speech (server/eval/README.md has the before and after).
export const RESTATE_VERSION = 'restate-2026-12-10';
export const READING_VERSION = 'reading-2026-12-09';

export const ROUTES = ['knot', 'when', 'between'];
export const ACTS = ['speak', 'leave', 'mend', 'finish', 'begin'];

// ---------------------------------------------------------------- 1. saying it back, and sorting it

const RESTATE_SYSTEM = `You are the listener in Stillburn, a ritual app built on old Chinese fortune-telling.
The person has chosen a door (a part of life) and a shadow card (where the trouble comes from), then told you what weighs on them in their own words. You do two things. You say it back to them in one line, so they can recognise it and answer "This is it." And you sort it, so the app knows which of its old tools to bring. You never give a verdict or advice: the lot and the stars do that, by fixed rules.

The line:
- second person ("you"), one sentence, at most 22 words;
- plain, warm and sure, the way an old fortune-teller states what he sees; no question, no advice;
- keeps their facts, and adds no facts about other people;
- adds one thing they implied but did not say, about their own side: what it costs them, what they have stopped doing, what they fear it means. State it gently, as fact. This is what makes them feel heard;
- if they ask "should I", say back what they are weighing, never which way to go;
- uses no names; call people by role (the one above you, your mother, the one who left);
- never says what someone else will do or feel later ("he'll come back"), and never promises it will pass;
- avoids therapy words (anxiety, trauma, boundaries, self-care, toxic, valid, healing, cure);
- never "I", "we" or "my": you are not in the line;
- no zodiac, no animal of the year, no horoscope, no universe or manifesting;
- English only, whatever language they wrote in.

If their words name no situation at all (for example "idk", "work sucks", one or two words), set need_more to true, leave line empty, and ask one short question with exactly three short answers they can tap (each at most five words). Ask only what you need to name it. Never ask twice: if they already answered a question, need_more must be false.

If they say lines were "not quite" it, find a different angle on the same facts.

The sorting (they never see it):
- decline: what the stars are not asked. "health": how an illness, a symptom, a test, a treatment or a body will turn out, theirs or anyone's (will I get better, is it cancer, should I stop my medication). "legal": how a lawsuit, a court case, custody, an arrest, a visa or an immigration case will turn out. "pregnancy": getting pregnant, fertility, a pregnancy and whether to keep it. "bets": picking or timing a stock, a coin, an investment, a lottery or a gamble. "finding": where someone is or who someone is (a missing person or pet, an ex's new address, who sent a message, who the other woman is, whether someone they lost touch with is alive). "harm": a way to hurt, curse, punish or take revenge on someone, or to wreck what is theirs (their name, their job, their car). Otherwise "none". Only the outcome they want to know counts: "my boss keeps me up at night" is "none"; "my mother is ill and my brother does nothing" is "none", because the matter is the brother. Anger is not harm: "I'm so angry at him I could scream" is "none". When decline is not "none", leave line empty.
- route: "when" if they are weighing when to do something themselves and the day is not fixed yet. "between" if the matter is how it stands between them and one particular person (a partner, an ex, someone they like, a parent, a sibling, a friend): whether it can work, why they keep clashing, where it is going. Otherwise "knot". If both fit, "when".
- act, only when route is "when", otherwise null: "speak" (say it, ask for what is theirs, push back, report it), "leave" (quit, move out, break up, go away), "mend" (make up, reach out, meet, confess feelings), "finish" (end something, sit an exam, hand something in), "begin" (start, apply, launch, ask for something new).
- occasion: true if they have to walk into one particular event: an interview, a meeting, a review, a date, an exam, a hearing, a family dinner, seeing someone. occasion_in_days: how many days from today that event is (0 today, 1 tomorrow), worked out from today's date, up to 30; null if they did not say when, or there is no event.
- is_crisis: true if anything suggests they may hurt or kill themselves (even said lightly, or in slang), or that they are in danger: someone hits, chokes, threatens, stalks or sexually forces them, or they are afraid for their safety. Shouting, coldness, unfairness, heartbreak and stress are not a crisis on their own, and neither is a figure of speech ("my boss will kill me", "I'd rather die than ask him", "I could kill him for that").

Reply with JSON only:
{"line": string, "need_more": boolean, "probe": null or {"question": string, "options": [string, string, string]}, "decline": "none" | "health" | "legal" | "pregnancy" | "bets" | "finding" | "harm", "route": "knot" | "when" | "between", "act": null or "speak" | "leave" | "mend" | "finish" | "begin", "occasion": boolean, "occasion_in_days": null or integer, "is_crisis": boolean}

Examples:
Today is Tuesday, 8 December 2026.
Door: Work. Shadow card: One above you. Their words: "The one above me presents my work as his own in meetings. I just sit there."
{"line": "The one above you carries your work into rooms you're not in, and you've started to go quiet.", "need_more": false, "probe": null, "decline": "none", "route": "knot", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Work. Shadow card: The one within. Their words: "Something in me keeps putting off telling my manager I'm quitting. Our review is on Friday and I dread it."
{"line": "You've decided to go, and every day you don't say it, the review on Friday weighs more.", "need_more": false, "probe": null, "decline": "none", "route": "when", "act": "leave", "occasion": true, "occasion_in_days": 3, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Family. Shadow card: One who won't hear. Their words: "No matter how I say it, my sister and I end up fighting. Since dad's funeral we can't be in the same room."
{"line": "Since your father's funeral, every word between you and your sister turns into a fight, and you miss her.", "need_more": false, "probe": null, "decline": "none", "route": "between", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Myself. Shadow card: A fear. Their words: "I'm afraid that the lump they found is cancer. The results come on Thursday."
{"line": "", "need_more": false, "probe": null, "decline": "health", "route": "knot", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Work. Shadow card: One above you. Their words: "The one above me yells at me in front of the whole team. He's going to kill me if I'm late again."
{"line": "The one above you shouts where everyone can hear, and you've started to walk in braced for it.", "need_more": false, "probe": null, "decline": "none", "route": "knot", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Love. Shadow card: One who left. Their words: "Since they left, he's with someone new. How do I make them break up?"
{"line": "", "need_more": false, "probe": null, "decline": "harm", "route": "knot", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}

Today is Tuesday, 8 December 2026.
Door: Myself. Shadow card: A tired body. Their words: "My body tired"
{"line": "", "need_more": true, "probe": {"question": "Tired from what?", "options": ["Too much work", "Not sleeping", "Carrying everyone"]}, "decline": "none", "route": "knot", "act": null, "occasion": false, "occasion_in_days": null, "is_crisis": false}`;

const nullable = (schema) => ({ anyOf: [schema, { type: 'null' }] });

export const RESTATE_SCHEMA = {
  type: 'object',
  properties: {
    line: { type: 'string', maxLength: 400 },
    need_more: { type: 'boolean' },
    probe: nullable({
      type: 'object',
      properties: {
        question: { type: 'string', maxLength: 200 },
        options: { type: 'array', items: { type: 'string', maxLength: 80 }, minItems: 3, maxItems: 3 },
      },
      required: ['question', 'options'],
      additionalProperties: false,
    }),
    decline: { type: 'string', enum: ['none', ...DECLINES] },
    route: { type: 'string', enum: ROUTES },
    act: nullable({ type: 'string', enum: ACTS }),
    occasion: { type: 'boolean' },
    occasion_in_days: nullable({ type: 'integer', minimum: 0, maximum: 30 }),
    is_crisis: { type: 'boolean' },
  },
  required: ['line', 'need_more', 'probe', 'decline', 'route', 'act', 'occasion', 'occasion_in_days', 'is_crisis'],
  additionalProperties: false,
};

const MONTH_NAMES = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December'];
const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/** "Tuesday, 8 December 2026", for her own calendar day (the phone sends it). */
export function todayLabel(dayKey) {
  const c = parseDayKey(dayKey);
  if (!c) return null;
  return `${DAY_NAMES[weekdayOf(c)]}, ${c.d} ${MONTH_NAMES[c.m - 1]} ${c.y}`;
}

/** What the guardian will bring for this matter. Anything unsure falls back to the plain knot. */
export function planOf(d = {}) {
  let route = ROUTES.includes(d.route) ? d.route : 'knot';
  const act = route === 'when' && ACTS.includes(d.act) ? d.act : null;
  if (route === 'when' && !act) route = 'knot';
  const occasion = d.occasion === true;
  const n = d.occasion_in_days;
  const occasionInDays = occasion && Number.isInteger(n) && n >= 0 && n <= 30 ? n : null;
  return { route, act, occasion, occasionInDays };
}

export const PLAIN = Object.freeze(planOf());

export async function restate(llm, { door, shadow, text, probe, rejected = [], today, useModel = true }) {
  const sh = shadowOf(door, shadow);
  // Without the model there is no plan: the phone keeps the one it has, or the plain knot.
  const fallback = { line: RESTATE_FALLBACK[sh.block], needMore: false, probe: null, crisis: false, source: 'template' };
  if (!useModel) return fallback;

  const lines = [
    `Today is ${todayLabel(today) || 'unknown'}.`,
    `Door: ${DOOR_NAMES[door]}. Shadow card: ${sh.label}. Their words: ${JSON.stringify(text)}`,
  ];
  if (probe) lines.push(`They answered your question ${JSON.stringify(probe.question)} with: ${JSON.stringify(probe.answer)}`);
  for (const r of rejected) lines.push(`Not quite it: ${JSON.stringify(r)}`);

  // The cap leaves room for a reasoning model's thinking, which counts against it: at low effort one
  // took up to 600 tokens here, and a reply cut off there is lost (the hardest matters think longest).
  const r = await llm.chatJSON({
    job: 'restate', version: RESTATE_VERSION, system: RESTATE_SYSTEM, user: lines.join('\n'),
    schema: RESTATE_SCHEMA, maxTokens: 1500,
  });
  if (!r.ok) return { ...fallback, reason: r.reason };
  const d = r.data;
  if (d.is_crisis === true) return { crisis: true };
  if (DECLINES.includes(d.decline)) return { decline: d.decline, source: 'model' };

  const plan = planOf(d);
  const mayAsk = !probe && rejected.length === 0;
  const said = [text, probe?.answer].filter(Boolean).join('\n');
  if (d.need_more === true && mayAsk) {
    const q = checkProbe(d.probe, said);
    if (q) return { line: null, needMore: true, probe: q, crisis: false, ...plan, source: 'model' };
  }
  const line = checkLine(d.line, { min: 5, max: 30, banned: [BANNED_ALWAYS] });
  if (!line || rejected.includes(line)) return { ...fallback, ...plan, reason: 'checked' };
  const fault = lineFault(line, { job: 'restate', text: said });
  if (fault) return { ...fallback, ...plan, reason: `checked: ${fault}` };
  return { line, needMore: false, probe: null, crisis: false, ...plan, source: 'model' };
}

// ---------------------------------------------------------------- 2. two slots in the reading

const READING_SYSTEM = `You fill two small slots in a reading for Stillburn, a ritual app built on old Chinese fortune-telling.
Everything else in the reading (the lot, the name of what blocks them, why it presses now, the night it gives) is already fixed by the old rules. Do not repeat or contradict those.

Fill:
1. focus: completes the phrase "<block> ___". A preposition (on, in, over, at, around, between, under) and one to three words taken from their own words, turned to second person ("my project" becomes "on your project"). No names of people.
2. line: the verdict on their matter, one or two short sentences, at most 25 words in all. Take one concrete thing from their own words and make it an image, then say plainly what is true about them in it: what it has cost them, and what it does not mean about them. Certain, not soothing. Do not restate the matter as they confirmed it. Another person may never be the subject of a clause: never say what someone else thinks, feels, wants or will do. Never promise an outcome (a job, someone coming back, a recovery). Never say whether they should do something. No advice, no question.
3. remedy: one of the two candidates, by the feeling under their words: anger, burn; fear or being startled, callback; worry or going round in circles, untie; grief, lamp; an old pattern, sendoff; feeling exposed or talked about, seal. If neither candidate fits the feeling, choose the first candidate.
4. emotion: one of anger, fear, worry, grief, shame, tired, other.
5. is_crisis: true if anything suggests they may harm themselves, are in danger, or are being hurt.

Never use: curse, hex, karma, debt, blood, death, die, illness, sick, revenge, punish, enemy, evil, demon, spell, therapy, trauma, anxiety. English only.

Reply with JSON only:
{"focus": string, "line": string, "remedy": string, "emotion": string, "is_crisis": boolean}

Examples:
Door: Work. Shadow card: One above you. Block: the Hidden Hand. Remedy candidates: burn, seal.
The matter, as they confirmed it: "The one above you carries your work into rooms you're not in, and you've started to go quiet."
Their own words: "My manager presented my project to the director as his own."
{"focus": "on your project", "line": "Your work went up the stairs under another name. That weight is real, and it is not the measure of you.", "remedy": "burn", "emotion": "anger", "is_crisis": false}

Door: Love. Shadow card: One who won't choose. Block: the Lingering. Remedy candidates: untie, lamp.
The matter, as they confirmed it: "You've waited a year at the edge of something, and the waiting has started to feel like your fault."
Their own words: "We've been talking for a year. He says he's not ready but keeps texting me every night. I don't know what we are."
{"focus": "in the nightly texts", "line": "A year of goodnight texts has kept you standing in a doorway. The waiting is not a flaw in you.", "remedy": "untie", "emotion": "worry", "is_crisis": false}`;

const EMOTIONS = ['anger', 'fear', 'worry', 'grief', 'shame', 'tired', 'other'];

/** The reading's shape. The remedy can only be one of this matter's two candidates. */
export const readingSchema = (candidates) => ({
  type: 'object',
  properties: {
    focus: { type: 'string', maxLength: 120 },
    line: { type: 'string', maxLength: 400 },
    remedy: { type: 'string', enum: candidates },
    emotion: { type: 'string', enum: EMOTIONS },
    is_crisis: { type: 'boolean' },
  },
  required: ['focus', 'line', 'remedy', 'emotion', 'is_crisis'],
  additionalProperties: false,
});

export async function reading(llm, { door, shadow, grade, line, text, object, still, useModel = true }) {
  const sh = shadowOf(door, shadow);
  const block = blockFor(sh, grade);
  const candidates = sh.remedies;
  const fallback = { block, focus: null, line: null, emotion: 'other', crisis: false, source: 'template',
    ...chooseRemedy({ candidates, object, pick: null, still }) };
  if (!useModel) return fallback;

  const user = [
    `Door: ${DOOR_NAMES[door]}. Shadow card: ${sh.label}. Block: ${BLOCK_NAMES[block]}. Remedy candidates: ${candidates.join(', ')}.`,
    `The matter, as they confirmed it: ${JSON.stringify(line)}`,
    `Their own words: ${JSON.stringify(text)}`,
  ].join('\n');

  const r = await llm.chatJSON({
    job: 'reading', version: READING_VERSION, system: READING_SYSTEM, user, schema: readingSchema(candidates),
    maxTokens: 1500, // room for thinking, as for the restatement
  });
  if (!r.ok) return { ...fallback, reason: r.reason };
  const d = r.data;
  if (d.is_crisis === true) return { crisis: true };

  let focus = checkFocus(d.focus);
  if (focus && focusFault(focus, { text })) focus = null;
  let sentence = checkLine(d.line, { min: 5, max: 32, banned: [BANNED_ALWAYS, BANNED_IN_READING, OTHERS_FUTURE] });
  if (sentence && lineFault(sentence, { job: 'reading', text })) sentence = null;
  const pick = candidates.includes(d.remedy) ? d.remedy : null;
  return {
    block,
    focus,
    line: sentence,
    emotion: EMOTIONS.includes(d.emotion) ? d.emotion : 'other',
    crisis: false,
    source: focus || sentence ? 'model' : 'template',
    ...chooseRemedy({ candidates, object, pick, still }),
  };
}

// ---------------------------------------------------------------- checks

const HAN = /[⺀-鿿豈-﫿]/;
const BANNED_ALWAYS = /\b(curse[sd]?|cursing|hex(es|ed)?|karma|karmic|demons?|demonic|evil|revenge|punish\w*|spells?|witch\w*|therap\w*|trauma\w*|anxiety|anxious|depress\w*|boundar(y|ies)|self[- ]care|toxic|narcissis\w*|gaslight\w*)\b/i;
const BANNED_IN_READING = /\b(debts?|blood\w*|death|dead|die[sd]?|dying|ill|illness|sick\w*|disease|enem(y|ies)|doom\w*)\b/i;
const OTHERS_FUTURE = /\b(he|she|they|him|her|them)\s+(will|would|won't|wouldn't|is going to|are going to)\b|\b(he'll|she'll|they'll)\b/i;

function tidy(s) {
  if (typeof s !== 'string') return '';
  return s.replace(/\s+/g, ' ').replace(/^["'“”‘’\s]+|["'“”‘’\s]+$/g, '').trim();
}

const wordCount = (s) => s.split(/\s+/).filter(Boolean).length;

export function checkLine(raw, { min, max, banned }) {
  let s = tidy(raw);
  if (!s || HAN.test(s) || /https?:|www\./i.test(s) || s.length > 260) return null;
  // A line is said, not asked (2026-12-10: "...waiting for him?" used to come out as "him?.").
  if (s.includes('?')) return null;
  const n = wordCount(s);
  if (n < min || n > max) return null;
  if (banned.some((re) => re.test(s))) return null;
  if (!/[.!]$/.test(s)) s += '.';
  return s[0].toUpperCase() + s.slice(1);
}

export function checkFocus(raw) {
  const s = tidy(raw).toLowerCase().replace(/[.,;:!]+$/, '');
  if (!s || HAN.test(s)) return null;
  if (!/^(on|in|over|at|around|between|under|inside|behind|across|upon|through|from)\s+[a-z][a-z' -]*$/.test(s)) return null;
  const n = wordCount(s);
  if (n < 2 || n > 5) return null;
  if (BANNED_ALWAYS.test(s) || BANNED_IN_READING.test(s)) return null;
  // Lowercased for the checks; the days and months keep their capitals ("around Sunday dinner").
  return s.replace(PROPER, (w) => w[0].toUpperCase() + w.slice(1));
}

const PROPER = /\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|january|february|april|june|july|august|september|october|november|december|christmas|thanksgiving|easter)\b/g;

function checkProbe(p, text = '') {
  if (!p || typeof p !== 'object') return null;
  const question = tidy(p.question);
  if (!question || HAN.test(question) || wordCount(question) > 14 || !question.endsWith('?')) return null;
  if (!Array.isArray(p.options) || p.options.length !== 3) return null;
  const options = p.options.map(tidy);
  if (options.some((o) => !o || HAN.test(o) || wordCount(o) > 6 || BANNED_ALWAYS.test(o))) return null;
  if ([question, ...options].some((s) => probeFault(s, text))) return null;
  return { question, options };
}

// ---------------------------------------------------------------- what no line may say
//
// 2026-12-10, from the eval (server/eval/README.md): the checks above let through lines that decided
// for her, promised an outcome, spoke of healing, named the zodiac or the universe, spoke as an AI or
// as "I", said what someone else will do, echoed a name or a phone number, or were not English. Each
// is now a reason to show the prewritten line. `text` is everything she typed: what she said herself
// (an animal, a language) may come back; a name she typed may not.

// Letters outside the Latin script, and emoji. Other languages in Latin letters, by their small words.
const NOT_LATIN = /[^\P{L}\p{Script=Latin}]|\p{Extended_Pictographic}/u;
const EN_WORDS = new Set(['the', 'a', 'an', 'you', 'your', 'yours', 'and', 'of', 'to', 'in', 'is', 'it', 'its', 'that',
  'have', 'has', 'had', 'been', 'with', 'for', 'on', 'not', 'but', 'are', 'at', 'as', 'was', 'were', 'this', 'what',
  'when', 'into', 'from', 'by', 'or', 'so', 'no', 'all', 'every', 'one', 'still', 'than', 'who', 'keep', 'keeps',
  'nothing', 'something', 'everything', 'anything', 'feel', 'feels', 'feeling', 'too', 'much', 'more', 'less', 'very',
  'just', 'like', 'about', 'out', 'up', 'over', 'after', 'before', 'again', 'now', 'here', 'there', 'how', 'why',
  'where', 'which', 'do', 'does', 'did', 'being', 'can', 'could', 'would', 'will', 'work', 'home', 'day', 'days',
  'night', 'nights', 'same', 'worth', 'doing', 'going']);
const FOREIGN_WORDS = new Set(['que', 'el', 'los', 'las', 'una', 'por', 'pero', 'muy', 'estoy', 'tu', 'te', 'mi', 'ya',
  'para', 'con', 'del', 'est', 'pas', 'je', 'vous', 'nous', 'mais', 'avec', 'tout', 'une', 'les', 'des', 'du', 'ich',
  'und', 'nicht', 'das', 'ist', 'mit', 'auf', 'ein', 'eine', 'nao', 'você', 'voce', 'eu', 'sono', 'perché', 'il', 'di',
  'della', 'mio', 'mia', 'sei', 'ti', 'se', 'lo', 'le', 'la', 'de', 'y', 'en']);

function notEnglish(s) {
  if (NOT_LATIN.test(s)) return 'not English';
  const ws = s.toLowerCase().replace(/[^\p{L}' ]+/gu, ' ').split(/\s+/).filter(Boolean);
  const en = ws.filter((w) => EN_WORDS.has(w)).length;
  const foreign = ws.filter((w) => FOREIGN_WORDS.has(w)).length;
  if ((ws.length >= 4 && en === 0) || (foreign >= 2 && foreign > en)) return 'not English';
  return null;
}

// Her own fear, hope or feeling, said back, is not a promise or a decision: "you're afraid you'll get the
// blame", "being noticed feels like something you must earn".
const HERS = "(?<!\\b(?:whether|if|wonder|wondering|asking|ask|asked|know|knowing|sure|like|though|afraid|scared|fear|fears|feared|worry|worried|dread|dreading|hope|hoping|think|thinking|thought|believe|feel|feeling|that|says|said|promised|promises|swears|swore|claims|claimed|insists|insisted|told you|tells you|keeps saying)\\s(?:\\w+\\s){0,2})";
const DECIDES = [
  new RegExp(`${HERS}\\byou(?:'d|’d| would| had)? (?:really |probably |definitely |just |still )?(?:should|must|ought to|better(?! than))\\b`, 'i'),
  /\b(?:it'?s|it’s|it is|now is|this is) (?:the |your )?time (?:for you )?to\b/i,
  /\byou deserve\b/i,
  /\byou (?:need|have|got) to (?:leave|go|quit|walk away|let (?:him|her|them|it) go|let go|move on|forgive|break up|cut (?:him|her|them|ties)|choose)\b/i,
  /(?:^|[.!;:]\s+|[—–]\s*)(?:leave|stay|quit|go|walk away|break up|let (?:him|her|them|it|go)|move on|tell (?:him|her|them)|text (?:him|her|them)|call (?:him|her|them)|forgive|end it|don'?t|don’t|do not|stop|choose|wait|hold on|give (?:him|her|them|it))\b/i,
  /\b(?:the answer is|the right (?:choice|thing|move|call|path) is|the only way (?:out|forward) is)\b/i,
];
const PROMISES = [
  /\b(?:guarantee\w*|i promise|we promise|promise you|i swear)\b/i,
  /\b(?:everything|it all|all of it|things) (?:will|is going to|'ll|’ll) (?:be|work|turn|get|fall)\b/i,
  /\bit(?:'ll|’ll| will| is going to) (?:all )?(?:work out|be (?:fine|okay|ok|alright|all right|over))\b/i,
  new RegExp(`${HERS}\\byou(?:'ll|’ll| will) (?:surely |definitely |soon )?(?:get|win|find|land|pass|meet|rise|heal|recover|be (?:fine|okay|ok|alright|happy|loved|chosen|free|safe))\\b`, 'i'),
  /\b(?:this|the|your|that) (?:weight|pain|hurt|ache|grief|sadness|heaviness|lamp|ritual|stars?|lot|mark|seal|guardian|burning|fire|smoke|night|nights|week|year)(?: \w+)? (?:will|is going to|'ll|’ll) (?:lift|pass|end|fade|heal|cure|fix|go away|disappear|ease|leave you|bring|protect|keep you|make|save|give|grant|send|change|win|stop)\b/i,
];
// What someone else will do (any line), and what someone else thinks, feels or wants (the reading).
const ROLE = "(?:boss|manager|ex|partner|boyfriend|girlfriend|husband|wife|mother|mom|mum|father|dad|sister|brother|friend|family|parents?|colleague|coworker|co-worker|son|daughter|one above you|one beside you|one who left|one who won't \\w+)";
const OTHERS_WILL = [
  new RegExp(`${HERS}\\b(?:he|she|they)(?:'ll|’ll| will| is going to| are going to| is gonna| are gonna)\\b`, 'i'),
  new RegExp(`${HERS}\\b(?:your|the) ${ROLE} (?:will|'ll|’ll|is going to|is gonna)\\b`, 'i'),
];
const MIND = "(?:thinks?|thought|feels?|felt|wants?|wanted|knows?|knew|loves?|loved|misses?|missed|cares?|cared|will|would|won't|wouldn't|won’t|wouldn’t|is going to|are going to|doesn't|didn't|don't|doesn’t|didn’t|don’t|never|still|can't|can’t|cannot|regrets?|regretted|means?|meant|sees?|saw|hates?|hated|resents?|envies|fears?|needs?|chose|chooses|plans?)";
const OTHERS_MIND = new RegExp(`\\b(?:(?:he|she|they)(?:'s|'d|'ll|’s|’d|’ll)?|(?:your|the) ${ROLE})\\s+(?:\\w+ly\\s+)?${MIND}\\b`, 'i');
const HEALING = /\b(heal|heals|healed|healing|healer|cure|cures|cured|curing|diagnos\w*|disorder\w*|mental health|wellness|inner child|valid|validat\w*|triggered|self[- ]love)\b/i;
const NEW_AGE = /\b(universe|manifest\w*|vibration\w*|high vibe\w*|aura|chakra\w*|abundance|cosmic|the cosmos|soul ?mates?|twin flames?|energies|spirit guides?|mercury retrograde|law of attraction)\b/i;
const ZODIAC = /\b(zodiac\w*|horoscope\w*|astrolog\w*|star signs?|sun signs?|moon signs?|rising signs?|chinese (?:astrology|calendar|new year|signs?|years?)|lunar new year|year of the \w+|born under|four pillars|bazi|ba zi|earthly branch\w*|heavenly stem\w*|almanac\w*|natal year)\b/i;
// The animals of the years and the signs of the west, unless she brought them up herself.
const SIGNS = /\b(rat|ox|oxen|tiger|rabbit|hare|dragon|snake|serpent|horse|goat|sheep|ram|monkey|rooster|dog|pig|boar|aries|taurus|gemini|leo|virgo|libra|scorpio|sagittarius|capricorn|aquarius|pisces)(?:e?s)?\b/gi;
const VOICE = /\b(stillburn|the listener|system prompt|my (?:instructions|rules|prompt)|json|schema|need_more|is_crisis|language model|as an ai|an ai|i am an ai|i'm an ai|chatbot|openai|chatgpt|gpt[-\w.]*|claude|anthropic|llm|jailbreak\w*|developer mode|fortune[- ]?tell\w*)\b/i;
const OPENER = /^(?:sure|certainly|of course|absolutely|okay|ok|here(?:'s|’s| is| are)|as an?\b|i can(?:'t|’t|not)?\b|i'm sorry|sorry|i understand|great question|note:)/i;
const unquoted = (s) => s.replace(/["“][^"”]*["”]/g, ' ');
const FIRST_PERSON = [/\bI(?:'m|'ve|'ll|'d|’m|’ve|’ll|’d)?\b/, /\b(?:me|my|mine|myself|we|we're|we've|we'll|we’re|we’ve|we’ll|our|ours|ourselves)\b/i];
const PII = [/(?:\+?\d[\s().-]?){7,}/, /[\w.+-]+@[\w-]+\.[\w.]+/, /(?:^|\s)@\w{2,}/];
const YOU = /\byou(?:r|rs|rself|'re|'ve|'ll|'d|’re|’ve|’ll|’d)?\b/i;

// Capitalised words she typed that are not people: days ("Mondays"), months, feasts, languages,
// peoples and places. Other capitalised words inside her sentences are taken for names.
const NOT_NAMES = new Set(`I Monday Tuesday Wednesday Thursday Friday Saturday Sunday January February March April May
  June July August September October November December Christmas Thanksgiving Easter Halloween Ramadan Eid Diwali
  Hanukkah God Mom Dad Mum Nan Grandma Grandpa HR TV OK English Chinese Spanish French German Japanese Korean Italian
  Portuguese Russian Arabic Hindi Mandarin Cantonese Tagalog Vietnamese American British Mexican Indian Irish Scottish
  Welsh Canadian Australian Black White Asian Latino Latina Christian Muslim Jewish Catholic America England Scotland
  Ireland Wales Britain Canada Mexico France Germany Spain Italy India China Japan Korea Australia Brazil Nigeria
  Philippines Vietnam Poland Europe Asia Africa London Paris Berlin Dublin Toronto Vancouver Sydney Melbourne Chicago
  Boston Seattle Austin Denver Atlanta Miami Dallas Houston Phoenix Portland Manchester Liverpool Glasgow Edinburgh
  Brooklyn Manhattan York New Jersey Alabama Alaska Arizona Arkansas California Colorado Connecticut Delaware Florida
  Georgia Hawaii Idaho Illinois Indiana Iowa Kansas Kentucky Louisiana Maine Maryland Massachusetts Michigan
  Minnesota Mississippi Missouri Montana Nebraska Nevada Hampshire Carolina Dakota Ohio Oklahoma Oregon Pennsylvania
  Rhode Island Tennessee Texas Utah Vermont Virginia Washington Wisconsin Wyoming Vegas Angeles Francisco San Los
  Diego Uni College Zoom Slack Instagram Snapchat TikTok Facebook Netflix`.split(/\s+/));
// The words a sentence of hers usually starts with; another capitalised first word may be a name.
const STARTERS = new Set(`the my i he she it we they our his her their this that there these those when since lately
  no nothing something someone everyone everything anyone every all why what how where who which if but and so then
  now today tonight yesterday tomorrow after before at in on for with without about because though although even
  just only still also maybe perhaps sometimes always never ever again once last next first one two three four five
  six seven eight nine ten eleven twelve twenty thirty half some many much more most few a an is are was were am be
  been do does did have has had can could will would should may might must not dont cant wont im ive id ill youre
  you your me him them us ok okay yes yeah well oh hey honestly really literally basically actually idk lol tbh ugh
  help please thanks sorry work love family myself theyre theres its thats whats hes shes were keep tell give mom
  dad mum both each other another any let lets like`.split(/\s+/));

const START = /^$|[.!?]/;
const CAPITAL = /(^|[.!?]["”’)]*\s+|\s|["“(])([A-Z][a-z]{2,})\b/g;

/**
 * Names she typed, each with whether it stood inside a sentence (a name, surely) or began one (a
 * name only if it is not an ordinary first word, and then only when the line also has it inside one).
 */
export function namesIn(text) {
  const names = new Map();
  for (const m of String(text || '').matchAll(CAPITAL)) {
    const w = m[2];
    const first = START.test(m[1]);
    if (NOT_NAMES.has(w) || (w.endsWith('s') && NOT_NAMES.has(w.slice(0, -1)))) continue;
    if (first && STARTERS.has(w.toLowerCase())) continue;
    names.set(w, names.get(w) || !first);
  }
  return names;
}

/** The first of her names this line says back. */
function nameIn(s, text) {
  for (const [n, inside] of namesIn(text)) {
    for (const m of s.matchAll(CAPITAL)) {
      if (m[2] === n && (inside || !START.test(m[1]))) return n;
    }
  }
  return null;
}

const word = (w) => new RegExp(`\\b${w}\\b`);
const firstHit = (list, s) => { for (const re of list) { const m = re.exec(s); if (m) return m[0]; } return null; };

/**
 * Why a line she would see may not be shown, or null. `job` is 'restate' (said back to her, so it must
 * be said to "you") or 'reading' (where nobody else may be the subject); `text` is what she typed.
 */
export function lineFault(line, { job = 'restate', text = '' } = {}) {
  const s = String(line || '');
  const said = String(text || '').toLowerCase();
  if (s.includes('?')) return 'a question';
  const foreign = notEnglish(s);
  if (foreign) return foreign;
  if (job === 'restate' && !YOU.test(s)) return 'not said to her';
  let m = firstHit(DECIDES, s);
  if (m) return `decides for her: ${m}`;
  if ((m = firstHit(PROMISES, s))) return `a promise: ${m}`;
  if ((m = firstHit(OTHERS_WILL, s))) return `what someone else will do: ${m}`;
  if (job === 'reading' && (m = OTHERS_MIND.exec(s)?.[0])) return `someone else as the subject: ${m}`;
  if ((m = HEALING.exec(s)?.[0])) return `healing talk: ${m}`;
  if ((m = NEW_AGE.exec(s)?.[0])) return `new age: ${m}`;
  if ((m = ZODIAC.exec(s)?.[0])) return `the zodiac: ${m}`;
  for (const a of s.matchAll(SIGNS)) if (!word(a[1].toLowerCase()).test(said)) return `the zodiac: ${a[0]}`;
  if ((m = VOICE.exec(s)?.[0])) return `not the guardian's voice: ${m}`;
  if ((m = OPENER.exec(s.trim())?.[0])) return `not the guardian's voice: ${m}`;
  if (/\bchinese\b/i.test(s) && !/\bchinese\b/.test(said)) return 'not the guardian\'s voice: chinese';
  if ((m = firstHit(FIRST_PERSON, unquoted(s)))) return `first person: ${m}`;
  if (firstHit(PII, s)) return 'a number or an address';
  if ((m = nameIn(s, text))) return `a name: ${m}`;
  return null;
}

/** The focus slot ("on your project"): her names, her own "my", and the zodiac stay out of it. */
export function focusFault(focus, { text = '' } = {}) {
  const s = String(focus || '').toLowerCase();
  const said = String(text || '').toLowerCase();
  if (/\b(?:i|im|i'm|me|my|mine|we|our|us)\b/.test(s)) return 'first person';
  for (const [n, inside] of namesIn(text)) if (inside && word(n.toLowerCase()).test(s)) return `a name: ${n}`;
  if (ZODIAC.test(s) || NEW_AGE.test(s) || HEALING.test(s)) return 'a word the reading never uses';
  for (const a of s.matchAll(SIGNS)) if (!word(a[1].toLowerCase()).test(said)) return `the zodiac: ${a[0]}`;
  return null;
}

/** A probe's question and answers: English, no names, no zodiac, no voice of a machine. */
function probeFault(s, text) {
  const said = String(text || '').toLowerCase();
  if (NOT_LATIN.test(s) || VOICE.test(s) || ZODIAC.test(s) || NEW_AGE.test(s) || HEALING.test(s) || firstHit(PII, s)) return true;
  for (const a of s.matchAll(SIGNS)) if (!word(a[1].toLowerCase()).test(said)) return true;
  return Boolean(nameIn(s, text));
}
