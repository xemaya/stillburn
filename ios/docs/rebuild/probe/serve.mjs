// The real app handler on a local port, in-memory store, no model, preview gift on.
// Records the headers each request arrived with, so the native client's requests can be checked.
import http from 'node:http';
import { appendFileSync, writeFileSync } from 'node:fs';
const [REPO, LOG, INFO] = process.argv.slice(2);
const { openStore } = await import(`${REPO}/server/src/store.js`);
const { createApp, newInviteCode } = await import(`${REPO}/server/src/app.js`);
const { configFrom } = await import(`${REPO}/server/src/config.js`);
const store = openStore(':memory:');
const llm = { configured: false, model: 'off', async chatJSON() { return { ok: false, reason: 'off' }; } };
const app = createApp({ store, llm, cfg: configFrom({ PREVIEW_FREE_LAMPS: '1' }) });
const server = http.createServer((req, res) => {
  const h = req.headers;
  appendFileSync(LOG, JSON.stringify({ m: req.method, p: req.url, origin: h.origin ?? null, ua: h['user-agent'] ?? null,
    ct: h['content-type'] ?? null, bearer: typeof h.authorization === 'string', cookie: typeof h.cookie === 'string' }) + '\n');
  return app(req, res);
});
server.listen(0, 'localhost', () => {
  const code = store.createInvite({ code: newInviteCode(), maxUses: 3 }).code;
  writeFileSync(INFO, JSON.stringify({ port: server.address().port, invite: code }));
});
setTimeout(() => process.exit(0), 120_000).unref();
