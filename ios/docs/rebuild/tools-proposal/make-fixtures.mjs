// Parity fixtures for the native app: what the web prototype's rules and words do, written as JSON
// for the Swift tests to compare against. Proposed home: ios/tools/make-fixtures.mjs, writing to
// ios/StillburnKit/Tests/StillburnKitTests/Fixtures/.
//
//   node make-fixtures.mjs [--repo=<repoDir>] [--out=<dir>] [--check]
//
// Node orchestrates; the modules run under JavaScriptCore (macOS only), because the lunar calendar
// they read must be the one Foundation and Safari read, not Node's bundled ICU. --check regenerates
// into a temporary folder and fails if anything differs from what is committed.

import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const arg = (k, d) => process.argv.find((a) => a.startsWith(`--${k}=`))?.slice(k.length + 3) ?? d;
const REPO = resolve(arg('repo', join(here, '..', '..')));
const CHECK = process.argv.includes('--check');
const TARGET = resolve(arg('out', join(REPO, 'ios/StillburnKit/Tests/StillburnKitTests/Fixtures')));
const OUT = CHECK ? mkdtempSync(join(tmpdir(), 'stillburn-fixtures-')) : TARGET;
const JSC = '/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc';
if (!existsSync(JSC)) throw new Error('JavaScriptCore not found: fixtures are made on a Mac');
mkdirSync(OUT, { recursive: true });

function run(part, file, { tz = 'UTC', extra } = {}) {
  const t0 = Date.now();
  const args = ['-m', join(here, 'engine.mjs'), '--', REPO, part, join(OUT, file)];
  if (extra !== undefined) args.push(extra);
  execFileSync(JSC, args, { env: { ...process.env, TZ: tz }, stdio: ['ignore', 'inherit', 'inherit'] });
  return Date.now() - t0;
}

// Apple's own list of zone names, for where.js: Intl lists differ between engines.
function appleZones() {
  const js = 'ObjC.import("Foundation");function run(){var a=$.NSTimeZone.knownTimeZoneNames,o=[];for(var i=0;i<a.count;i++)o.push(ObjC.unwrap(a.objectAtIndex(i)));return JSON.stringify(o)}';
  try { return execFileSync('osascript', ['-l', 'JavaScript', '-e', js], { encoding: 'utf8' }).trim(); } catch { return '[]'; }
}
const nodeZones = Intl.supportedValuesOf('timeZone');

const timings = {};
for (const [part, file] of [['calendar', 'calendar.json'], ['kinds', 'kinds.json'], ['lots', 'lots.json'], ['nights', 'nights.json'],
  ['tonight', 'tonight.json'], ['readings', 'readings.json'], ['copy', 'copy.json'], ['safety', 'safety.json'], ['bounds', 'bounds.json'],
  ['moon', 'moon.json'], ['glyphs', 'glyphs.json']]) timings[part] = run(part, file);
timings.where = run('where', 'where.json', { extra: JSON.stringify([...new Set([...JSON.parse(appleZones()), ...nodeZones])]) });

// One zone per process: civilOf, getHours and toLocaleTimeString read the process's zone.
const ZONES = ['America/New_York', 'America/Los_Angeles', 'America/St_Johns', 'Europe/London', 'Europe/Dublin', 'Australia/Sydney',
  'Australia/Lord_Howe', 'Pacific/Auckland', 'Pacific/Chatham', 'Asia/Kolkata', 'UTC'];
const civil = {};
const t0 = Date.now();
for (const z of ZONES) {
  const f = join(OUT, `.civil-${z.replace('/', '_')}.json`);
  run('civil', f.slice(OUT.length + 1), { tz: z, extra: z });
  civil[z] = JSON.parse(readFileSync(f, 'utf8')).rows;
}
timings.civil = Date.now() - t0;
const pool = []; const at = (s) => { let k = pool.indexOf(s); if (k < 0) { k = pool.length; pool.push(s); } return k; };
const zones = Object.fromEntries(Object.entries(civil).map(([z, rows]) => [z, rows.map((r) => [...r.slice(0, 6), at(r[6]), r[7]])]));
writeFileSync(join(OUT, 'civil.json'), `${JSON.stringify({ note: 'zones[zone] rows: [instant, civil night, local hour, local minute, local weekday, guessDoor, index into arrival, arrivalMeta]', arrival: pool, zones })}\n`);
for (const f of readdirSync(OUT)) if (f.startsWith('.civil-')) execFileSync('rm', [join(OUT, f)]);

// What the fixtures were made from, so a stale fixture can be told from a broken port.
const sha = (f) => createHash('sha256').update(readFileSync(join(REPO, f))).digest('hex');
const sources = ['web/js/rules.js', 'web/js/copy.js', 'web/js/safety.js', 'web/js/bounds.js', 'web/js/where.js', 'web/js/glyphs.js',
  'web/js/reading.js', 'web/js/mark.js', 'web/js/asking.js', 'server/test/safety.test.js', 'server/test/bounds.test.js', 'server/test/rules.test.js',
  ...readdirSync(join(REPO, 'server/eval/cases')).map((f) => `server/eval/cases/${f}`)];
const files = readdirSync(OUT).filter((f) => f.endsWith('.json') && f !== 'meta.json').sort();
const jscVersion = execFileSync(JSC, ['-e', 'print(new Intl.DateTimeFormat().resolvedOptions().locale)'], { encoding: 'utf8' }).trim();
writeFileSync(join(OUT, 'meta.json'), `${JSON.stringify({
  engine: { name: 'JavaScriptCore (system ICU)', path: JSC, os: execFileSync('sw_vers', ['-productVersion'], { encoding: 'utf8' }).trim(), defaultLocale: jscVersion },
  sources: Object.fromEntries(sources.map((f) => [f, sha(f)])),
  files: Object.fromEntries(files.map((f) => [f, createHash('sha256').update(readFileSync(join(OUT, f))).digest('hex')])),
}, null, 1)}\n`);

let total = 0;
for (const f of [...files, 'meta.json']) {
  const n = statSync(join(OUT, f)).size; total += n;
  console.log(`${f.padEnd(16)} ${(n / 1024).toFixed(0).padStart(6)} KB${timings[f.replace('.json', '')] ? `  ${(timings[f.replace('.json', '')] / 1000).toFixed(1)} s` : ''}`);
}
console.log(`${'total'.padEnd(16)} ${(total / 1024).toFixed(0).padStart(6)} KB`);

if (CHECK) {
  const stale = files.filter((f) => !existsSync(join(TARGET, f)) || readFileSync(join(TARGET, f), 'utf8') !== readFileSync(join(OUT, f), 'utf8'));
  if (stale.length) { console.error(`fixtures out of date: ${stale.join(', ')} (run node ios/tools/make-fixtures.mjs)`); process.exit(1); }
  console.log('fixtures up to date');
}
