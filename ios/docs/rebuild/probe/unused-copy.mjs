import { readFileSync, readdirSync } from 'node:fs';
import * as C from '../../../../web/js/copy.js';
const root = new URL('../../../../', import.meta.url).pathname;
const files = [...readdirSync(root + 'web/js').filter((f) => f !== 'copy.js').map((f) => root + 'web/js/' + f),
  ...readdirSync(root + 'server/src').map((f) => root + 'server/src/' + f)];
const src = files.map((f) => readFileSync(f, 'utf8')).join('\n');
const copySrc = readFileSync(root + 'web/js/copy.js', 'utf8');
const unused = [];
for (const [name, v] of Object.entries(C)) {
  if (!new RegExp(`\\b${name}\\b`).test(src)) { unused.push(`${name} (whole export)`); continue; }
  if (v && typeof v === 'object' && !Array.isArray(v) && !['LOTS', 'GUARDIANS', 'SHADOW_LINES', 'STARTERS', 'RESTATE_FALLBACK', 'BLOCK_LINES', 'WHY_NOW', 'NIGHT_ASK', 'NIGHT_REPLY', 'REMEDIES', 'OBJECTS', 'GRADE_CLAUSES', 'KEPT_FOR', 'SPECIAL', 'DECLINE', 'ACT_VERBS'].includes(name)) {
    for (const k of Object.keys(v)) {
      const used = new RegExp(`\\b${name}\\.${k}\\b`).test(src) || new RegExp(`\\b${name}\\.${k}\\b`).test(copySrc.replace(/export const [A-Z_]+ = \{[\s\S]*?\n\};/g, (m) => m));
      if (!new RegExp(`\\b${name}\\.${k}\\b`).test(src) && !new RegExp(`\\b${name}\\.${k}\\b`).test(copySrc)) unused.push(`${name}.${k}`);
    }
  }
}
console.log(unused.join('\n'));
