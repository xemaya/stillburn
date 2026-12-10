// Stillburn's server. Run from the repository root:
//   node --disable-warning=ExperimentalWarning server/src/server.js
// See server/README.md.

import http from 'node:http';
import { networkInterfaces } from 'node:os';
import { configFrom, loadDotEnv } from './config.js';
import { openStore } from './store.js';
import { createLlm } from './llm.js';
import { createApp, newInviteCode } from './app.js';
import { createIap, loadRoots } from './iap.js';

loadDotEnv();
const cfg = configFrom();
const log = (msg) => console.log(`${new Date().toISOString().slice(11, 19)} ${msg}`);

const store = openStore(cfg.dbPath);
const llm = createLlm(cfg.llm, log);
let roots = [];
try {
  roots = loadRoots(cfg.iap.rootCaPaths);
} catch (e) {
  log(`APPLE_ROOT_CA_PATH could not be read (${e.code || e.message}): purchases are off`);
}
const iap = createIap({ bundleId: cfg.iap.bundleId, roots, environments: cfg.iap.environments });
const server = http.createServer(createApp({ store, llm, cfg, log, iap }));
server.headersTimeout = 20_000;
server.requestTimeout = 30_000;

server.listen(cfg.port, cfg.host, () => {
  log(`Stillburn on port ${cfg.port}, model ${llm.configured ? cfg.llm.model : 'off (prewritten lines only)'}`);
  if (llm.configured && !cfg.llm.providerName) {
    log('LLM_PROVIDER_NAME is not set: the notice before her words go to the model shows a placeholder');
  }
  log(iap.configured ? `purchases on for ${cfg.iap.bundleId} (${cfg.iap.environments.join(', ')})`
    : 'purchases off: set APPLE_BUNDLE_ID and APPLE_ROOT_CA_PATH');
  if (cfg.previewFreeLamps) log('PREVIEW_FREE_LAMPS=1: a lamp is given when she has none (preview only)');
  if (!cfg.printInvite) return;
  const invite = store.openInvite() || store.createInvite({ code: newInviteCode(), label: 'dev', maxUses: 25 });
  const hosts = ['localhost'];
  if (cfg.host === '0.0.0.0') {
    for (const list of Object.values(networkInterfaces())) {
      for (const a of list || []) if (a.family === 'IPv4' && !a.internal) hosts.push(a.address);
    }
  }
  log(`invitation ${invite.code} (${invite.uses ?? 0}/${invite.max_uses ?? invite.maxUses} used)`);
  for (const h of hosts) log(`  http://${h}:${cfg.port}/?i=${invite.code}`);
});

function shutdown() {
  server.close(() => {
    store.close();
    process.exit(0);
  });
  setTimeout(() => process.exit(0), 2000).unref();
}
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
