// The server, and what stays on this phone.

async function post(path, body) {
  const res = await fetch(path, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    credentials: 'same-origin',
    body: JSON.stringify(body || {}),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const err = new Error(data.error || `http ${res.status}`);
    err.status = res.status;
    err.code = data.error;
    throw err;
  }
  return data;
}

let me = null;

export const api = {
  /**
   * The account: its notice and her answer, its lamps. Kept for account.get() too. Null only when the server says
   * there is none (401); a server that can't be reached, or answers otherwise, throws.
   */
  async me() {
    const res = await fetch('/api/me', { credentials: 'same-origin' });
    if (res.status === 401) return (me = null);
    if (!res.ok) {
      const err = new Error(`http ${res.status}`);
      err.status = res.status;
      throw err;
    }
    me = await res.json();
    return me;
  },
  session: (invite) => post('/api/session', { invite }),
  consent: async (p) => {
    const r = await post('/api/consent', p);
    if (me) me.consent = r.consent;
    return r;
  },
  profile: (p) => post('/api/profile', p),
  restate: (p) => post('/api/restate', p),
  reading: (p) => post('/api/reading', p),
  lamp: (p) => post('/api/lamp', p),
  tend: (p) => post('/api/lamp/tend', p),
  close: (p) => post('/api/lamp/close', p),
  /** In the web preview only, when the server allows it: the next lamp, given. */
  gift: () => post('/api/lamp/gift', {}),
  event: (name, props) => post('/api/event', { name, props }).catch(() => {}),
  /** Delete the account and every row the server keeps for it. Already gone counts as done. */
  async deleteAccount() {
    try {
      await post('/api/account/delete', { confirm: 'delete' });
    } catch (e) {
      if (e.status !== 401) throw e;
    }
    me = null;
  },
};

/** The account as last fetched, without asking the server again. */
export const account = { get: () => me };

// The birth date, the words of the matter and the reading stay here, in this browser only.
const KEY = 'stillburn.v1';

export const local = {
  get() {
    try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; }
  },
  set(patch) {
    const v = { ...local.get(), ...patch };
    localStorage.setItem(KEY, JSON.stringify(v));
    return v;
  },
  clear: () => localStorage.removeItem(KEY),
};
