// The script map (B; architecture.md 4.4, design-script 2.6): the web's flow modules against the `// js: <file>#<fn>
// <hash8>` markers of the Swift that ports them.
//
//   node ios/tools/script-map.mjs [--check] [--json]       the table; --check exits 1 on stale, missing or orphan
//   node ios/tools/script-map.mjs --update <file#fn> ...   rewrite those markers' hashes (someone re-ported each one)
//
// - Units are A's reader's (lint/rules-words.mjs jsUnits, unitHash), so a marker's hash is the same here and in the lint:
//   the first 8 hex of the sha256 of the unit's source, `export ` dropped, whitespace collapsed.
// - A module is ported once any marker names it; then each of its top-level functions needs a marker (missing), unless
//   it is DOM plumbing on the allowlist. Markers are read from every Swift source of the kit, so a flow function ported
//   in StillburnRules (asking.js#markFor) counts.
// - stale: the hash differs, the web function changed. orphan: no such function in the module any more. pending: an
//   unmarked function of a module another stream ports, before that port lands (PENDING).

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { jsUnits, unitHash } from './lint/rules-words.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..', '..');
const kit = path.join(repo, 'ios', 'StillburnKit');
const web = path.join(repo, 'web', 'js');

/** The async flow (design-script 2.6): the modules hand-ported to Scripts/ and the Stage. */
export const FLOW = ['main.js', 'opening.js', 'asking.js', 'consent.js', 'paywall.js', 'help.js', 'reading.js', 'clearing.js',
  'mark.js', 'lamp.js', 'home.js', 'keeping.js', 'ui.js'];

/** Never ported, each for its reason (4.4). */
export const ALLOW = {
  h: 'DOM: builds an element; the Stage adds content instead',
  fit: 'DOM: measures text to fit a box; the views lay out',
  centreOf: 'DOM: an element\'s centre on screen, for fx; the views know their frames',
  svg: 'DOM: builds an SVG element',
  ensureFx: 'DOM: mounts the fx canvas; FX is a queue the views drain',
  drawMark: 'canvas: the views draw the mark from the item\'s MarkGlyph (Scripts/Mark.swift)',
  markImage: 'canvas: the share sheet builds the picture to keep (Scripts/Mark.swift, deviation photos-add)',
};

/**
 * Modules whose port belongs to a stream that has not landed in this tree: their unmarked functions are `pending`, not
 * missing. An entry goes when that port lands here; their stale and orphan markers still fail. Empty since C's back
 * scripts (reading, clearing, mark, lamp, keeping) landed.
 */
export const PENDING = {};

const MARKER = /\/\/\s*js:\s*([\w-]+\.js)#([\w$.]+)\s+([0-9a-f]{8})\b/g;

function swiftFiles(dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (e.name.startsWith('.')) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) swiftFiles(p, out);
    else if (e.name.endsWith('.swift')) out.push(p);
  }
  return out;
}

/** Every marker in the kit's sources: { file, line, js, name, hash, index }. */
export function markers() {
  const out = [];
  for (const file of swiftFiles(path.join(kit, 'Sources'))) {
    const text = fs.readFileSync(file, 'utf8');
    for (const m of text.matchAll(MARKER)) {
      out.push({ file, line: text.slice(0, m.index).split('\n').length, js: m[1], name: m[2], hash: m[3], index: m.index });
    }
  }
  return out;
}

/** The units of a flow module, and which are top-level functions (`function f` / `export (async) function f`). */
function unitsOf(file) {
  const src = fs.readFileSync(path.join(web, file), 'utf8');
  const tops = new Set([...src.matchAll(/^(?:export\s+)?(?:async\s+)?function\s*\*?\s*([\w$]+)/gm)].map((m) => m[1]));
  return jsUnits(src).map((u) => ({ ...u, top: tops.has(u.name) }));
}

/** The map: one row per function and marker, { js, name, state, hash, marked, where }. */
export function map() {
  const all = markers();
  const rows = [];
  for (const js of FLOW) {
    const mine = all.filter((m) => m.js === js);
    if (!fs.existsSync(path.join(web, js))) {
      for (const m of mine) rows.push({ js, name: m.name, state: 'orphan', marked: m.hash, where: m });
      continue;
    }
    const units = unitsOf(js);
    const ported = mine.length > 0;
    for (const u of units) {
      const hash = unitHash(u.text);
      const ms = mine.filter((m) => m.name === u.name);
      if (ms.length) {
        for (const m of ms) rows.push({ js, name: u.name, state: m.hash === hash ? 'fresh' : 'stale', hash, marked: m.hash, where: m });
      } else if (u.top) {
        const state = ALLOW[u.name] ? 'allowed' : !ported ? 'unported' : PENDING[js] ? 'pending' : 'missing';
        rows.push({ js, name: u.name, hash, state });
      }
    }
    for (const m of mine) if (!units.some((u) => u.name === m.name)) rows.push({ js, name: m.name, state: 'orphan', marked: m.hash, where: m });
  }
  // A marker for a module outside the flow is the lint's (StillburnRules) or a typo; a typo of a flow module is orphan.
  for (const m of all) {
    if (!FLOW.includes(m.js) && !fs.existsSync(path.join(web, m.js))) rows.push({ js: m.js, name: m.name, state: 'orphan', marked: m.hash, where: m });
  }
  return rows;
}

const BAD = new Set(['stale', 'missing', 'orphan']);
const rel = (p) => path.relative(repo, p);

function print(rows) {
  const counts = {};
  for (const r of rows) counts[r.state] = (counts[r.state] || 0) + 1;
  for (const r of rows.filter((x) => x.state !== 'fresh' && x.state !== 'unported')) {
    const at = r.where ? ` (${rel(r.where.file)}:${r.where.line})` : '';
    const why = r.state === 'stale' ? ` marked ${r.marked}, now ${r.hash}`
      : r.state === 'allowed' ? `: ${ALLOW[r.name]}` : r.state === 'missing' ? `: no marker (now ${r.hash})`
        : r.state === 'pending' ? `: ${PENDING[r.js]}'s port has not landed` : '';
    console.log(`${r.state.padEnd(8)} ${r.js}#${r.name}${why}${at}`);
  }
  const modules = FLOW.map((js) => {
    const mine = rows.filter((r) => r.js === js);
    if (!mine.length || mine.every((r) => r.state === 'unported' || r.state === 'allowed')) return `${js} unported${PENDING[js] ? ` (${PENDING[js]})` : ''}`;
    return `${js} ${mine.filter((r) => r.state === 'fresh').length}/${mine.filter((r) => r.state !== 'allowed').length}`;
  });
  console.log(`script-map: ${modules.join(', ')}`);
  console.log(`script-map: ${Object.entries(counts).map(([k, v]) => `${v} ${k}`).join(', ')}`);
}

function update(names) {
  const rows = map();
  let problems = 0;
  for (const want of names) {
    const [js, name] = want.split('#');
    const row = rows.find((r) => r.js === js && r.name === name && r.where);
    if (!row) { console.error(`script-map: ${want}: no marker`); problems++; continue; }
    if (row.state === 'orphan') { console.error(`script-map: ${want}: the web has no such function`); problems++; continue; }
    if (row.state === 'fresh') { console.log(`script-map: ${want}: already ${row.hash}`); continue; }
    const text = fs.readFileSync(row.where.file, 'utf8');
    const at = row.where.index;
    const old = text.slice(at).match(/^\/\/\s*js:\s*[\w-]+\.js#[\w$.]+\s+[0-9a-f]{8}/)[0];
    fs.writeFileSync(row.where.file, text.slice(0, at) + old.slice(0, -8) + row.hash + text.slice(at + old.length));
    console.log(`script-map: ${want}: ${row.marked} -> ${row.hash} (${rel(row.where.file)}:${row.where.line})`);
  }
  return problems;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const u = args.indexOf('--update');
  if (u >= 0) {
    const names = args.slice(u + 1).filter((a) => !a.startsWith('--'));
    if (!names.length) { console.error('script-map: --update takes <file.js#function> ...'); process.exit(2); }
    process.exit(update(names) ? 1 : 0);
  }
  const rows = map();
  if (args.includes('--json')) console.log(JSON.stringify(rows.map(({ where, ...r }) => ({ ...r, ...(where ? { at: `${rel(where.file)}:${where.line}` } : {}) })), null, 2));
  else print(rows);
  if (args.includes('--check') && rows.some((r) => BAD.has(r.state))) process.exit(1);
}
