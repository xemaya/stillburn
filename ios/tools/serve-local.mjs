#!/usr/bin/env node
// The real Stillburn server on 127.0.0.1, for the native app's live tests (ios/docs/rebuild/architecture.md 8.4).
//
//   node ios/tools/serve-local.mjs --repo <repo> --info <file> [--model fake|off] [--free-lamps 1] [--port 0]
//                                  [--at <yyyy-MM-ddTHH:mm:ssZ>] [--gift] [--log]
//   node ios/tools/serve-local.mjs --wait <file>
//
// It imports the server's own modules and changes none: createApp, openStore, configFrom, createIap and createLlm
// from server/src; the stand-in App Store (testStore) from server/test/helpers/apple.js; the stand-in model (fakeLlm)
// from server/test/helpers/server.js. It listens on 127.0.0.1 only, on a free port unless --port, with:
// - a temporary database, removed on exit, and the server's day kept in UTC (TZ=UTC);
// - the session limit raised, since every live test joins from 127.0.0.1. The restate and reading limits stay the
//   server's own, so ConformanceTests' limits case holds live as it does on FakeServer;
// - one invitation with 10,000 seats;
// - purchases checked against the stand-in App Store, for the test bundle id app.test.stillburn;
// - --model fake: the stand-in model; --model off: no model, so the prewritten lines;
// - --free-lamps <n>: what every account starts with, as a walk's `server.freeLamps` says (FakeServer counts it so).
//   The default is the server's own FREE_LAMPS (1), and then the store is left as it is. Any other count is read
//   through the store's wallet, its `free` and `balance` moved by the difference (never below 0): with 0, the first
//   lamp is refused (402) until one is bought (F14). A refund still takes back what the store's own count calls unlit;
//   no live walk refunds;
// - --at <instant>: the server's clock starts at that UTC instant, a walk's start, and runs on from there, so its day
//   and its two-day windows (a lamp's sealedDay) are the walk's whatever today is. Only what Date says moves; timers
//   keep real time. Without it, the server's clock is the real one;
// - --gift: the preview gift (PREVIEW_FREE_LAMPS);
// - --log: the server's line for each request (errors are always shown).
// A second port on 127.0.0.1 signs test transactions with the stand-in App Store:
//   POST /mint {productId, appAccountToken, transactionId?, bend?} -> {signedTransaction, transactionId}
// `bend` makes a transaction the server must refuse: bundle, environment, product, quantity, root (another stand-in
// store's chain) or signature (its signature broken). Once both ports answer it writes the info file,
// {base, invite, mint, model, freeLamps, at}: where it is and what it serves, local values only, never committed, removed
// on exit. test.sh --live runs one per server configuration the live walks ask for, each with its own info file.
// --wait polls the info file and /api/health for at most 20 s, and exits 0 once the server answers.

import http from 'node:http';
import { X509Certificate } from 'node:crypto';
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const BUNDLE = 'app.test.stillburn';
const SEATS = 10_000;
const LOOPBACK = '127.0.0.1';

const opts = parse(process.argv.slice(2));
if (opts.wait) await wait(opts.wait);
else await serve(opts);

function parse(argv) {
  const out = { model: 'fake', port: '0', freeLamps: null, at: null, gift: false, log: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--gift' || a === '--log') out[a.slice(2)] = true;
    else if (['--repo', '--info', '--model', '--port', '--wait', '--free-lamps', '--at'].includes(a)) {
      if (argv[i + 1] === undefined) fail(`${a} needs a value`);
      out[a === '--free-lamps' ? 'freeLamps' : a.slice(2)] = argv[++i];
    } else fail(`unknown argument ${a}`);
  }
  return out;
}

function fail(message, code = 2) {
  process.stderr.write(`serve-local: ${message}\n`);
  process.exit(code);
}

// ---------------------------------------------------------------- --wait

async function wait(file) {
  const until = Date.now() + 20_000;
  let last = 'no info file yet';
  while (Date.now() < until) {
    try {
      const base = new URL(JSON.parse(readFileSync(file, 'utf8')).base);
      if (base.hostname !== LOOPBACK) fail(`the info file names ${base.hostname}, not the loopback`);
      const res = await fetch(new URL('/api/health', base), { signal: AbortSignal.timeout(2000) });
      if (res.ok) process.exit(0);
      last = `health answered ${res.status}`;
    } catch (e) {
      last = e.code || e.message;
    }
    await new Promise((r) => setTimeout(r, 200));
  }
  fail(`the server did not answer within 20 s (${last})`, 1);
}

// ---------------------------------------------------------------- the clock

/**
 * The server's clock from `at` on (--at): Date, made or asked with no argument, says `at` plus the real time since
 * now. Set before the server's modules load, so the server, its store and the stand-in App Store (its certificates and
 * signed dates) all keep the same time.
 */
function startClockAt(at) {
  const Real = Date;
  const offset = Real.parse(at) - Real.now();
  globalThis.Date = class extends Real {
    constructor(...args) {
      if (args.length === 0) super(Real.now() + offset);
      else super(...args);
    }

    static now() { return Real.now() + offset; }
  };
}

// ---------------------------------------------------------------- the server

async function serve({ repo, info, model, port, freeLamps: free, at, gift, log: verbose }) {
  if (!info) fail('--info <file> is required');
  if (model !== 'fake' && model !== 'off') fail(`--model is fake or off, not ${model}`);
  if (!/^\d{1,5}$/.test(port)) fail(`--port is a number, not ${port}`);
  if (free !== null && !/^\d{1,2}$/.test(free)) fail(`--free-lamps is a count of lamps, not ${free}`);
  if (at !== null && !(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(at) && Number.isFinite(Date.parse(at)))) {
    fail(`--at is a UTC instant like 2026-12-11T02:30:00Z, not ${at}`);
  }
  if (at !== null) startClockAt(at);
  // The server's day is the civil date in its own zone: UTC here, whatever this Mac's zone is.
  process.env.TZ = 'UTC';
  const root = resolve(repo || join(dirname(fileURLToPath(import.meta.url)), '..', '..'));
  const load = (path) => import(pathToFileURL(join(root, path)).href);
  const [{ createApp, newInviteCode }, { openStore, FREE_LAMPS }, { configFrom }, { createIap }, { createLlm },
    { testStore }, { fakeLlm }] = await Promise.all([
    load('server/src/app.js'), load('server/src/store.js'), load('server/src/config.js'), load('server/src/iap.js'),
    load('server/src/llm.js'), load('server/test/helpers/apple.js'), load('server/test/helpers/server.js'),
  ]);

  rmSync(info, { force: true });
  const dir = mkdtempSync(join(tmpdir(), 'stillburn-live-'));
  const store = openStore(join(dir, 'live.db'));
  const freeLamps = free === null ? FREE_LAMPS : Number(free);
  if (freeLamps !== FREE_LAMPS) {
    // What every account starts with, other than the server's own FREE_LAMPS: app.js reads the balance only through
    // store.wallet, so the count is moved there.
    const wallet = store.wallet;
    store.wallet = (userId) => {
      const w = wallet(userId);
      return { ...w, free: freeLamps, balance: Math.max(0, w.balance - w.free + freeLamps) };
    };
  }
  const servers = [];
  let ended = false;
  const end = () => {
    if (ended) return;
    ended = true;
    for (const s of servers) s.close();
    try { store.close(); } catch { /* closed already */ }
    rmSync(dir, { recursive: true, force: true });
    rmSync(info, { force: true });
  };
  process.on('exit', end);
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(signal, () => process.exit(0));

  // The configuration is given here, in-process: server/.env and this shell's variables are not read.
  const cfg = configFrom({
    HOST: LOOPBACK, PORT: port, DB_PATH: join(dir, 'live.db'), PRINT_INVITE: '0',
    APPLE_BUNDLE_ID: BUNDLE, APPLE_ENVIRONMENTS: 'Production,Sandbox', PREVIEW_FREE_LAMPS: gift ? '1' : '0',
    LIMIT_SESSIONS: String(SEATS), LLM_PROVIDER_NAME: 'Example Model Co',
  });
  const say = (line) => process.stdout.write(`serve-local: ${line}\n`);
  const log = (line) => { if (verbose || !/^(GET|POST|PUT|DELETE) /.test(line)) say(line); };
  const apple = testStore();
  const iap = createIap({ bundleId: BUNDLE, roots: [new X509Certificate(apple.rootDer)], environments: cfg.iap.environments });
  const llm = model === 'fake' ? fakeLlm() : createLlm(cfg.llm, log);

  const app = http.createServer(createApp({ store, llm, cfg, log, iap }));
  app.headersTimeout = 20_000;
  app.requestTimeout = 30_000;
  const mint = http.createServer(minter(apple, testStore));
  servers.push(app, mint);
  const base = await listen(app, cfg.port);
  const mintBase = await listen(mint, 0);
  const invite = store.createInvite({ code: newInviteCode(), label: 'live', maxUses: SEATS });
  const served = { base, invite: invite.code, mint: `${mintBase}/mint`, model, freeLamps, at };
  writeFileSync(`${info}.tmp`, `${JSON.stringify(served, null, 2)}\n`);
  renameSync(`${info}.tmp`, info);
  say(`up, model ${model}, ${freeLamps} free lamp${freeLamps === 1 ? '' : 's'}${gift ? ', gift on' : ''}`
    + `${at ? `, clock from ${at}` : ''}; `
    + 'the info file has the addresses and the invitation');
}

function listen(server, port) {
  return new Promise((ok, no) => {
    server.once('error', no);
    server.listen(Number(port), LOOPBACK, () => ok(`http://127.0.0.1:${server.address().port}`));
  });
}

// ---------------------------------------------------------------- the mint

/** POST /mint: a transaction signed by the stand-in App Store, as StoreKit would hand it to the app. */
function minter(apple, testStore) {
  let stranger = null;
  return async (req, res) => {
    const send = (status, value) => {
      res.writeHead(status, { 'content-type': 'application/json' });
      res.end(JSON.stringify(value));
    };
    if (req.method !== 'POST' || req.url !== '/mint') return send(404, { error: 'not found' });
    let body;
    try {
      body = JSON.parse((await read(req)) || '{}');
    } catch {
      return send(400, { error: 'bad json' });
    }
    const { productId = 'stillburn.lamp.one', appAccountToken = null, transactionId, bend = null } = body;
    const fields = { productId };
    if (appAccountToken) fields.token = String(appAccountToken);
    if (transactionId !== undefined && transactionId !== null) {
      if (!/^\d{1,30}$/.test(String(transactionId))) return send(400, { error: 'transactionId' });
      fields.transactionId = String(transactionId);
      fields.originalTransactionId = String(transactionId);
    }
    switch (bend) {
      case null: case 'root': case 'signature': break;
      case 'bundle': fields.bundleId = 'app.test.other'; break;
      case 'environment': fields.environment = 'Xcode'; break;
      case 'product': fields.productId = 'stillburn.lamp.nine'; break;
      case 'quantity': fields.quantity = 11; break;
      default: return send(400, { error: `bend ${bend}` });
    }
    const from = bend === 'root' ? (stranger ??= testStore()) : apple;
    let signed = from.transaction(fields);
    if (bend === 'signature') signed = broken(signed);
    return send(200, { signedTransaction: signed, transactionId: from.payloadOf(signed).transactionId });
  };
}

/** The same JWS with its signature's first byte flipped. */
function broken(jws) {
  const [head, body, sig] = jws.split('.');
  const bytes = Buffer.from(sig, 'base64url');
  bytes[0] ^= 0xff;
  return `${head}.${body}.${bytes.toString('base64url')}`;
}

function read(req) {
  return new Promise((ok, no) => {
    let text = '';
    req.setEncoding('utf8');
    req.on('data', (chunk) => {
      text += chunk;
      if (text.length > 10_000) {
        no(new Error('too large'));
        req.destroy();
      }
    });
    req.on('end', () => ok(text));
    req.on('error', no);
  });
}
