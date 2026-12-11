// The real server inside the walk process (architecture.md 5.3 step 2), built the way probe/fixtures.mjs builds it:
// createApp on 127.0.0.1 with an in-memory store, a stand-in model (or none), the repo's stand-in App Store, and one
// invite with 10,000 seats. It reads the walk's Date (loader.mjs), so its day windows agree with the walk. Never a real
// host, never a real model.
//
// The walk's `server` object means here what it means to FakeServer (review 1210-B 1):
//   model      null: none. "fake": server/test/helpers fakeLlm. "down": every job fails ({ok:false, reason:'timeout'}),
//              so the server gives the prewritten line. "crisis": every job answers with is_crisis. "probe": the
//              restate asks its question whenever the server may ask one (no probe answered, nothing rejected yet),
//              otherwise the fake model's line. Any other value is refused.
//   freeLamps  the starting balance (store.js counts one free lamp; the wallet the app sees is moved by the difference).
//   gift       the preview gift (PREVIEW_FREE_LAMPS) stays open, as FakeServer's `giftOpen`.
//   script     web walks only: fields by model job ("restate", "reading"), merged over every answer of that job the
//              stand-in model gives, so a walk can take a route, an act or a remedy the fake model never gives (C-22).
//              The tape carries the answers, so the Swift replay needs nothing; FakeServer has no script, so an ios walk
//              carries none (WalkTests onlyAWebWalkScriptsTheModel).

import http from 'node:http';
import { X509Certificate } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { join } from 'node:path';

/** The provider name every walk's notice shows: a neutral stand-in (R21). */
export const PROVIDER = 'Example Model Co';

export async function startServer(repo, config) {
  const imp = (p) => import(pathToFileURL(join(repo, p)).href);
  const { openStore } = await imp('server/src/store.js');
  const { createApp, newInviteCode } = await imp('server/src/app.js');
  const { configFrom } = await imp('server/src/config.js');
  const { createIap } = await imp('server/src/iap.js');
  const { testStore } = await imp('server/test/helpers/apple.js');
  const { fakeLlm } = await imp('server/test/helpers/server.js');

  const ai = config.ai !== false && config.model !== null;
  if (!ai && config.script != null) throw new Error('server.script: the walk has no model to script');
  const llm = ai ? scripted(standIn(config.model ?? 'fake', fakeLlm), config.script)
    : { configured: false, model: null, calls: 0, async chatJSON() { return { ok: false, reason: 'off' }; } };
  const apple = testStore();
  const iap = config.purchases === false ? undefined
    : createIap({ bundleId: 'app.test.stillburn', roots: [new X509Certificate(apple.rootDer)] });
  const store = openStore(':memory:');
  const free = config.freeLamps ?? 1;
  if (!Number.isInteger(free) || free < 0) throw new Error(`server.freeLamps ${JSON.stringify(config.freeLamps)}: a count of lamps`);
  // Every balance the app sees or the server checks goes through store.wallet (app.js); only a refund reads the
  // store's own, and no web walk refunds.
  const wallet = store.wallet;
  store.wallet = (userId) => {
    const w = wallet(userId);
    return { ...w, free, balance: w.balance - w.free + free };
  };
  const cfg = configFrom({
    PREVIEW_FREE_LAMPS: '1',
    LLM_PROVIDER_NAME: config.provider ?? PROVIDER,
    PRINT_INVITE: '0',
  });
  const server = http.createServer(createApp({ store, llm, cfg, iap, log: () => {} }));
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const { code } = store.createInvite({ code: newInviteCode(), maxUses: 10000 });
  return {
    base: `http://127.0.0.1:${server.address().port}`,
    invite: code,
    store,
    llm,
    apple,
    close: () => new Promise((r) => server.close(r)),
  };
}

/** The question the stand-in model asks under "probe": FakeServer's. */
export const PROBE = { question: 'Is it the work, or the way it is seen?', options: ['The work', 'The way it is seen', 'Both'] };

/** The stand-in model a walk names: the same answers FakeServer gives under the same name. */
function standIn(name, fakeLlm) {
  if (name === 'fake') return fakeLlm();
  const fake = fakeLlm();
  const answer = {
    down: async () => ({ ok: false, reason: 'timeout' }),
    crisis: async (args) => {
      const r = await fake.chatJSON(args);
      return { ok: true, data: { ...r.data, is_crisis: true } };
    },
    probe: async (args) => {
      const r = await fake.chatJSON(args);
      return args.job === 'restate' ? { ok: true, data: { ...r.data, need_more: true, probe: PROBE } } : r;
    },
  }[name];
  if (!answer) throw new Error(`server.model ${JSON.stringify(name)}: not a stand-in model (null, "fake", "down", "crisis" or "probe")`);
  const llm = { configured: true, model: 'fake', calls: 0, async chatJSON(args) { llm.calls++; return answer(args); } };
  return llm;
}

/** The model jobs a walk's script may name (server/src/oracle.js). */
const JOBS = ['restate', 'reading'];

/** server.script over a stand-in model: each job's fields merged over the data of each answer it gives (C-22). */
function scripted(llm, script) {
  if (script == null) return llm;
  const plain = (o) => o !== null && typeof o === 'object' && !Array.isArray(o);
  if (!plain(script)) throw new Error(`server.script ${JSON.stringify(script)}: fields by model job`);
  for (const [job, fields] of Object.entries(script)) {
    if (!JOBS.includes(job)) throw new Error(`server.script.${job}: not a model job (${JOBS.join(' or ')})`);
    if (!plain(fields)) throw new Error(`server.script.${job}: an object of fields`);
  }
  const inner = llm.chatJSON.bind(llm);
  llm.chatJSON = async (args) => {
    const r = await inner(args);
    const fields = script[args.job];
    return fields && r.ok ? { ...r, data: { ...r.data, ...fields } } : r;
  };
  return llm;
}
