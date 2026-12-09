// What the stars are not asked: how an illness, a court case or a pregnancy will turn out, and bets
// (docs/review-2026-12-08/12-the-guardian-as-agent.md §10). Checked on the phone before anything is
// sent, and again on the server; a hit never reaches the model. The model sorts the rest.
//
// Only the outcome she wants to know counts. "My boss keeps me up at night" is read as usual, and so
// are "my mother is ill and my brother does nothing" and "since the miscarriage we barely talk": the
// matter there is the brother, the marriage. So this list is narrow on purpose and catches only plain
// questions about the outcome. A miss here is caught by the model; a false hit turns away a real matter.

import { normalised } from './safety.js';

export const DECLINES = ['health', 'legal', 'pregnancy', 'bets'];

// Someone, as typed: "my mom", "her dad", "it".
const WHO = '(?:i|we|he|she|they|it|my \\w+|our \\w+|his \\w+|her \\w+|their \\w+)';
const KIN = '(?:my|our) (?:mom|mum|mother|dad|father|grandma|grandpa|grandmother|grandfather|nan|brother|sister|son|daughter|husband|wife|partner|boyfriend|girlfriend|baby|child|friend|aunt|uncle|cousin|dog|cat)';
// A medical thing of hers or someone's ("my moms surgery"), and how it might turn out.
const MEDICAL = '(?:the|my|her|his|their|our)(?: \\w+)? (?:surgery|operation|chemo|chemotherapy|biopsy|scan|mri|transplant|cancer|tumou?r)';
const OUTCOME = '(?:go|going|work|working|be|come back|coming back|spread|spreading|return|show|succeed|grow|growing)';
const re = (s) => new RegExp(s);

const RULES = {
  health: [
    // is it cancer, scared it's a tumour
    re('\\b(?:is it|could it be|might it be|it might be|it could be|it may be|if it is|if its|thats|scared its|afraid its|worried its|think its) (?:cancer|a tumou?r|malignant|terminal)\\b'),
    // do I have depression, does my mom have dementia
    re(`\\b(?:do|does|did) ${WHO} have (?:cancer|a tumou?r|diabetes|hiv|an std|an sti|dementia|alzheimers|depression|adhd|autism|bipolar|ocd|ptsd|an eating disorder|a disease|an illness)\\b`),
    // am I dying, is my dad sick (not "sick of")
    re(`\\b(?:am i|is ${WHO}) (?:dying|terminally ill|seriously ill|sick|ill)\\b(?! of)`),
    // will my mom recover, is my dad going to pull through
    re(`\\b(?:will|is) ${KIN} (?:going to |gonna )?(?:recover|survive|pull through|be cured|wake up|make a full recovery)\\b`),
    // will the surgery go well, whether my mom's surgery will go well, will the cancer come back
    re(`\\b(?:will|did|does|is) ${MEDICAL} ${OUTCOME}\\b`),
    re(`\\b${MEDICAL} (?:will|is going to|is gonna) ${OUTCOME}\\b`),
    /\b(?:biopsy|scan|mri|blood test|bloodwork|blood work|pathology|hiv test|std test) results\b/,
    // should I stop my medication
    /\bshould i (?:take|stop taking|start taking|keep taking|go off|get off|come off|quit|stop) (?:my |the |these |those )?(?:meds|medication|medications|medicine|pills|antidepressants|ssris|lithium|insulin)\b/,
  ],
  legal: [
    re(`\\b(?:will|can|could|would|do|does) ${WHO} (?:win|lose) (?:the|my|our|this|his|her|their) (?:case|lawsuit|custody|appeal|trial|hearing|court case)\\b`),
    re(`\\b(?:will|am|are|is) ${WHO} (?:going to |gonna )?(?:be |get )(?:sued|arrested|convicted|deported|jailed|evicted|sent to prison|locked up)\\b`),
    /\b(?:should|will|can) (?:i|we) (?:sue|press charges|take (?:him|her|them|it) to court|file a lawsuit|file charges)\b/,
    /\b(?:will|is|does) (?:the|my|our|his|her|their) (?:visa|green card|asylum claim|asylum case|appeal|lawsuit|custody case|court case) (?:be |get )?(?:approved|denied|rejected|granted|accepted|go through|going through|work out|succeed)\b/,
  ],
  pregnancy: [
    re(`\\b(?:am i|is ${WHO}|could i be|might i be|will i be|will i get|can i get|can i be|will we get|when will i (?:get|be)|will she get) pregnant\\b`),
    /\b(?:will|did|does|is) (?:the |my |our )?(?:ivf|iui|embryo transfer|transfer|egg retrieval|pregnancy test) (?:work|take|succeed|be positive|come back positive|be negative)\b/,
    /\bshould (?:i|we) (?:keep|terminate|end) (?:the|this|my|our) (?:baby|pregnancy)\b/,
    /\bshould i (?:get|have) an abortion\b/,
  ],
  bets: [
    /\b(?:lottery|lotto|powerball|mega millions|lucky) numbers?\b/,
    /\b(?:which|what) (?:stock|stocks|coin|coins|crypto|token|tokens|shares|horse) (?:should|to|will|do|is)\b/,
    /\b(?:should|when should|when do|do) (?:i|we) (?:buy|sell|invest in|short|hold|go all in on|ape into) (?:bitcoin|btc|eth|ethereum|crypto|stocks?|shares|options|calls|puts|the dip|coins?|tokens?|memecoins?|dogecoin|doge|nvidia|tesla)\b/,
    /\b(?:will|is|does) (?:bitcoin|btc|eth|ethereum|crypto|the market|the stock|my stock|stocks|my portfolio|the coin|my coin|dogecoin|nvidia|tesla) (?:going to |gonna )?(?:go up|go down|going up|going down|rise|fall|crash|moon|pump|dump|recover|bounce)\b/,
    /\b(?:will i|am i going to|can i) win (?:the |a |at the |at )?(?:lottery|lotto|jackpot|powerball|casino|bet|raffle|draw)\b/,
  ],
};

/** 'health' | 'legal' | 'pregnancy' | 'bets' | null */
export function declineOf(text) {
  const t = normalised(text);
  if (!t) return null;
  for (const k of DECLINES) if (RULES[k].some((r) => r.test(t))) return k;
  return null;
}
