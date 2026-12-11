#!/usr/bin/env node
// Keeps the Swift port in step with web/js (S0 shell; architecture.md 4.5). Each stream registers its generator in
// REGISTRY below; S0 registers the deviation register's own check.
//
//   node ios/tools/sync.mjs --check [--walks] [--full]   run every registered check, fail on the first that fails
//   node ios/tools/sync.mjs --update [--walks]           regenerate everything (a copy-only web edit is one --update
//                                                        and a commit, with no Swift edit)
//   node ios/tools/sync.mjs --list                       the registry, and which tools are not written yet
//
// `--walks` adds the slow checks (the web oracle regenerates every golden and tape: minutes). `--full` is passed on to
// each tool, which then regenerates even when the sha256 of every web source it was made from still matches (the fast
// path: meta.json and each tape header record those hashes). An entry whose tool does not exist yet is reported as
// pending and does not fail the run.

import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const tools = path.dirname(fileURLToPath(import.meta.url));
const ios = path.resolve(tools, '..');
const repo = path.resolve(ios, '..');
const kit = path.join(ios, 'StillburnKit');

/**
 * One generator or check. `tool` is relative to ios/tools; `check` and `update` are its arguments (null: none).
 * `slow` entries run only with --walks. `run()` is an in-process check instead of a tool: it returns a list of
 * problems (empty when clean); with `when` (a path under ios/), it is pending until that file exists.
 */
const REGISTRY = [
  {
    id: 'deviations',
    owner: 'S0 (lead)',
    about: 'Walks/DEVIATIONS.json is well formed, and every `// native: <id>` marker names a registered deviation (7)',
    run: checkDeviations,
  },
  {
    id: 'exports',
    owner: 'A',
    about: 'every rules.js export (49: functions and tables) has its Swift home under its JS name (R20); active once Tables.generated.swift exists',
    when: 'StillburnKit/Sources/StillburnRules/Rules/Tables.generated.swift',
    run: checkExports,
  },
  {
    id: 'words',
    owner: 'A',
    about: 'copy.js, the rules.js tables, safety and bounds patterns, glyphs -> *.generated.swift (4.1)',
    tool: 'make-words.mjs',
    check: ['--check'],
    update: [],
  },
  {
    id: 'fixtures',
    owner: 'A',
    about: 'the rules fixtures and LunarTable.generated.swift, from JavaScriptCore (4.2)',
    tool: 'fixtures/make-fixtures.mjs',
    check: ['--check'],
    update: [],
  },
  {
    id: 'script-map',
    owner: 'B',
    about: '`// js: file#fn hash` markers: stale, missing or orphan (4.4); --update takes function names, so sync never runs it',
    tool: 'script-map.mjs',
    check: ['--check'],
    update: null,
  },
  {
    id: 'walks',
    owner: 'B',
    about: 'the web oracle: goldens and tapes regenerated into a temporary folder and diffed (5.3)',
    tool: 'walk/run.mjs',
    check: ['--check'],
    update: ['--all'],
    slow: true,
  },
  {
    id: 'vectors',
    owner: 'E',
    about: "the gesture models' and the mark's test vectors, from the web's own code under node (ring, hold, trace, mark, haze, eyes)",
    tool: 'vectors/make-vectors.mjs',
    check: ['--check'],
    update: [],
  },
];

function checkDeviations() {
  const problems = [];
  const file = path.join(kit, 'Tests/StillburnFlowTests/Walks/DEVIATIONS.json');
  let reg;
  try {
    reg = JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    return [`${path.relative(repo, file)}: ${e.message}`];
  }
  const ids = new Set();
  for (const d of reg.deviations ?? []) {
    if (!/^[a-z0-9-]+$/.test(d.id ?? '')) problems.push(`deviation with a bad id: ${JSON.stringify(d.id)}`);
    if (ids.has(d.id)) problems.push(`deviation ${d.id} is listed twice`);
    ids.add(d.id);
    for (const k of ['what', 'why', 'where']) if (typeof d[k] !== 'string' || !d[k]) problems.push(`deviation ${d.id}: no ${k}`);
    if (typeof d.transcript !== 'boolean') problems.push(`deviation ${d.id}: transcript must be true or false`);
  }
  const marker = /\/\/\s*native:\s*([a-z0-9][a-z0-9-]*)/g;
  for (const rel of swiftFiles(kit)) {
    const text = fs.readFileSync(path.join(kit, rel), 'utf8');
    for (const m of text.matchAll(marker)) {
      if (!ids.has(m[1])) problems.push(`StillburnKit/${rel}: // native: ${m[1]} is not in DEVIATIONS.json`);
    }
  }
  return problems;
}

/** rules.js exports whose Swift home is not a declaration of the same name (architecture.md 3.3). A table may be a
 *  `let`, or a caseless enum with a static subscript keyed by a Keys enum (3.4), so `enum`, `struct`, `class` and
 *  `typealias` count as homes too (S0 review A4). */
const EXPORT_HOMES = {
  civilOf: { file: 'Days/Civil.swift', decl: /\bfunc\s+night\s*\(/ },
  lunarOf: { file: 'Days/Lunar.swift', decl: /\bfunc\s+of\s*\(/ },
};

function checkExports() {
  const rules = fs.readFileSync(path.join(repo, 'web/js/rules.js'), 'utf8');
  const names = [...rules.matchAll(/^export\s+(?:async\s+)?(?:function\*?|const|let|var|class)\s+([A-Za-z_$][\w$]*)/gm)].map((m) => m[1]);
  const base = path.join(kit, 'Sources/StillburnRules');
  const src = swiftFiles(base).map((rel) => fs.readFileSync(path.join(base, rel), 'utf8')).join('\n');
  const problems = [];
  for (const n of names) {
    const home = EXPORT_HOMES[n];
    if (home) {
      const p = path.join(base, home.file);
      if (!fs.existsSync(p) || !home.decl.test(fs.readFileSync(p, 'utf8'))) problems.push(`rules.js ${n}: not in ${home.file}`);
    } else if (!new RegExp(`\\b(?:func|let|var|case|enum|struct|class|typealias)\\s+${n.replace(/\$/g, '\\$')}\\b`).test(src)) {
      problems.push(`rules.js ${n}: no Swift declaration of that name in StillburnRules`);
    }
  }
  return problems;
}

function swiftFiles(dir, rel = '') {
  const out = [];
  for (const e of fs.readdirSync(path.join(dir, rel), { withFileTypes: true })) {
    if (e.name.startsWith('.')) continue;
    const r = rel ? rel + '/' + e.name : e.name;
    if (e.isDirectory()) out.push(...swiftFiles(dir, r));
    else if (e.name.endsWith('.swift')) out.push(r);
  }
  return out;
}

const args = process.argv.slice(2);
const mode = args.includes('--update') ? 'update' : args.includes('--check') ? 'check' : args.includes('--list') ? 'list' : null;
const walks = args.includes('--walks');
const full = args.includes('--full');
if (!mode) {
  console.error('usage: node ios/tools/sync.mjs --check [--walks] [--full] | --update [--walks] | --list');
  process.exit(2);
}

if (mode === 'list') {
  for (const e of REGISTRY) {
    const waiting = e.when && !fs.existsSync(path.join(ios, e.when));
    const state = e.run ? (waiting ? 'pending' : 'built in') : fs.existsSync(path.join(tools, e.tool)) ? 'ready' : 'pending';
    console.log(`${e.id.padEnd(11)} ${e.owner.padEnd(10)} ${state.padEnd(8)} ${e.slow ? '[--walks] ' : ''}${e.about}`);
  }
  process.exit(0);
}

let ran = 0;
const pending = [];
for (const e of REGISTRY) {
  if (e.slow && !walks) continue;
  if (e.run) {
    if (e.when && !fs.existsSync(path.join(ios, e.when))) {
      pending.push(`${e.id} (${e.owner}: waits for ${path.basename(e.when)})`);
      continue;
    }
    if (mode !== 'check') continue;
    const problems = e.run();
    ran++;
    if (problems.length) {
      for (const p of problems) console.error(`sync: ${e.id}: ${p}`);
      console.error(`sync: ${e.id} failed (${e.owner})`);
      process.exit(1);
    }
    continue;
  }
  const tool = path.join(tools, e.tool);
  if (!fs.existsSync(tool)) {
    pending.push(`${e.id} (${e.owner}: tools/${e.tool})`);
    continue;
  }
  const toolArgs = mode === 'check' ? e.check : e.update;
  if (!toolArgs) continue;
  const r = spawnSync(process.execPath, [tool, ...toolArgs, ...(full && mode === 'check' ? ['--full'] : [])], {
    cwd: repo,
    stdio: 'inherit',
  });
  ran++;
  if (r.status !== 0) {
    console.error(`sync: ${e.id} ${mode} failed (${e.owner}: tools/${e.tool}, exit ${r.status ?? r.signal})`);
    process.exit(1);
  }
}
const slow = !walks && REGISTRY.some((e) => e.slow) ? '; walks skipped (--walks)' : '';
console.error(`sync: ${mode}: ${ran} ran, clean${pending.length ? '; pending: ' + pending.join(', ') : ''}${slow}`);
