// The one door to the model. Any OpenAI-compatible chat/completions endpoint.
// The key stays here; the browser never sees it, and there is no open chat endpoint:
// only the two fixed jobs in oracle.js, each with a fixed prompt and a checked JSON answer.

export function createLlm(cfg, log = () => {}) {
  const configured = Boolean(cfg.baseUrl && cfg.apiKey);
  // Dropped for good if the model turns it down.
  let effort = cfg.reasoningEffort || '';

  async function chatJSON({ system, user, maxTokens = 500 }) {
    if (!configured) return { ok: false, reason: 'off' };
    const t0 = Date.now();
    try {
      const res = await fetch(`${cfg.baseUrl}/chat/completions`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', authorization: `Bearer ${cfg.apiKey}` },
        body: JSON.stringify({
          model: cfg.model,
          messages: [{ role: 'system', content: system }, { role: 'user', content: user }],
          max_tokens: maxTokens,
          response_format: { type: 'json_object' },
          // For reasoning models: how long to think. Short jobs need little.
          ...(effort ? { reasoning_effort: effort } : {}),
        }),
        signal: AbortSignal.timeout(cfg.timeoutMs),
      });
      const ms = Date.now() - t0;
      if (res.status === 400 && effort) {
        log(`model ${cfg.model} turned down reasoning_effort=${effort}; asking again without it`);
        effort = '';
        return chatJSON({ system, user, maxTokens });
      }
      if (!res.ok) {
        log(`model ${cfg.model} http ${res.status} after ${ms}ms`);
        return { ok: false, reason: `http ${res.status}` };
      }
      const body = await res.json();
      const data = extractJson(body?.choices?.[0]?.message?.content);
      const u = body?.usage || {};
      const tokens = `in=${u.prompt_tokens ?? '?'} out=${u.completion_tokens ?? '?'}`;
      log(`model ${cfg.model} ${data ? 'ok' : 'unparseable'} ${ms}ms ${tokens}`);
      return data ? { ok: true, data, ms, usage: u } : { ok: false, reason: 'unparseable' };
    } catch (e) {
      const reason = e?.name === 'TimeoutError' ? 'timeout' : 'network';
      log(`model ${cfg.model} ${reason} after ${Date.now() - t0}ms`);
      return { ok: false, reason };
    }
  }

  return { configured, model: cfg.model, chatJSON };
}

/** The first JSON object in a reply, with or without code fences. */
export function extractJson(text) {
  if (typeof text !== 'string') return null;
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    const v = JSON.parse(text.slice(start, end + 1));
    return v && typeof v === 'object' && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}
