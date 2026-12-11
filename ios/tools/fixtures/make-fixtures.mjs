#!/usr/bin/env node
// Parity fixtures for the native app (stream A; architecture.md 4.2): what the web prototype's rules and words do,
// written as JSON for the Swift tests to compare against, and the lunar month table the app reads.
//
//   node ios/tools/fixtures/make-fixtures.mjs [--repo <dir>] [--out <dir>] [--check] [--full]
//
// Node orchestrates; the modules run under JavaScriptCore (macOS only), one process per part (engine.mjs), because the
// lunar calendar they read must be the one Foundation and Safari read, not Node's bundled ICU. Writes the fixtures to
// ios/StillburnKit/Tests/StillburnRulesTests/Fixtures and, from calendar.json's month table,
// ios/StillburnKit/Sources/StillburnRules/Days/LunarTable.generated.swift (the app's table and the fixture are one
// artefact).
//
// --check regenerates into a temporary folder and fails if anything differs from what is committed. Without --full it
// first trusts meta.json: when every source still has the hash meta.json recorded and every committed file still has
// its recorded hash, nothing is regenerated (a run takes about a minute; sync.mjs --check runs often).

import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const argv = process.argv.slice(2);
const argValue = (k) => {
  const i = argv.indexOf(`--${k}`);
  if (i >= 0) return argv[i + 1];
  const eq = argv.find((a) => a.startsWith(`--${k}=`));
  return eq ? eq.slice(k.length + 3) : undefined;
};
const REPO = path.resolve(argValue('repo') ?? path.join(here, '..', '..', '..'));
const CHECK = argv.includes('--check');
const FULL = argv.includes('--full');
const TARGET = path.resolve(argValue('out') ?? path.join(REPO, 'ios/StillburnKit/Tests/StillburnRulesTests/Fixtures'));
const TABLE_REL = 'ios/StillburnKit/Sources/StillburnRules/Days/LunarTable.generated.swift';
const TABLE = path.join(REPO, TABLE_REL);
const JSC = '/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc';

const sha = (buf) => createHash('sha256').update(buf).digest('hex');
const SOURCES = ['web/js/rules.js', 'web/js/copy.js', 'web/js/safety.js', 'web/js/bounds.js', 'web/js/where.js', 'web/js/lines.js',
  'web/js/dust.js', 'web/js/reading.js', 'web/js/mark.js', 'web/js/asking.js', 'server/test/safety.test.js', 'server/test/bounds.test.js',
  'server/test/rules.test.js', ...fs.readdirSync(path.join(REPO, 'server/eval/cases')).sort().map((f) => `server/eval/cases/${f}`),
  'ios/tools/fixtures/engine.mjs', 'ios/tools/fixtures/make-fixtures.mjs'];
const sourceHashes = () => Object.fromEntries(SOURCES.map((f) => [f, sha(fs.readFileSync(path.join(REPO, f)))]));

// ---------------------------------------------------------------- the fast path of --check

if (CHECK && !FULL) {
  const metaFile = path.join(TARGET, 'meta.json');
  if (fs.existsSync(metaFile)) {
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    const now = sourceHashes();
    const sourcesSame = Object.keys(now).length === Object.keys(meta.sources ?? {}).length
      && Object.entries(now).every(([f, h]) => meta.sources[f] === h);
    const filesSame = Object.entries(meta.files ?? {}).every(([f, h]) => {
      const p = f === 'LunarTable.generated.swift' ? TABLE : path.join(TARGET, f);
      return fs.existsSync(p) && sha(fs.readFileSync(p)) === h;
    });
    if (sourcesSame && filesSame && meta.files?.['LunarTable.generated.swift']) {
      console.log('make-fixtures: up to date (sources and fixtures match meta.json; --full regenerates)');
      process.exit(0);
    }
  }
}

// ---------------------------------------------------------------- run the parts under JavaScriptCore

if (!fs.existsSync(JSC)) throw new Error('JavaScriptCore not found: fixtures are made on a Mac');
const OUT = CHECK ? fs.mkdtempSync(path.join(os.tmpdir(), 'stillburn-fixtures-')) : TARGET;
fs.mkdirSync(OUT, { recursive: true });

function run(part, file, { tz = 'UTC', extra } = {}) {
  const t0 = Date.now();
  const args = ['-m', path.join(here, 'engine.mjs'), '--', REPO, part, path.join(OUT, file)];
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
  ['tonight', 'tonight.json'], ['readings', 'readings.json'], ['marks', 'marks.json'], ['copy', 'copy.json'], ['safety', 'safety.json'],
  ['bounds', 'bounds.json'], ['moon', 'moon.json'], ['glyphs', 'glyphs.json'], ['lines', 'lines.json'], ['dust', 'dust.json']])
  timings[part] = run(part, file);
timings.where = run('where', 'where.json', { extra: JSON.stringify([...new Set([...JSON.parse(appleZones()), ...nodeZones])].sort()) });

// One zone per process: civilOf, getHours and toLocaleTimeString read the process's zone.
const ZONES = ['America/New_York', 'America/Los_Angeles', 'America/St_Johns', 'Europe/London', 'Europe/Dublin', 'Australia/Sydney',
  'Australia/Lord_Howe', 'Pacific/Auckland', 'Pacific/Chatham', 'Asia/Kolkata', 'UTC'];
const civil = {};
const t0 = Date.now();
for (const z of ZONES) {
  const f = `.civil-${z.replace('/', '_')}.json`;
  run('civil', f, { tz: z, extra: z });
  civil[z] = JSON.parse(fs.readFileSync(path.join(OUT, f), 'utf8')).rows;
  fs.rmSync(path.join(OUT, f));
}
timings.civil = Date.now() - t0;
const pool = []; const at = (s) => { let k = pool.indexOf(s); if (k < 0) { k = pool.length; pool.push(s); } return k; };
const zones = Object.fromEntries(Object.entries(civil).map(([z, rows]) => [z, rows.map((r) => [...r.slice(0, 6), at(r[6]), r[7]])]));
const escape = (text) => text.replace(/[\u0080-￿]/g, (c) => `\\u${c.charCodeAt(0).toString(16).toUpperCase().padStart(4, '0')}`);
fs.writeFileSync(path.join(OUT, 'civil.json'), `${escape(JSON.stringify({ note: 'zones[zone] rows: [instant, civil night, local hour, local minute, local weekday, guessDoor, index into arrival, arrivalMeta]', arrival: pool, zones }))}\n`);

// ---------------------------------------------------------------- the lunar month table, from calendar.json

const calendarText = fs.readFileSync(path.join(OUT, 'calendar.json'), 'utf8');
const calendar = JSON.parse(calendarText);
{
  const { months, from, count } = calendar;
  if (from !== '1900-01-01') throw new Error(`calendar.json starts at ${from}`);
  let next = 0;
  const rows = months.map(([first, year, month, leap, length]) => {
    if (first !== next) throw new Error(`calendar.json months are not contiguous at row ${first}`);
    next = first + length;
    if (year < 1000 || year > 9999 || month < 1 || month > 12 || (leap !== 0 && leap !== 1) || length < 1 || length > 30) {
      throw new Error(`calendar.json month row out of shape: ${[first, year, month, leap, length]}`);
    }
    return `${year}${String(month).padStart(2, '0')}${leap}${String(length).padStart(2, '0')}`;
  });
  if (next !== count) throw new Error(`calendar.json months cover ${next} days, not ${count}`);
  const swift = `// GENERATED by ios/tools/fixtures/make-fixtures.mjs from JavaScriptCore's Chinese calendar (calendar.json sha256:${sha(calendarText).slice(0, 8)}). Do not edit.
// The lunar months of 1900-01-01 ... 2100-12-31 as rules.js lunarOf reads them (architecture.md 3.3, 4.2): one row per
// month, from 1900-01-01 on, each \`YYYYMMLDD\`: the Gregorian year the lunar year began, the month (a leap month as the
// month it repeats), 1 for a leap month, and the number of days of the month that fall in the range. A day's lunar day
// is its place in its row, counted from 1. The two days the system calendar reads as day 0 (2057-09-28, 2097-08-07)
// are rows of their own, as lunarOf reads them as day 1 (map-logic-words 4). Lunar.of is the only reader.

let LUNAR_FIRST = DayKey(y: 1900, m: 1, d: 1)!
let LUNAR_DAYS = ${count}
let LUNAR_MONTH_ROWS = """
${rows.join('\n')}
"""
`;
  if (CHECK) {
    const committed = fs.existsSync(TABLE) ? fs.readFileSync(TABLE, 'utf8') : '';
    if (committed !== swift) { console.error(`make-fixtures: ${TABLE_REL} is out of date (run node ios/tools/fixtures/make-fixtures.mjs)`); process.exitCode = 1; }
  } else fs.writeFileSync(TABLE, swift);
  var tableText = swift; // eslint-disable-line no-var
}

// ---------------------------------------------------------------- meta.json: what the fixtures were made from

const files = fs.readdirSync(OUT).filter((f) => f.endsWith('.json') && f !== 'meta.json').sort();
const fileHashes = Object.fromEntries(files.map((f) => [f, sha(fs.readFileSync(path.join(OUT, f)))]));
fileHashes['LunarTable.generated.swift'] = sha(tableText);
const dropped = Object.fromEntries(files.map((f) => [f, JSON.parse(fs.readFileSync(path.join(OUT, f), 'utf8')).droppedHan]).filter(([, n]) => n !== undefined));
fs.writeFileSync(path.join(OUT, 'meta.json'), `${JSON.stringify({
  engine: { name: 'JavaScriptCore (system ICU)', os: execFileSync('sw_vers', ['-productVersion'], { encoding: 'utf8' }).trim() },
  droppedHan: dropped,
  sources: sourceHashes(),
  files: fileHashes,
}, null, 1)}\n`);

let total = 0;
for (const f of [...files, 'meta.json']) {
  const n = fs.statSync(path.join(OUT, f)).size; total += n;
  const ms = timings[f.replace('.json', '')];
  console.log(`${f.padEnd(16)} ${(n / 1024).toFixed(0).padStart(6)} KB${ms ? `  ${(ms / 1000).toFixed(1)} s` : ''}`);
}
console.log(`${'total'.padEnd(16)} ${(total / 1024).toFixed(0).padStart(6)} KB; ideograph texts left out: ${JSON.stringify(dropped)}`);

if (CHECK) {
  const stale = [...files, 'meta.json'].filter((f) => !fs.existsSync(path.join(TARGET, f))
    || fs.readFileSync(path.join(TARGET, f), 'utf8') !== fs.readFileSync(path.join(OUT, f), 'utf8'));
  fs.rmSync(OUT, { recursive: true, force: true });
  if (stale.length) { console.error(`make-fixtures: out of date: ${stale.join(', ')} (run node ios/tools/fixtures/make-fixtures.mjs)`); process.exit(1); }
  if (process.exitCode) process.exit(process.exitCode);
  console.log('make-fixtures: up to date');
}
