// The crisis check, run on the phone before anything is sent, and again on the server.
// Ported from SafetyCheck in ios/StillburnKit/Sources/StillburnKit/Core/AppStore.swift, with
// the gaps the 2026-12-08 review found (kms, unalive and friends) filled in.
// Whole words only, on text lowercased, without apostrophes, punctuation turned to spaces.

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
];

// Everyday phrases that contain one of the above by accident.
const HARMLESS = ['die my hair', 'dye my hair', 'die of laughter', 'die laughing', 'suicide squad'];

// Wishes that are a warning only when negated: "I don't want to live".
const WISHES = ['want to live', 'wanna live', 'want to be alive', 'want to exist',
  'want to wake up', 'want to go on', 'want to keep going'];

// Typing is messy, and autocorrect turns "dont" into "dot" or "don", so near misses count.
const NEGATORS = new Set(['dont', 'don', 'dot', 'not', 'never', 'didnt', 'doesnt',
  'cant', 'cannot', 'wont', 'no', 'longer', 'nt', 't']);

export function normalised(text) {
  return String(text || '')
    .toLowerCase()
    .replace(/[’']/g, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

export function flagsCrisis(text) {
  let cleaned = ` ${normalised(text)} `;
  for (const h of HARMLESS) cleaned = cleaned.split(` ${h} `).join(' ');
  if (PHRASES.some((p) => cleaned.includes(` ${p} `))) return true;

  const words = cleaned.trim().split(' ');
  for (const wish of WISHES) {
    const w = wish.split(' ');
    for (let i = 0; i + w.length <= words.length; i++) {
      if (w.every((x, j) => words[i + j] === x)) {
        if (words.slice(Math.max(0, i - 3), i).some((x) => NEGATORS.has(x))) return true;
      }
    }
  }
  return false;
}
