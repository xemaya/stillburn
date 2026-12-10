import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const SERVER_DIR = join(dirname(fileURLToPath(import.meta.url)), '..');
export const REPO_DIR = join(SERVER_DIR, '..');
export const WEB_DIR = join(REPO_DIR, 'web');
export const IOS_RESOURCES = join(REPO_DIR, 'ios', 'StillburnKit', 'Sources', 'StillburnKit', 'Resources');

/** Read server/.env if there is one. Values already in the environment win. */
export function loadDotEnv(path = join(SERVER_DIR, '.env')) {
  if (!existsSync(path)) return;
  for (const raw of readFileSync(path, 'utf8').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const i = line.indexOf('=');
    if (i < 1) continue;
    const key = line.slice(0, i).trim();
    let value = line.slice(i + 1).trim();
    if (/^(['"]).*\1$/.test(value)) value = value.slice(1, -1);
    if (!(key in process.env)) process.env[key] = value;
  }
}

export function configFrom(env = process.env) {
  return {
    port: Number(env.PORT || 5280),
    host: env.HOST || '127.0.0.1',
    dbPath: env.DB_PATH || join(SERVER_DIR, 'data', 'stillburn.db'),
    // Behind HTTPS, set COOKIE_SECURE=1. Behind a proxy that sets X-Forwarded-For, TRUST_PROXY=1.
    cookieSecure: env.COOKIE_SECURE === '1',
    trustProxy: env.TRUST_PROXY === '1',
    printInvite: env.PRINT_INVITE !== '0',
    llm: {
      // Any OpenAI-compatible endpoint. On this Mac the router's variables are used.
      baseUrl: (env.LLM_BASE_URL || env.OPENAIROUTER_BASE_URL || '').replace(/\/+$/, ''),
      apiKey: env.LLM_API_KEY || env.OPENAIROUTER_API_KEY || '',
      model: env.LLM_MODEL || 'gpt-6.2-sol',
      // The company named on the notice she agrees to before her words go to the model (doc 04 §6 item 9).
      // Not set: the notice shows a placeholder, and the server says so at start.
      providerName: (env.LLM_PROVIDER_NAME || '').trim(),
      // For reasoning models. 'low' took the restatement from 7.7 s to 2.8 s on gpt-6.2-sol (2026-12-08)
      // with no loss in the wording. Set it empty to send nothing.
      reasoningEffort: env.LLM_REASONING_EFFORT ?? 'low',
      timeoutMs: Number(env.LLM_TIMEOUT_MS || 15000),
      dailyCap: Number(env.LLM_DAILY_CAP || 600), // model calls a day for everyone; templates after that
    },
    // Lamps bought in the app (server/src/iap.js). Without a bundle ID and a trusted root, purchases are off.
    iap: {
      // The app's Bundle ID as registered with Apple; a transaction for any other app is refused.
      bundleId: (env.APPLE_BUNDLE_ID || '').trim(),
      // Apple Root CA - G3 (PEM or DER), downloaded from Apple and checked by hand. Comma-separated for more than one.
      rootCaPaths: (env.APPLE_ROOT_CA_PATH || '').split(',').map((s) => s.trim()).filter(Boolean),
      // App Review buys in the sandbox, so both are accepted unless this says otherwise.
      environments: (env.APPLE_ENVIRONMENTS || 'Production,Sandbox').split(',').map((s) => s.trim()).filter(Boolean),
    },
    // The web preview has no App Store. With PREVIEW_FREE_LAMPS=1 the next lamp is given, once she has none.
    // Never in production.
    previewFreeLamps: env.PREVIEW_FREE_LAMPS === '1',
    limits: {
      restatePerDay: Number(env.LIMIT_RESTATE || 40),
      readingPerDay: Number(env.LIMIT_READING || 12),
      sessionsPerHourPerIp: Number(env.LIMIT_SESSIONS || 20),
    },
  };
}
