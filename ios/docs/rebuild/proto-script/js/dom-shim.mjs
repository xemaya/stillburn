// Minimal DOM + virtual time, enough to run web/js scripts headlessly in Node 22 and record a
// transcript in the same format as the Swift ScriptedRun. Prototype for design-script.md.

export const clock = { now: 0 };
export const transcript = [];
const pad = (t) => String(Math.round(t)).padStart(7, ' ');
export const log = (text) => transcript.push(`${pad(clock.now)}  ${text}`);

// ---- virtual timers ------------------------------------------------------------------------
const timers = new Map();
let seq = 0;
globalThis.setTimeout = (fn, ms = 0, ...a) => { const id = ++seq; timers.set(id, { at: clock.now + Math.max(0, +ms || 0), seq: id, fn: () => fn(...a) }); return id; };
globalThis.clearTimeout = (id) => { timers.delete(id); };
globalThis.setInterval = (fn, ms = 0) => {
  const id = ++seq;
  const t = { at: clock.now + ms, seq: id };
  t.fn = () => { t.at = clock.now + ms; timers.set(id, t); fn(); };
  timers.set(id, t);
  return id;
};
globalThis.clearInterval = globalThis.clearTimeout;
const rafs = new Map();
globalThis.requestAnimationFrame = (fn) => { const id = ++seq; rafs.set(id, fn); return id; };
globalThis.cancelAnimationFrame = (id) => { rafs.delete(id); };
Object.defineProperty(globalThis, 'performance', { value: { now: () => clock.now }, configurable: true, writable: true });

export function nextTimer() {
  let best = null;
  for (const t of timers.values()) if (!best || t.at < best.at || (t.at === best.at && t.seq < best.seq)) best = t;
  return best;
}
/** Fire one timer at its time, then one animation frame. */
export function fire(t) {
  timers.delete(t.seq);
  clock.now = Math.max(clock.now, t.at);
  t.fn();
  const fns = [...rafs.values()];
  rafs.clear();
  for (const f of fns) f(clock.now);
}
/** Let promise chains run to their next timer or event. */
export async function settle() { for (let i = 0; i < 6; i++) await new Promise((r) => setImmediate(r)); }

// ---- DOM -----------------------------------------------------------------------------------
const canvasCtx = new Proxy({}, { get: (o, k) => (k in o ? o[k] : () => ({ addColorStop() {} })), set: (o, k, v) => { o[k] = v; return true; } });

class Node {
  constructor() { this.parentNode = null; this.childNodes = []; }
  append(...cs) { for (const c of cs) this.insertBefore(typeof c === 'string' ? new Text(c) : c, null); }
  insertBefore(n, ref) {
    n.remove();
    const i = ref ? this.childNodes.indexOf(ref) : -1;
    n.parentNode = this;
    this.childNodes.splice(i < 0 ? this.childNodes.length : i, 0, n);
    attached(n);
    return n;
  }
  remove() { const p = this.parentNode; if (!p) return; p.childNodes.splice(p.childNodes.indexOf(this), 1); this.parentNode = null; }
  replaceWith(n) { const p = this.parentNode; if (!p) return; p.insertBefore(n, this); this.remove(); }
  get textContent() { return this.childNodes.map((c) => c.textContent).join(''); }
  set textContent(v) { this.childNodes = []; if (v !== '' && v != null) this.append(String(v)); }
  contains(n) { for (let x = n; x; x = x.parentNode) if (x === this) return true; return false; }
  get isConnected() { let x = this; while (x.parentNode) x = x.parentNode; return x === document; }
}
class Text extends Node { constructor(t) { super(); this.data = t; } get textContent() { return this.data; } }
globalThis.Node = Node;

const matches = (el, sel) => {
  const [tag, ...cls] = sel.split('.');
  return (!tag || el.localName === tag) && cls.every((c) => el._cls.includes(c));
};

class Element extends Node {
  constructor(tag) {
    super();
    this.localName = tag;
    this.tagName = tag.toUpperCase();
    this.attrs = {};
    this.listeners = {};
    this._cls = [];
    const el = this;
    this.classList = {
      add: (...c) => { for (const x of c) if (!el._cls.includes(x)) { el._cls.push(x); classAdded(el, x); } },
      remove: (...c) => { el._cls = el._cls.filter((x) => !c.includes(x)); },
      contains: (c) => el._cls.includes(c),
      toggle: (c, on) => { const has = el._cls.includes(c); if (on ?? !has) el.classList.add(c); else el.classList.remove(c); },
    };
    this.style = new Proxy({ setProperty() {} }, {
      set: (o, k, v) => {
        o[k] = v;
        const m = k === 'transition' && /^opacity (\d+)ms/.exec(v);
        if (m && el.parentNode?._cls?.includes('screen')) log(`vanish ${head(el)} ${m[1]}`);
        return true;
      },
    });
  }
  get className() { return this._cls.join(' '); }
  set className(v) { this._cls = String(v).split(/\s+/).filter(Boolean); }
  get children() { return this.childNodes.filter((c) => c instanceof Element); }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  getAttribute(k) { return this.attrs[k] ?? null; }
  removeAttribute(k) { delete this.attrs[k]; }
  addEventListener(type, fn, opts) { (this.listeners[type] ||= []).push({ fn, once: !!(opts && opts.once) }); }
  removeEventListener(type, fn) { const l = this.listeners[type]; if (l) this.listeners[type] = l.filter((x) => x.fn !== fn); }
  dispatch(type, init = {}) {
    const ev = { type, target: this, preventDefault() {}, stopPropagation() {}, pointerId: 1, clientX: 0, clientY: 0, ...init };
    for (let x = this; x instanceof Element || x === document; x = x.parentNode) {
      for (const h of [...(x.listeners?.[type] || [])]) {
        if (h.once) x.removeEventListener(type, h.fn);
        h.fn.call(x, ev);
      }
      if (x === document) break;
    }
    return ev;
  }
  click() { if (!this.disabled) this.dispatch('click'); }
  closest(sel) {
    const any = sel.split(',').map((s) => s.trim());
    for (let x = this; x instanceof Element; x = x.parentNode) if (any.some((s) => matches(x, s))) return x;
    return null;
  }
  querySelector(sel) {
    const walk = (n) => { for (const c of n.children) { if (matches(c, sel)) return c; const f = walk(c); if (f) return f; } return null; };
    return walk(this) || (this._html ? new Element('span') : null);   // inside fixed SVG strings
  }
  querySelectorAll(sel) { const out = []; const walk = (n) => { for (const c of n.children) { if (matches(c, sel)) out.push(c); walk(c); } }; walk(this); return out; }
  getBoundingClientRect() { return { left: 0, top: 0, width: 402, height: 874, right: 402, bottom: 874, x: 0, y: 0 }; }
  get clientWidth() { return 402; }
  get clientHeight() { return 874; }
  set innerHTML(v) { this._html = v; this.childNodes = []; }
  get innerHTML() { return this._html || ''; }
  focus() { document.activeElement = this; }
  blur() {}
  setPointerCapture() {}
  releasePointerCapture() {}
  setSelectionRange() {}
  getContext() { return canvasCtx; }
  toBlob(cb) { cb(new Blob(['png'], { type: 'image/png' })); }
}

const body = new Element('body');
const stage = new Element('div');
stage.attrs.id = 'stage';
export const document = {
  listeners: {},
  body,
  activeElement: null,
  hidden: false,
  fonts: { load: async () => [], ready: Promise.resolve() },
  createElement: (t) => new Element(t),
  createElementNS: (_ns, t) => new Element(t),
  createTextNode: (t) => new Text(t),
  getElementById: (id) => (id === 'stage' ? stage : null),
  addEventListener(type, fn) { (this.listeners[type] ||= []).push({ fn }); },
  removeEventListener(type, fn) { const l = this.listeners[type]; if (l) this.listeners[type] = l.filter((x) => x.fn !== fn); },
};
body.parentNode = document;
body.append(stage);
globalThis.document = document;
globalThis.window = globalThis;
globalThis.devicePixelRatio = 2;
globalThis.innerWidth = 402;
globalThis.innerHeight = 874;
globalThis.matchMedia = () => ({ matches: false, addEventListener() {} });
globalThis.location = { search: '', pathname: '/', replace() {}, reload() {} };
globalThis.history = { replaceState() {} };
globalThis.addEventListener = () => {};
const store = new Map();
globalThis.localStorage = { getItem: (k) => store.get(k) ?? null, setItem: (k, v) => store.set(k, String(v)), removeItem: (k) => store.delete(k) };
// navigator is a getter in Node 22; extend it instead of replacing it.
Object.defineProperty(globalThis, 'navigator', { value: { ...globalThis.navigator, share: undefined, canShare: () => false }, configurable: true });

// ---- the transcript: what the Swift Content.signature records ------------------------------
export function head(n) {
  const c = n._cls.filter((x) => !['on', 'fade', 'in'].includes(x));
  if (n.localName === 'p') return `p.${c.join('.')}`;
  if (c[0] === 'note') return `div.note${c.includes('plain') ? '.plain' : ''}`;
  return `${n.localName}.${c[0]}`;
}
function sig(n) {
  const c = n._cls;
  if (c.includes('screen')) return `screen ${c.filter((x) => x !== 'screen' && x !== 'in')[0] || 'centred'}`;
  if (n.localName === 'p') return `+ ${head(n)} "${n.textContent.trim()}"`;
  if (c.includes('doors')) return `+ div.doors [${n.children.map((b) => b.textContent + (b._cls.includes('lit') ? '*' : '')).join(' ')}]`;
  if (c.includes('cards')) return `+ div.cards [${n.children.map((b) => b.textContent).join(' | ')}]`;
  if (c.includes('corner')) return '+ button.corner';
  return `+ ${head(n)} "${n.textContent}"`;
}
function attached(n) {
  if (!(n instanceof Element) || !n.isConnected) return;
  const p = n.parentNode;
  if (p === stage || p._cls?.includes('screen')) log(sig(n));
}
function classAdded(el, c) {
  if ((c === 'on' || c === 'chosen') && !el._cls.includes('hint') && el.isConnected && el.parentNode?._cls?.includes('screen')) log(`${c} #${head(el)}`);
}
export { stage, Element };
