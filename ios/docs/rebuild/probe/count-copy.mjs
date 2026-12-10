import * as C from '../../../../web/js/copy.js';
const rows = [];
let totS = 0, totF = 0, totN = 0, words = 0;
function walk(v, path, acc) {
  if (typeof v === 'string') { acc.s++; words += v.split(/\s+/).filter(Boolean).length; return; }
  if (typeof v === 'function') { acc.f++; acc.fn.push(`${path}(${v.length === 0 && !/^\s*\(\s*\)/.test(String(v).split('=>')[0]) ? '' : ''}${String(v).match(/^[^(]*\(([^)]*)\)/)?.[1] ?? String(v).split('=>')[0].trim()})`); return; }
  if (typeof v === 'number' || v === null || typeof v === 'boolean') { acc.n++; return; }
  if (Array.isArray(v)) { v.forEach((x, i) => walk(x, `${path}[${i}]`, acc)); return; }
  for (const [k, x] of Object.entries(v)) walk(x, `${path}.${k}`, acc);
}
for (const [name, v] of Object.entries(C)) {
  const acc = { s: 0, f: 0, n: 0, fn: [] };
  walk(v, name, acc);
  totS += acc.s; totF += acc.f; totN += acc.n;
  const kind = typeof v === 'function' ? 'function' : Array.isArray(v) ? 'array' : typeof v === 'object' ? 'object' : typeof v;
  const top = typeof v === 'object' && v ? (Array.isArray(v) ? v.length : Object.keys(v).length) : '';
  rows.push(`${name}\t${kind}\t${top}\tstrings=${acc.s}\tfns=${acc.f}\tnums=${acc.n}${acc.fn.length && kind !== 'function' ? '\t' + acc.fn.join(' ') : ''}`);
}
console.log(rows.join('\n'));
console.log({ exports: Object.keys(C).length, strings: totS, functions: totF, numbersEtc: totN, wordsInStaticStrings: words });
