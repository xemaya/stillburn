// The web oracle (architecture.md 5.3):
// `node ios/tools/walk/run.mjs [--all | <ids...>] [--check [--full]] [--out <Walks dir>]`.
//
// Each walk whose oracle is "web" runs in a fresh Node process (walk.mjs) with TZ set to its zone, and writes
// golden/<id>.txt and tapes/<id>.json under the Walks folder (default: the package's). `--check` runs a walk twice
// into temporary folders: the two runs must be identical, and both must equal what is committed. A walk whose tape
// header still names the sha256 of every source it was made from (sources.mjs) is fresh and is not run again, unless
// `--full` is given (4.5, the fast path).

import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { sourcesHash } from './sources.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = join(HERE, '..', '..', '..');
const args = process.argv.slice(2);
const flag = (f) => args.includes(f);
const outAt = args.indexOf('--out');
const WALKS = outAt >= 0 ? args[outAt + 1] : join(REPO, 'ios', 'StillburnKit', 'Tests', 'StillburnFlowTests', 'Walks');
const named = args.filter((a, i) => !a.startsWith('--') && !(outAt >= 0 && i === outAt + 1));

const all = readdirSync(join(WALKS, 'walks')).filter((f) => f.endsWith('.json')).sort()
  .map((f) => JSON.parse(readFileSync(join(WALKS, 'walks', f), 'utf8')));
const web = all.filter((w) => w.oracle === 'web');
let chosen;
if (flag('--all') || !named.length) chosen = web;
else {
  chosen = named.map((id) => {
    const w = all.find((x) => x.id === id);
    if (!w) throw new Error(`no walk ${id} in ${join(WALKS, 'walks')}`);
    if (w.oracle !== 'web') throw new Error(`walk ${id} is an ${w.oracle} walk: its golden is reviewed by hand`);
    return w;
  });
}

/** One walk in its own process. Resolves with its exit code and stderr. */
function runOne(w, out) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, ['--disable-warning=ExperimentalWarning', join(HERE, 'walk.mjs'),
      join(WALKS, 'walks', `${w.id}.json`), out], { env: { ...process.env, TZ: w.zone }, stdio: ['ignore', 'inherit', 'pipe'] });
    let err = '';
    child.stderr.on('data', (d) => { err += d; });
    child.on('close', (code) => resolve({ code, err }));
  });
}

/** Up to four walks at a time. */
async function runAll(walks, out) {
  const results = new Map();
  const queue = [...walks];
  await Promise.all(Array.from({ length: Math.min(4, queue.length) }, async () => {
    while (queue.length) {
      const w = queue.shift();
      results.set(w.id, await runOne(w, out));
    }
  }));
  return results;
}

const read = (p) => (existsSync(p) ? readFileSync(p, 'utf8') : null);

/** The first differing line of two texts, for a report. */
function firstDiff(a, b) {
  const x = (a ?? '').split('\n');
  const y = (b ?? '').split('\n');
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    if (x[i] !== y[i]) return `line ${i + 1}:\n  - ${x[i] ?? '(none)'}\n  + ${y[i] ?? '(none)'}`;
  }
  return null;
}

let failed = 0;
const report = (id, results) => {
  const r = results.get(id);
  if (r.code !== 0) {
    failed += 1;
    console.error(`FAIL ${id}\n${r.err}`);
    return false;
  }
  if (r.err.trim()) console.error(r.err.trim());
  return true;
};

/** The committed tape still names what the walk would be made from now, and its golden is there. */
function fresh(w) {
  const tape = read(join(WALKS, 'tapes', `${w.id}.json`));
  if (!tape || !existsSync(join(WALKS, 'golden', `${w.id}.txt`))) return false;
  try {
    return JSON.parse(tape).sources === sourcesHash(REPO, join(WALKS, 'walks', `${w.id}.json`));
  } catch {
    return false;
  }
}

if (flag('--check')) {
  const stale = flag('--full') ? chosen : chosen.filter((w) => !fresh(w));
  const skipped = chosen.length - stale.length;
  const a = mkdtempSync(join(tmpdir(), 'walk-a-'));
  const b = mkdtempSync(join(tmpdir(), 'walk-b-'));
  const [ra, rb] = [await runAll(stale, a), await runAll(stale, b)];
  for (const w of stale) {
    if (!report(w.id, ra) || !report(w.id, rb)) continue;
    for (const kind of [['golden', 'txt'], ['tapes', 'json']]) {
      const rel = join(kind[0], `${w.id}.${kind[1]}`);
      const [one, two, kept] = [read(join(a, rel)), read(join(b, rel)), read(join(WALKS, rel))];
      const unstable = firstDiff(one, two);
      if (unstable) { failed += 1; console.error(`UNSTABLE ${rel}: two runs differ at ${unstable}`); continue; }
      const behind = firstDiff(kept, one);
      if (behind) { failed += 1; console.error(`STALE ${rel}: run node ios/tools/walk/run.mjs ${w.id} (${behind})`); }
    }
  }
  rmSync(a, { recursive: true, force: true });
  rmSync(b, { recursive: true, force: true });
  console.log(`${chosen.length - failed}/${chosen.length} web walks stable and up to date (${skipped} fresh by their sources)`);
} else {
  const results = await runAll(chosen, WALKS);
  for (const w of chosen) if (report(w.id, results)) console.log(`ok ${w.id}`);
  console.log(`${chosen.length - failed}/${chosen.length} web walks written`);
}
process.exit(failed ? 1 : 0);
