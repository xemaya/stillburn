// The walk's network (architecture.md 5.3 steps 2, 5 and 6): the web's fetch, sent to the in-process server with a
// cookie jar of its own; the transcript's `event` and `api` lines; the count of requests in flight, which the run loop
// waits on (the Swift ledger's part); and the tape of every request with its answer.
//
// Requests go one at a time, in the order the web makes them. Virtual time stands still while any is in flight, so
// this changes no stage time; it only makes the order of the `api` lines, the server's ids and the tape the same on
// every run (`--check`).
//
// Lines: `event <name> <k=v ...>` when the web posts /api/event (props sorted by key, as Flow.event writes them), and
// `api <METHOD> <path>[ <canonical body>] -> <status>` when the answer has come, as WalkRunner writes RequestLog
// entries. The canonical body is the JSON sent, keys sorted at every level and null members left out; the invite code
// is written `<invite>` (the Swift runner joins with that literal). Ids stay raw here: Transcript.render numbers them.

const UUID = /[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/g;
const ACCT = /("appAccountToken":")[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"/g;
const JWS = /eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g;

function sortDeep(v) {
  if (Array.isArray(v)) return v.map(sortDeep);
  if (v && typeof v === 'object') {
    const o = {};
    for (const k of Object.keys(v).sort()) {
      if (v[k] === null || v[k] === undefined) continue;
      o[k] = sortDeep(v[k]);
    }
    return o;
  }
  return v;
}

/** JSON with keys sorted at every level and null members left out (TapeAPI writes the same from a Swift request). */
export const canonicalJSON = (v) => JSON.stringify(sortDeep(v));

/** `k=v` as Flow.event writes a prop: numbers as JS writes them, booleans as true/false, words as they are. */
const word = (v) => (typeof v === 'boolean' ? (v ? 'true' : 'false') : String(v));

/**
 * The tape's own numbering of ids and signed transactions, by first appearance over the whole tape (requests and
 * answers in order). TapeAPI hands out a fixed UUID for each `<id:n>` and reads them back the same way. The account's
 * token is `<acct>` and the invite code `<invite>` (5.3 step 6).
 */
export function tapeNormaliser(invite) {
  const ids = new Map();
  const jws = new Map();
  return (s) => {
    if (s == null) return s;
    let out = invite ? s.split(invite).join('<invite>') : s;
    out = out.replace(ACCT, '$1<acct>"');
    out = out.replace(JWS, (m) => {
      if (!jws.has(m)) jws.set(m, jws.size + 1);
      return `<jws:${jws.get(m)}>`;
    });
    return out.replace(UUID, (m) => {
      const k = m.toLowerCase();
      if (!ids.has(k)) ids.set(k, ids.size + 1);
      return `<id:${ids.get(k)}>`;
    });
  };
}

/**
 * The fetch the web modules get. `faults` (5.1): `{call, delayMs}` holds the answer to the named call back in walk
 * time; `{call, status}` answers it with that status, and `{"error": error}` as its body when `error` is given;
 * `{call, offline: true}` fails the fetch as a lost network does (a TypeError, no answer: the tape says `offline`).
 * `call` is the last part of the path (`reading`). Each fault is used once.
 */
export function createNet({ base, invite, log, clock, faults = [] }) {
  const realFetch = globalThis.fetch;
  const jar = new Map();
  const calls = [];
  let chain = Promise.resolve();
  const net = { inflight: 0, calls, fetch: null };

  const cookieOf = () => [...jar].map(([k, v]) => `${k}=${v}`).join('; ');
  const keep = (headers) => {
    const all = typeof headers.getSetCookie === 'function' ? headers.getSetCookie() : [];
    for (const sc of all) {
      const [pair, ...attrs] = sc.split(';');
      const i = pair.indexOf('=');
      const name = pair.slice(0, i).trim();
      const value = pair.slice(i + 1).trim();
      const gone = !value || attrs.some((a) => /^\s*max-age\s*=\s*0\s*$/i.test(a))
        || attrs.some((a) => /^\s*expires\s*=/i.test(a) && Date.parse(a.split('=').slice(1).join('=')) < Date.parse('2000-01-01'));
      if (gone) jar.delete(name);
      else jar.set(name, value);
    }
  };

  net.fetch = (input, init = {}) => {
    const url = new URL(typeof input === 'string' ? input : input.url, base);
    const method = String(init.method || 'GET').toUpperCase();
    const path = url.pathname + url.search;
    const raw = init.body == null ? null : String(init.body);
    let parsed = null;
    if (raw != null) {
      try { parsed = JSON.parse(raw); } catch { parsed = undefined; }
    }
    const body = raw == null ? null : (parsed === undefined ? raw : canonicalJSON(parsed));
    const shown = body == null || !invite ? body : body.split(invite).join('<invite>');
    if (method === 'POST' && url.pathname === '/api/event' && parsed && typeof parsed === 'object') {
      const props = parsed.props && typeof parsed.props === 'object' ? parsed.props : {};
      const kv = Object.keys(props).sort().map((k) => `${k}=${word(props[k])}`);
      log(['event', String(parsed.name), ...kv].join(' '));
    }
    const call = url.pathname.split('/').filter(Boolean).pop();
    const fault = faults.find((f) => f.call === call && !f.used);
    if (fault) fault.used = true;
    net.inflight += 1;
    const run = chain.then(async () => {
      const headers = new Headers(init.headers || {});
      if (jar.size) headers.set('cookie', cookieOf());
      let status;
      let text;
      let type = 'application/json';
      if (fault && fault.offline) {
        calls.push({ method, path, body: shown, status: 0, response: null, offline: true });
        // Marked, so the walk knows a boot that throws it met the walk's own fault (walk.mjs).
        throw Object.assign(new TypeError('Failed to fetch'), { walkOffline: true });
      }
      if (fault && fault.status) {
        status = fault.status;
        text = fault.error ? JSON.stringify({ error: fault.error }) : '';
      } else {
        const res = await realFetch(url, { method, headers, body: raw ?? undefined });
        keep(res.headers);
        status = res.status;
        text = await res.text();
        type = res.headers.get('content-type') || type;
      }
      let json = null;
      try { json = text ? JSON.parse(text) : null; } catch { json = text; }
      // A late answer says how late (review 1210-B 2): TapeAPI holds it back as long on the stage clock.
      calls.push({ method, path, body: shown, status, response: json, ...(fault && fault.delayMs ? { delayMs: fault.delayMs } : {}) });
      return { status, text, type, line: `api ${method} ${path}${shown != null ? ` ${shown}` : ''} -> ${status}` };
    });
    chain = run.catch(() => {});
    return run.then(async (r) => {
      if (fault && fault.delayMs) {
        // Held back in walk time: the request is done, so the clock may move while the web waits.
        net.inflight -= 1;
        await new Promise((resolve) => clock.setTimeout(resolve, fault.delayMs));
        net.inflight += 1;
      }
      log(r.line);
      net.inflight -= 1;
      return new Response(r.text === '' ? null : r.text, { status: r.status, headers: { 'content-type': r.type } });
    }, (e) => {
      net.inflight -= 1;
      throw e;
    });
  };

  /** The tape (5.3 step 6): every call in order, ids numbered by the tape's own first appearance. */
  net.tape = (header) => {
    const norm = tapeNormaliser(invite);
    return {
      ...header,
      calls: calls.map((c) => {
        const body = norm(c.body);
        const response = c.response == null ? null : JSON.parse(norm(canonicalJSON(c.response)));
        const call = { method: c.method, path: c.path, body, status: c.status, response };
        if (c.offline) call.offline = true;
        if (c.delayMs) call.delayMs = c.delayMs;
        return call;
      }),
    };
  };
  return net;
}
