// Each guardian's light, by key. A module may also export:
//   ms     how long its appearing lasts (default APPEAR_MS)
//   point  false to leave out the point of light between the brows
//   plate  true: it draws from the card's own engraving (seep.js); every guardian's light does

import acala, * as acalaM from './acala.js';
import amitabha, * as amitabhaM from './amitabha.js';
import vairocana, * as vairocanaM from './vairocana.js';
import manjushri, * as manjushriM from './manjushri.js';
import samantabhadra, * as samantabhadraM from './samantabhadra.js';
import mahasthamaprapta, * as mahasthamapraptaM from './mahasthamaprapta.js';
import akasagarbha, * as akasagarbhaM from './akasagarbha.js';
import sahasrabhuja, * as sahasrabhujaM from './sahasrabhuja.js';

export const LIGHTS = { acala, amitabha, vairocana, manjushri, samantabhadra, mahasthamaprapta, akasagarbha, sahasrabhuja };
const MODS = { acala: acalaM, amitabha: amitabhaM, vairocana: vairocanaM, manjushri: manjushriM, samantabhadra: samantabhadraM, mahasthamaprapta: mahasthamapraptaM, akasagarbha: akasagarbhaM, sahasrabhuja: sahasrabhujaM };
export const META = Object.fromEntries(Object.entries(MODS).map(([k, m]) => [k, { ms: m.ms, point: m.point !== false, plate: !!m.plate }]));
export const MS = Object.fromEntries(Object.entries(META).filter(([, m]) => m.ms).map(([k, m]) => [k, m.ms]));
