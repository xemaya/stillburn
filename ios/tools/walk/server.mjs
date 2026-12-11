// The real server inside the walk process (architecture.md 5.3 step 2), built the way probe/fixtures.mjs builds it:
// createApp on 127.0.0.1 with an in-memory store, the stand-in model from server/test/helpers (or none), the repo's
// stand-in App Store, and one invite with 10,000 seats. It reads the walk's Date (loader.mjs), so its day windows
// agree with the walk. Never a real host, never a real model.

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
  const llm = ai ? fakeLlm() : { configured: false, model: null, calls: 0, async chatJSON() { return { ok: false, reason: 'off' }; } };
  const apple = testStore();
  const iap = config.purchases === false ? undefined
    : createIap({ bundleId: 'app.test.stillburn', roots: [new X509Certificate(apple.rootDer)] });
  const store = openStore(':memory:');
  const cfg = configFrom({
    PREVIEW_FREE_LAMPS: config.freeLamps ? '1' : '0',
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
