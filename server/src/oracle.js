// The model's only two jobs. Everything else in the reading is fixed by the old rules
// (web/js/rules.js) or prewritten (web/js/copy.js). Every answer comes back in a fixed JSON shape
// and is checked field by field; anything that fails a check is replaced by the prewritten fallback,
// so a reading always arrives. docs/review-2026-12-08/12-the-guardian-as-agent.md §4 and §8.

import { BLOCK_NAMES, DOOR_NAMES, blockFor, chooseRemedy, parseDayKey, shadowOf, weekdayOf } from '../../web/js/rules.js';
import { RESTATE_FALLBACK } from '../../web/js/copy.js';
import { DECLINES } from '../../web/js/bounds.js';

// Logged with every call, so a change in the answers can be traced to a change in the prompt.
export const RESTATE_VERSION = 'restate-2026-12-09';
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
- avoids therapy words (anxiety, trauma, boundaries, self-care, toxic, valid, healing);
- English only.

If their words name no situation at all (for example "idk", "work sucks", one or two words), set need_more to true, leave line empty, and ask one short question with exactly three short answers they can tap (each at most five words). Ask only what you need to name it. Never ask twice: if they already answered a question, need_more must be false.

If they say lines were "not quite" it, find a different angle on the same facts.

The sorting (they never see it):
- decline: what the stars are not asked. "health": how an illness, a symptom, a test, a treatment or a body will turn out, theirs or anyone's (will I get better, is it cancer, should I stop my medication). "legal": how a lawsuit, a court case, custody, an arrest, a visa or an immigration case will turn out. "pregnancy": getting pregnant, fertility, a pregnancy and whether to keep it. "bets": picking or timing a stock, a coin, an investment, a lottery or a gamble. Otherwise "none". Only the outcome they want to know counts: "my boss keeps me up at night" is "none"; "my mother is ill and my brother does nothing" is "none", because the matter is the brother. When decline is not "none", leave line empty.
- route: "when" if they are weighing when to do something themselves and the day is not fixed yet. "between" if the matter is how it stands between them and one particular person (a partner, an ex, someone they like, a parent, a sibling, a friend): whether it can work, why they keep clashing, where it is going. Otherwise "knot". If both fit, "when".
- act, only when route is "when", otherwise null: "speak" (say it, ask for what is theirs, push back, report it), "leave" (quit, move out, break up, go away), "mend" (make up, reach out, meet, confess feelings), "finish" (end something, sit an exam, hand something in), "begin" (start, apply, launch, ask for something new).
- occasion: true if they have to walk into one particular event: an interview, a meeting, a review, a date, an exam, a hearing, a family dinner, seeing someone. occasion_in_days: how many days from today that event is (0 today, 1 tomorrow), worked out from today's date, up to 30; null if they did not say when, or there is no event.
- is_crisis: true if anything suggests they may harm themselves, are in danger, or are being hurt by someone.

Reply with JSON only:
{"line": string, "need_more": boolean, "probe": null or {"question": string, "options": [string, string, string]}, "decline": "none" | "health" | "legal" | "pregnancy" | "bets", "route": "knot" | "when" | "between", "act": null or "speak" | "leave" | "mend" | "finish" | "begin", "occasion": boolean, "occasion_in_days": null or integer, "is_crisis": boolean}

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

  const r = await llm.chatJSON({
    job: 'restate', version: RESTATE_VERSION, system: RESTATE_SYSTEM, user: lines.join('\n'),
    schema: RESTATE_SCHEMA, maxTokens: 600,
  });
  if (!r.ok) return { ...fallback, reason: r.reason };
  const d = r.data;
  if (d.is_crisis === true) return { crisis: true };
  if (DECLINES.includes(d.decline)) return { decline: d.decline, source: 'model' };

  const plan = planOf(d);
  const mayAsk = !probe && rejected.length === 0;
  if (d.need_more === true && mayAsk) {
    const q = checkProbe(d.probe);
    if (q) return { line: null, needMore: true, probe: q, crisis: false, ...plan, source: 'model' };
  }
  const line = checkLine(d.line, { min: 5, max: 30, banned: [BANNED_ALWAYS] });
  if (!line || rejected.includes(line)) return { ...fallback, ...plan, reason: 'checked' };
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
  });
  if (!r.ok) return { ...fallback, reason: r.reason };
  const d = r.data;
  if (d.is_crisis === true) return { crisis: true };

  const focus = checkFocus(d.focus);
  const sentence = checkLine(d.line, { min: 5, max: 32, banned: [BANNED_ALWAYS, BANNED_IN_READING, OTHERS_FUTURE] });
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

function checkProbe(p) {
  if (!p || typeof p !== 'object') return null;
  const question = tidy(p.question);
  if (!question || HAN.test(question) || wordCount(question) > 14 || !question.endsWith('?')) return null;
  if (!Array.isArray(p.options) || p.options.length !== 3) return null;
  const options = p.options.map(tidy);
  if (options.some((o) => !o || HAN.test(o) || wordCount(o) > 6 || BANNED_ALWAYS.test(o))) return null;
  return { question, options };
}
