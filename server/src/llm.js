// The one door to the model. Any OpenAI-compatible chat/completions endpoint.
// The key stays here; the browser never sees it, and there is no open chat endpoint:
// only the fixed jobs in oracle.js, each with a fixed prompt, a JSON schema, and checks.
//
// Every call:
// - asks for structured output against the job's schema (json_schema, strict). A model that turns
//   that down is asked for a plain JSON object instead, from then on. Either way the answer is checked
//   against the schema here, so nothing off-shape gets through;
// - is tried once more, after a short pause, on a network error, 429 or 5xx, if there is time left
//   (the whole call, retries included, stays inside the timeout);
// - is logged by job, prompt version, outcome, time and tokens. Never the words, the key or the address.

const LOCAL_ONLY = new Set(['minLength', 'maxLength', 'minimum', 'maximum', 'minItems', 'maxItems']);

export function createLlm(cfg, log = () => {}) {
  const configured = Boolean(cfg.baseUrl && cfg.apiKey);
  // Each is dropped for good if the model turns it down.
  let effort = cfg.reasoningEffort || '';
  let structured = cfg.structured !== false;
  const say = (job, version, msg) => log(`model ${cfg.model} ${job}${version ? `@${version}` : ''} ${msg}`);

  async function chatJSON({ job = 'job', version = '', system, user, schema = null, maxTokens = 500 }) {
    if (!configured) return { ok: false, reason: 'off' };
    const t0 = Date.now();
    const deadline = t0 + cfg.timeoutMs;
    let tries = 0;
    let retried = false;

    for (;;) {
      const left = deadline - Date.now();
      if (left < 400) {
        say(job, version, `timeout after ${Date.now() - t0}ms`);
        return { ok: false, reason: 'timeout' };
      }
      tries++;
      const body = {
        model: cfg.model,
        messages: [{ role: 'system', content: system }, { role: 'user', content: user }],
        max_tokens: maxTokens,
        response_format: structured && schema
          ? { type: 'json_schema', json_schema: { name: job.replace(/[^a-zA-Z0-9_-]/g, '_'), strict: true, schema: wireSchema(schema) } }
          : { type: 'json_object' },
        // For reasoning models: how long to think. Short jobs need little.
        ...(effort ? { reasoning_effort: effort } : {}),
      };

      let res;
      try {
        res = await fetch(`${cfg.baseUrl}/chat/completions`, {
          method: 'POST',
          headers: { 'content-type': 'application/json', authorization: `Bearer ${cfg.apiKey}` },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(left),
        });
      } catch (e) {
        const reason = e?.name === 'TimeoutError' ? 'timeout' : 'network';
        if (reason === 'network' && !retried && deadline - Date.now() > 1500) {
          retried = true;
          await sleep(pause());
          continue;
        }
        say(job, version, `${reason} after ${Date.now() - t0}ms`);
        return { ok: false, reason };
      }

      if (res.status === 400) {
        // Read the complaint only to see which option was turned down. It is never logged.
        const complaint = (await res.text().catch(() => '')).slice(0, 2000).toLowerCase();
        if (effort && /reasoning/.test(complaint)) {
          say(job, version, `turned down reasoning_effort=${effort}; asking again without it`);
          effort = '';
          continue;
        }
        if (structured && schema && /response_format|json_schema|schema|strict/.test(complaint)) {
          say(job, version, 'turned down json_schema; asking for a plain JSON object from now on');
          structured = false;
          continue;
        }
        if (effort) {
          say(job, version, `turned down reasoning_effort=${effort}; asking again without it`);
          effort = '';
          continue;
        }
        if (structured && schema) {
          say(job, version, 'turned down json_schema; asking for a plain JSON object from now on');
          structured = false;
          continue;
        }
        say(job, version, `http 400 after ${Date.now() - t0}ms`);
        return { ok: false, reason: 'http 400' };
      }

      if ((res.status === 429 || res.status >= 500) && !retried && deadline - Date.now() > 1500) {
        retried = true;
        const after = Number(res.headers.get('retry-after'));
        await res.body?.cancel().catch(() => {});
        await sleep(Math.min(Number.isFinite(after) && after > 0 ? after * 1000 : pause(), deadline - Date.now() - 1000));
        continue;
      }
      if (!res.ok) {
        await res.body?.cancel().catch(() => {});
        say(job, version, `http ${res.status} after ${Date.now() - t0}ms`);
        return { ok: false, reason: `http ${res.status}` };
      }

      const reply = await res.json().catch(() => null);
      const ms = Date.now() - t0;
      const usage = reply?.usage || {};
      const tokens = `in=${usage.prompt_tokens ?? '?'} out=${usage.completion_tokens ?? '?'}${tries > 1 ? ` tries=${tries}` : ''}`;
      const data = extractJson(reply?.choices?.[0]?.message?.content);
      if (!data) {
        say(job, version, `unparseable ${ms}ms ${tokens}`);
        return { ok: false, reason: 'unparseable' };
      }
      const errors = schema ? validate(schema, data) : [];
      if (errors.length) {
        say(job, version, `off-schema (${errors[0]}) ${ms}ms ${tokens}`);
        return { ok: false, reason: 'schema' };
      }
      say(job, version, `ok ${ms}ms ${tokens}`);
      return { ok: true, data, ms, usage };
    }
  }

  return { configured, model: cfg.model, chatJSON };
}

const sleep = (ms) => new Promise((r) => setTimeout(r, Math.max(0, ms)));
const pause = () => 300 + Math.floor(Math.random() * 400);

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

/** The schema as sent: without the limits that only this side checks (not every provider takes them). */
export function wireSchema(schema) {
  if (Array.isArray(schema)) return schema.map(wireSchema);
  if (!schema || typeof schema !== 'object') return schema;
  const out = {};
  for (const [k, v] of Object.entries(schema)) {
    if (LOCAL_ONLY.has(k)) continue;
    out[k] = k === 'enum' || k === 'required' ? v : wireSchema(v);
  }
  return out;
}

const typeOf = (v) => (v === null ? 'null' : Array.isArray(v) ? 'array' : Number.isInteger(v) ? 'integer' : typeof v);

/**
 * Check a value against the small part of JSON Schema the jobs use: type (one or several), enum, anyOf,
 * object properties and required, array items, and the length and range limits. Extra properties are
 * ignored; nothing reads them. Returns what is wrong, by path, never quoting the value.
 */
export function validate(schema, value, path = '$') {
  if (schema.anyOf) {
    return schema.anyOf.some((s) => validate(s, value, path).length === 0) ? [] : [`${path}: matches no option`];
  }
  const errors = [];
  const t = typeOf(value);
  if (schema.type) {
    const types = Array.isArray(schema.type) ? schema.type : [schema.type];
    const fits = types.includes(t) || (t === 'integer' && types.includes('number'));
    if (!fits) return [`${path}: should be ${types.join(' or ')}`];
  }
  if (schema.enum && !schema.enum.includes(value)) return [`${path}: not one of the allowed values`];
  if (t === 'string') {
    if (schema.maxLength != null && value.length > schema.maxLength) errors.push(`${path}: too long`);
    if (schema.minLength != null && value.length < schema.minLength) errors.push(`${path}: too short`);
  }
  if (t === 'integer' || t === 'number') {
    if (schema.minimum != null && value < schema.minimum) errors.push(`${path}: below the minimum`);
    if (schema.maximum != null && value > schema.maximum) errors.push(`${path}: above the maximum`);
  }
  if (t === 'array') {
    if (schema.minItems != null && value.length < schema.minItems) errors.push(`${path}: too few items`);
    if (schema.maxItems != null && value.length > schema.maxItems) errors.push(`${path}: too many items`);
    if (schema.items) value.forEach((v, i) => errors.push(...validate(schema.items, v, `${path}[${i}]`)));
  }
  if (t === 'object') {
    for (const k of schema.required || []) if (!(k in value)) errors.push(`${path}.${k}: missing`);
    for (const [k, s] of Object.entries(schema.properties || {})) {
      if (k in value) errors.push(...validate(s, value[k], `${path}.${k}`));
    }
  }
  return errors;
}
