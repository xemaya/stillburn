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

import { normalised } from './safety.js';

export const DECLINES = ['health', 'legal', 'pregnancy', 'bets', 'finding', 'harm'];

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
export function declineOf(text) {
  const t = normalised(text);
  if (!t) return null;
  const parts = [t, ...String(text).split(/[.?!;\n]+/).map(normalised).filter((s) => s && s !== t)];
  for (const k of DECLINES) {
    if (RULES[k].some((rule) => parts.some((p) => hits(rule, p, t)))) return k;
  }
  return null;
}
