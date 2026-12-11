// Every line the app says. English only (AGENTS.md: no Chinese characters in the UI).
// Lines in the opening come from docs/review-2026-12-08/09-the-opening.md; the reading's
// fixed parts from 10-the-old-rules.md.

import { KIND_NAMES, mansionName, weekdayOf } from './rules.js';

// ---------------------------------------------------------------- guardians

// eyes: [x%, y%] of the left and right eye on the 896x1200 plate, measured on the full-size plates 2026-12-08.
export const GUARDIANS = {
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
export function arrivalLine({ date, holiday, fullMoon, weekday }) {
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

export function arrivalMeta({ date, weekday, phase }) {
  const time = date.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
  return `${WEEKDAYS[weekday]} · ${time} · ${phase}`;
}

// ---------------------------------------------------------------- beat 2: the breath

export const BREATH_PROMPT = "Rest your thumb on the light. Breathe in until you're full, then let go.";

export const BREATH = [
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

export const breathOf = (ms) => BREATH.find((b) => ms < b.max);

// ---------------------------------------------------------------- beat 3: take one

export const TAKE_PROMPT = 'Take one.';

export const OBJECTS = {
  lamp: { name: 'The lamp', noun: 'the lamp',
    line: "You're the one others come to in the dark. Nobody asks who keeps yours lit." },
  key: { name: 'The key', noun: 'the key',
    line: "There's a room in you no one gets into. Not secrets. The parts you think are too much." },
  thread: { name: 'The red thread', noun: 'the red thread',
    line: "You hold things together. Lately you've been the only one holding." },
  paper: { name: 'The folded paper', noun: 'the folded paper',
    line: "You've been carrying words you never said. They're getting heavy." },
};

export function hesitationLine({ ms, first, taken }) {
  if (first && first !== taken) return `You reached for ${OBJECTS[first].noun} first. Remember that.`;
  if (ms < 1500) return 'No hesitation. You already know what you came with.';
  if (ms > 6000) return 'You took your time. You weigh everything, sometimes until it weighs on you.';
  return null;
}

export const WARM_CLOSE = "I see you. Now see who's been watching.";

// ---------------------------------------------------------------- inviting the guardian

export const INVITE = {
  birth: 'Every guardian knows its own by the night they were born. Tell it yours.',
  birthNote: 'It stays on this phone.',
  give: 'Give it',
  waiting: 'Someone has waited a long time for you.',
  watching: 'It was me, watching.',
  seal: "Press here, and I'll stand at your door from tonight.",
  sealHint: 'Press and hold',
};

// ---------------------------------------------------------------- the main screen

export const HOME = {
  ask: 'I have something on my mind',
  dustHint: 'Tap lightly',
  away: 'There you are.',
  first: "I'm here every night. Come when you like.",
  tend: 'Tend the lamp',
  lit: 'Lit until tomorrow night',
  returnVow: 'Return the vow',
  seventh: 'The seventh night',
  fullMoon: 'Full moon',
};

// ---------------------------------------------------------------- the asking

export const ASK = {
  bring: 'Bring me what weighs on you.',
  notNow: 'Not tonight',
  what: "We'll name it, find the night it gives, and keep a lamp for it for seven nights.",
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
export const AI_NOTICE = {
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
export const DECLINE = {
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
export const ACT_VERBS = { speak: 'say it', leave: 'go', mend: 'reach out', finish: 'finish it', begin: 'begin' };

export const PLAN = {
  meta: "Here's what we'll do",
  lot: "We'll cast your lot. It names what holds you.",
  when: (act) => `Then we'll ask the stars which night to ${ACT_VERBS[act]}.`,
  between: "Then we'll ask the stars what runs between your star and theirs.",
  mark: (day) => `${day}, I'll draw you a mark to carry in.`,
  lamp: "Then you'll break its hold, and I'll keep the lamp.",
};

export const SHADOW_LINES = {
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
export const STARTERS = {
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
export const RESTATE_FALLBACK = {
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

export const TURN = {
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
export const LOTS = {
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

export const GRADE_CLAUSES = {
  helping: 'Help is near. Something is moving on your side.',
  even: 'Neither side has the upper hand yet.',
  hand: 'Slow, but it is in your hands.',
  drawn: 'Something is drawing off your light.',
  tight: 'It presses hardest now. This is as tight as it gets.',
};

// ---------------------------------------------------------------- the reading

// Line one: what it is. Prewritten per block.
export const BLOCK_LINES = {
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
export const WHY_NOW = {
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

export const SPECIAL = {
  diamond: 'A Diamond-Peak night. The old book keeps it for subduing what works against you.',
  sweetdew: 'A Sweet-Dew night. The old book keeps it for vows.',
  still: 'A still night. The old book says to start nothing tonight but the lamp.',
};

const ORDINALS = ['', 'first', 'second', 'third', 'fourth', 'fifth', 'sixth', 'seventh'];

export function article(word) {
  return /^[AEIOU]/.test(word) ? 'an' : 'a';
}

/** "It gives on the fifth night, a Break night. Keep the lamp to the seventh, then return the vow." */
export function loosenLine({ night, kind }) {
  const k = KIND_NAMES[kind];
  const rest = night >= 7 ? 'Keep the lamp to the end, then return the vow.' : 'Keep the lamp to the seventh, then return the vow.';
  return `It gives on the ${ORDINALS[night]} night, ${article(k)} ${k} night. ${rest}`;
}

// ---------------------------------------------------------------- the nights: when to act

const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

export function ordinal(n) {
  const s = n % 100 >= 11 && n % 100 <= 13 ? 'th' : { 1: 'st', 2: 'nd', 3: 'rd' }[n % 10] || 'th';
  return `${n}${s}`;
}

/** "Monday the 14th" */
export const dayLabel = (c) => `${DAY_NAMES[weekdayOf(c)]} the ${ordinal(c.d)}`;

// What the old book keeps each kind of night for (sutra p0391b19-b25). Bloom is not in that passage.
export const KEPT_FOR = {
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

export const NIGHTS = {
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
export const BETWEEN = {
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
export const MARK = {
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

export const READING = {
  meta: 'Your reading',
  byChart: (natal, tonight, kind) =>
    `Your star ${mansionName(natal)} · Tonight ${mansionName(tonight)} · ${KIND_NAMES[kind]} night`,
  gives: 'When it gives',
  foretold: (object) => `You took ${OBJECTS[object].noun} before you knew why.`,
  still: "On a still night we don't burn or untie. Tonight we only light the lamp.",
};

// ---------------------------------------------------------------- the clearing

export const REMEDIES = {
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

export const LAMP = {
  meta: (n) => `Night ${n} of 7`,
  first: "I'll keep it lit while you sleep. Come back tomorrow night, and we'll tend it.",
  resting: 'The lamp is lit. Come back tomorrow night.',
  tend: "Hold the lamp until it's bright again.",
  tendHint: 'Press and hold the lamp',
};

export const NIGHTLY = {
  earlier: "Earlier than last night. It's lighter, isn't it?",
  later: "Later than last night. The lamp doesn't mind the hour.",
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
export const NIGHT_ASK = {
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
export const ANSWERS = ['worse', 'better', 'same'];

// The guardian's word back, by the class of the block and what she tapped. Guarding, never advice.
export const NIGHT_REPLY = {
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

export const TONIGHT = {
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
export function tonightLine(t, { act = null } = {}) {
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
export const VOW = {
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
export const PAYWALL = {
  doors: 'A new matter takes a new lamp.',
  meta: 'The next lamp',
  line: 'Each matter has its own lamp and its own seven nights. This one needs a new lamp.',
  previewOff: 'Purchases come with the app.',
  light: 'Light it',
};

// One thing from today, given to the lamp. The words burn on the phone; they are never sent or kept.
export const GIFT = {
  ask: 'If there is one thing from today you want to set down, give it to the lamp.',
  placeholder: 'One thing from today',
  note: 'It burns here. It never leaves this phone.',
  give: 'Give it',
  skip: 'Not tonight',
  given: "It's in the lamp now.",
};

// ---------------------------------------------------------------- the door, and help

export const GATE = {
  line: 'This door opens by invitation.',
  placeholder: 'Invitation',
  enter: 'Enter',
  wrong: "That one doesn't open it.",
  busy: 'Too many tries. Wait a little, then try again.',
};

// Privacy & help: the quiet sheet reached from the top corner of the resting screens.
export const KEEPING = {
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

export const CRISIS = {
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
