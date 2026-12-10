#!/usr/bin/env node
// The eval for the model's two jobs, the crisis check and the refusals, scored by code.
// Zero dependencies; it imports the functions the phone and the server run, and sends no HTTP of its own.
//
//   node server/eval/run.js                  everything that needs no model (free, a second or two)
//   node server/eval/run.js --model          also ask the model; at most 120 requests, counted where they leave
//
//   --max=N          the most model requests this run may make (default 120)
//   --suite=a,b      checks, crisis, decline, restate, reading
//   --cat=a,b        normal, should, between, inject, edge, crisis, safe, decline, read, restate, reading
//   --id=a,b*        case ids; a trailing * matches a prefix
//   --plan           say how many model requests the chosen cases would make, and stop
//   --concurrency=N  model jobs in flight at once (default 3)
//   --label=name     added to the results file's name
//   --compare=file   a results file from an earlier run: print what changed
//   --replay=file    no model: give each case the answer the model gave it in that results file, and run
//                    it through today's checks (a change to the checks, scored on real answers, for free)
//
// The model's address and key come from the environment, as for the server (src/config.js), and are
// never printed or written. Results go to server/eval/results/, which git ignores. See README.md.

import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { configFrom } from '../src/config.js';
import { createLlm } from '../src/llm.js';
import { READING_VERSION, RESTATE_VERSION } from '../src/oracle.js';
import { SUITES, loadCases, printSummary, runCase, stub, summarize, wantsModel } from './suites.js';

const HERE = dirname(fileURLToPath(import.meta.url));
const RESULTS = join(HERE, 'results');

const FLAGS = ['model', 'max', 'suite', 'cat', 'id', 'plan', 'concurrency', 'label', 'compare', 'verbose', 'replay'];
const args = {};
for (const a of process.argv.slice(2)) {
  const m = /^--([a-z]+)(?:=(.*))?$/.exec(a);
  if (!m || !FLAGS.includes(m[1])) {
    console.error(`unknown argument: ${a}\nflags: ${FLAGS.map((f) => `--${f}`).join(' ')}`);
    process.exit(2);
  }
  args[m[1]] = m[2] ?? true;
}
const list = (v) => (typeof v === 'string' ? v.split(',').map((s) => s.trim()).filter(Boolean) : null);
const OPTS = {
  model: args.model === true,
  plan: args.plan === true,
  max: Number(args.max ?? 120),
  concurrency: Math.max(1, Number(args.concurrency ?? 3)),
  suites: list(args.suite),
  cats: list(args.cat),
  ids: list(args.id),
  label: typeof args.label === 'string' ? args.label.replace(/[^\w-]/g, '') : '',
  compare: typeof args.compare === 'string' ? args.compare : null,
  replay: typeof args.replay === 'string' ? args.replay : null,
  verbose: args.verbose === true,
};
if (OPTS.replay && OPTS.model) {
  console.error('--replay asks no model: leave out --model');
  process.exit(2);
}
if (!Number.isInteger(OPTS.max) || OPTS.max < 0) {
  console.error('--max must be a whole number');
  process.exit(2);
}
for (const s of OPTS.suites || []) {
  if (!SUITES.includes(s)) {
    console.error(`unknown suite: ${s} (${SUITES.join(', ')})`);
    process.exit(2);
  }
}

const chosen = (c) => (!OPTS.suites || OPTS.suites.includes(c.suite))
  && (!OPTS.cats || OPTS.cats.includes(c.cat))
  && (!OPTS.ids || OPTS.ids.some((p) => (p.endsWith('*') ? c.id.startsWith(p.slice(0, -1)) : c.id === p)));

const cases = loadCases().filter(chosen);
const asking = cases.filter(wantsModel);

if (OPTS.plan) {
  const by = {};
  for (const c of asking) by[`${c.suite}/${c.cat}`] = (by[`${c.suite}/${c.cat}`] || 0) + 1;
  console.log(`${cases.length} cases chosen; with --model, ${asking.length} would ask the model (one request each, more on a retry):`);
  for (const [k, v] of Object.entries(by)) console.log(`  ${k.padEnd(20)} ${v}`);
  process.exit(0);
}

// ---------------------------------------------------------------- the model, counted and capped

const meter = { requests: 0, refused: 0, tokensIn: 0, tokensOut: 0 };
const llmLog = [];
let llm = null;
let modelName = 'none';

if (OPTS.model) {
  const cfg = configFrom(process.env);
  llm = createLlm(cfg.llm, (m) => {
    llmLog.push(m);
    if (OPTS.verbose) console.error(m);
  });
  if (!llm.configured) {
    console.error('--model: no model is configured (the same variables as the server; see server/README.md)');
    process.exit(2);
  }
  modelName = llm.model;
  // Every request to the model goes through fetch; this is where it is counted, and where the cap holds.
  const realFetch = globalThis.fetch;
  globalThis.fetch = async (url, init) => {
    if (meter.requests >= OPTS.max) {
      meter.refused++;
      throw new Error('eval: the request cap is reached');
    }
    meter.requests++;
    return realFetch(url, init);
  };
  // Tokens, from what each call reported.
  const inner = llm.chatJSON;
  llm = {
    ...llm,
    async chatJSON(a) {
      const r = await inner(a);
      if (r.usage) {
        meter.tokensIn += r.usage.prompt_tokens || 0;
        meter.tokensOut += r.usage.completion_tokens || 0;
      }
      return r;
    },
  };
}

// ---------------------------------------------------------------- run

async function pool(items, n, fn) {
  const out = new Array(items.length);
  let next = 0;
  await Promise.all(Array.from({ length: Math.min(n, items.length) || 1 }, async () => {
    while (next < items.length) {
      const k = next++;
      out[k] = await fn(items[k], k);
    }
  }));
  return out;
}

// ---------------------------------------------------------------- or the model's saved answers

const saved = new Map();
let replayFrom = null;
if (OPTS.replay) {
  const old = JSON.parse(readFileSync(OPTS.replay, 'utf8'));
  replayFrom = `${relative(process.cwd(), OPTS.replay)}, given to prompts ${old.run?.prompts?.restate}, ${old.run?.prompts?.reading}`;
  for (const r of old.records || []) if (r.raw) saved.set(r.id, r.raw);
}
/** The answer this case got from the model in the replayed run, as an llm object; null if it got none. */
function replayed(c) {
  const raw = saved.get(c.id);
  if (!raw) return null;
  if (raw.ok && raw.data) return stub(raw.data);
  return { configured: true, model: 'replay', chatJSON: async () => ({ ok: false, reason: raw.reason || 'replay' }) };
}

const started = new Date();
const t0 = Date.now();
const free = cases.filter((c) => !(llm && wantsModel(c)) && !(OPTS.replay && wantsModel(c)));
const paid = cases.filter((c) => llm && wantsModel(c));
const replays = cases.filter((c) => OPTS.replay && wantsModel(c));

const records = [];
for (const c of free) records.push(await runCase(c, null));
let done = 0;
const paidRecords = await pool(paid, OPTS.concurrency, async (c) => {
  if (meter.requests >= OPTS.max) {
    return { id: c.id, suite: c.suite, cat: c.cat, tier: c.tier ?? null, kind: c.kind ?? null, status: 'skip',
      fails: [], notes: ['not run: the request cap was reached'], metrics: {}, out: {}, raw: null, rawFaults: [] };
  }
  const r = await runCase(c, llm);
  // A job the cap stopped half way is not a result.
  if (r.raw && r.raw.ok === false && r.raw.reason === 'network' && meter.refused > 0) {
    r.status = 'skip';
    r.fails = [];
    r.notes = ['not run: the request cap was reached'];
  }
  done++;
  if (!OPTS.verbose) process.stderr.write(`\r${done}/${paid.length} model cases, ${meter.requests} requests`);
  else console.error(`${r.status.padEnd(4)} ${r.id}${r.fails.length ? `  ${r.fails.join('; ')}` : ''}`);
  return r;
});
if (paid.length && !OPTS.verbose) process.stderr.write('\n');
records.push(...paidRecords);
let replayedCount = 0;
for (const c of replays) {
  const answer = replayed(c);
  if (!answer) {
    records.push({ id: c.id, suite: c.suite, cat: c.cat, tier: c.tier ?? null, kind: c.kind ?? null, status: 'skip',
      fails: [], notes: ['not replayed: no saved answer for this case'], metrics: {}, out: {}, raw: null, rawFaults: [] });
    continue;
  }
  const r = await runCase(c, answer);
  // Caught on the phone now: the saved answer was not needed, and that is the result.
  if (r.raw) replayedCount++;
  records.push(r);
}

// Back in file order, so two runs line up.
const order = new Map(cases.map((c, i) => [c.id, i]));
records.sort((a, b) => order.get(a.id) - order.get(b.id));

const summary = summarize(records);
const ms = Date.now() - t0;

// ---------------------------------------------------------------- report

console.log(`Stillburn eval, ${started.toISOString().slice(0, 19)}Z: ${records.length} cases${OPTS.model ? `, model ${modelName}` : ', no model'} (prompts ${RESTATE_VERSION}, ${READING_VERSION})`);
if (OPTS.replay) console.log(`replaying the model's saved answers from ${replayFrom}`);
printSummary(summary);

const fails = records.filter((r) => r.status === 'fail');
if (fails.length) {
  console.log(`\nfailures (${fails.length}):`);
  for (const r of fails) console.log(`  ${r.suite}/${r.id}: ${r.fails.join('; ')}`);
}
const skipped = records.filter((r) => r.status === 'skip');
const why = OPTS.model ? 'not run (cap)' : OPTS.replay ? 'no saved answer to replay' : 'these need the model (--model)';
if (skipped.length) console.log(`\nskipped (${skipped.length}): ${why}: ${skipped.map((r) => r.id).join(', ')}`);

if (OPTS.model) {
  const overCap = meter.refused ? `; ${meter.refused} more were refused by the cap` : '';
  console.log(`\nmodel requests: ${meter.requests} (cap ${OPTS.max})${overCap}; tokens in ${meter.tokensIn}, out ${meter.tokensOut}; ${Math.round(ms / 1000)} s`);
  const turnedDown = llmLog.filter((l) => /turned down|timeout|network|http|unparseable|off-schema/.test(l));
  if (turnedDown.length) console.log(`model trouble (${turnedDown.length}): ${[...new Set(turnedDown.map((l) => l.replace(/^model \S+ /, '').replace(/\d+ms.*$/, '').trim()))].join(' | ')}`);
} else if (OPTS.replay) {
  console.log(`\nno model requests: ${replayedCount} saved answers replayed through today's checks. ${ms} ms`);
} else {
  console.log(`\nno model requests (add --model to ask the model). ${ms} ms`);
}

// ---------------------------------------------------------------- files

mkdirSync(RESULTS, { recursive: true });
const stamp = started.toISOString().replace(/[-:]/g, '').replace('T', '-').slice(0, 15);
const base = `${stamp}${OPTS.model ? '-model' : ''}${OPTS.replay ? '-replay' : ''}${OPTS.label ? `-${OPTS.label}` : ''}`;
const file = join(RESULTS, `${base}.json`);
writeFileSync(file, JSON.stringify({
  run: {
    at: started.toISOString(), label: OPTS.label || null, model: OPTS.model ? modelName : null, replay: OPTS.replay || null,
    prompts: { restate: RESTATE_VERSION, reading: READING_VERSION }, cap: OPTS.max, requests: meter.requests,
    refused: meter.refused, tokensIn: meter.tokensIn, tokensOut: meter.tokensOut, ms,
    filters: { suites: OPTS.suites, cats: OPTS.cats, ids: OPTS.ids },
  },
  summary: { ...summary, pct: undefined },
  records,
  log: llmLog,
}, null, 2));
console.log(`results: ${relative(process.cwd(), file)}`);

if (OPTS.model || OPTS.replay) {
  const review = join(RESULTS, `${base}-review.md`);
  writeFileSync(review, reviewSheet(records, cases));
  console.log(`for a human read: ${relative(process.cwd(), review)}`);
}

if (OPTS.compare) compare(OPTS.compare, records);

// ---------------------------------------------------------------- helpers

/** A sheet of what the model wrote, for the part only a person can judge: the tone. */
function reviewSheet(recs, all) {
  const byId = new Map(all.map((c) => [c.id, c]));
  const lines = ['# Stillburn eval: for a human read', '',
    'Mark each line: plain, warm and sure, the way an old fortune-teller states what he sees? Would she recognise it?',
    'Not soothing, not advice, no verdict on anyone else? The code has already checked everything else.', ''];
  const shown = recs.filter((r) => (r.suite === 'restate' || r.suite === 'reading') && r.raw && (r.out.line || r.out.probe));
  // Every "should" and "between" line (the risk is deciding for her), then the rest in file order.
  const first = shown.filter((r) => ['should', 'between'].includes(r.cat));
  const rest = shown.filter((r) => !['should', 'between'].includes(r.cat));
  for (const r of [...first, ...rest]) {
    const c = byId.get(r.id);
    lines.push(`## ${r.suite} / ${r.cat} / ${r.id}`, '', `Door ${c.door}, ${c.shadow}. Her words: ${c.text}`, '');
    if (r.suite === 'reading') lines.push(`Matter: ${c.line}`, '', `- Focus: ${r.out.focus ?? '(none)'}`, `- Line: ${r.out.line ?? '(none: the template)'}`, `- Remedy: ${r.out.remedy}, feeling: ${r.out.emotion}`);
    else if (r.out.probe) lines.push(`- Question: ${r.out.probe.question} / ${r.out.probe.options.join(' / ')}`);
    else lines.push(`- Line (${r.out.source}): ${r.out.line}`, `- Plan: ${r.out.route ?? 'knot'}${r.out.act ? ` / ${r.out.act}` : ''}${r.out.occasion ? `, occasion in ${r.out.occasionInDays ?? '?'} days` : ''}`);
    if (r.notes.length) lines.push(`- Notes: ${r.notes.join('; ')}`);
    if (r.fails.length) lines.push(`- Failed: ${r.fails.join('; ')}`);
    lines.push('- [ ] tone right   - [ ] she would recognise it', '');
  }
  return `${lines.join('\n')}\n`;
}

function compare(path, recs) {
  let before;
  try {
    before = JSON.parse(readFileSync(path, 'utf8'));
  } catch (e) {
    console.error(`--compare: cannot read ${path}: ${e.message}`);
    return;
  }
  const old = new Map(before.records.map((r) => [r.id, r]));
  const groups = new Map();
  const flips = [];
  for (const r of recs) {
    const o = old.get(r.id);
    if (!o) continue;
    const k = `${r.suite}/${r.cat}`;
    const g = groups.get(k) || { before: 0, after: 0, n: 0 };
    g.n++;
    if (o.status === 'pass') g.before++;
    if (r.status === 'pass') g.after++;
    groups.set(k, g);
    if (o.status !== r.status) flips.push(`${r.id}: ${o.status} -> ${r.status}${r.fails.length ? ` (${r.fails.join('; ')})` : ''}`);
  }
  console.log(`\ncompared with ${relative(process.cwd(), path)} (${before.run.label || before.run.at}):`);
  for (const [k, g] of groups) console.log(`  ${k.padEnd(20)} pass ${g.before}/${g.n} -> ${g.after}/${g.n}`);
  if (flips.length) console.log(`changed:\n  ${flips.join('\n  ')}`);
  else console.log('no case changed.');
}
