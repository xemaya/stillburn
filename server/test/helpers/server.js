// A server of its own on a free port, for one test file: its own store (or one passed in, to start
// a second server on the same accounts), a stand-in model, and a fetch that carries a cookie.

import http from 'node:http';
import { openStore } from '../../src/store.js';
import { createApp, newInviteCode } from '../../src/app.js';
import { configFrom } from '../../src/config.js';
import { civilOf, dayKey } from '../../../web/js/rules.js';
import { AI_NOTICE } from '../../../web/js/copy.js';

export const today = () => dayKey(civilOf(new Date(), 0));

/** A model that always answers, and counts how often it was asked. */
export function fakeLlm() {
  const llm = {
    configured: true,
    model: 'fake',
    calls: 0,
    async chatJSON({ job }) {
      llm.calls++;
      if (job === 'restate') {
        return { ok: true, data: {
          line: 'The one above you takes your work into rooms you are not in, and you have gone quiet.',
          need_more: false, probe: null, decline: 'none', route: 'knot', act: null, occasion: false,
          occasion_in_days: null, is_crisis: false,
        } };
      }
      return { ok: true, data: { focus: 'on your project', line: 'Your work went up the stairs under another name, and it is not the measure of you.', remedy: 'burn', emotion: 'anger', is_crisis: false } };
    },
  };
  return llm;
}

export async function startServer({ env = {}, llm = fakeLlm(), store = openStore(':memory:'), iap } = {}) {
  const cfg = configFrom(env);
  const server = http.createServer(createApp({ store, llm, cfg, iap }));
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;

  async function call(path, { method = 'POST', body, cookie, headers = {} } = {}) {
    const res = await fetch(base + path, {
      method,
      headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(cookie ? { cookie } : {}), ...headers },
      body: body ? JSON.stringify(body) : undefined,
    });
    const text = await res.text();
    return { status: res.status, body: text ? JSON.parse(text) : null, setCookie: res.headers.get('set-cookie') };
  }

  return {
    base, store, cfg, llm, call,
    /** A new anonymous account, by an invitation of its own. Resolves with its cookie. */
    async join() {
      const { code } = store.createInvite({ code: newInviteCode(), maxUses: 1 });
      const r = await call('/api/session', { body: { invite: code } });
      return r.setCookie.split(';')[0];
    },
    agree: (cookie, ai = true, health = true) =>
      call('/api/consent', { body: { version: AI_NOTICE.version, ai, health }, cookie }),
    restate: (cookie, text = 'The one above me takes my work into meetings as his.') =>
      call('/api/restate', { body: { door: 'work', shadow: 'above', text, today: today() }, cookie }),
    close: () => new Promise((r) => server.close(r)),
  };
}
