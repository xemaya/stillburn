// The DOM the web modules run on, and the transcript it writes (architecture.md 5.3 step 3, 5.4), grown from
// docs/rebuild/proto-script/js/dom-shim.mjs. It writes the lines the Swift Stage writes for the same moment:
//
//   screen <classes>     a section.screen put in #stage (its classes but `screen` and `in`, or `centred`)
//   + <signature>        an item put on a live screen: a child of the screen, of a region (div.slot, div.below, the main
//                        screen's div.home-words) or of an open sheet's div.sheet-in. Items are numbered #1, #2, ... in
//                        order of appearance on their screen; a region is not an item. A hint is an item but writes its
//                        own line (ui hooks)
//   <class> #n           a class added to an item after it appeared ("unset <class> #n" for one taken off)
//   update #n <sig>      an item whose signature changed in place (its text, its parts)
//   remove #n            an item taken off a live screen, unless ui.js vanish() already wrote `vanish #n <ms>`
//   sheet open <kind> / sheet close
//
// Signatures follow Content.signature where the web element has a Content case, and otherwise describe the element
// as it is: `tag.classes "text"` for a leaf, `tag.classes [child | child]` for a group.
//
// Geometry is fake but exact: every element's box is 1 x 1 at x = 100000 * its uid, y = 0, so a point made from an
// element's box (ui.js centreOf, fx.js pointOf, mark.js) says which element it was made from and where in it, with no
// rounding (`pointAt`). A ring's star k is the point x = ring + 1000 + k.

const BOX = 100000;
const STAR = 1000;
const STATE_CLASSES = ['on', 'in'];
const PHONE_ORDER = ['v', 'warm', 'chart', 'invited', 'lamp', 'past'];
export const PHONE_KEY = 'stillburn.v1';

/** ui.js sentences(): the say() split. */
export const sentences = (t) => (t.match(/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g) || [t]).map((s) => s.trim()).filter(Boolean);

/** JSON with sorted keys, the comparison form of a stored value. */
export function canon(v) {
  if (Array.isArray(v)) return `[${v.map(canon).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v).sort().filter((k) => v[k] !== undefined).map((k) => `${JSON.stringify(k)}:${canon(v[k])}`).join(',')}}`;
  }
  return JSON.stringify(v);
}

export function createShim({ log, noticeVersion }) {
  let uid = 0;
  const byUid = new Map();
  /** Screens and sheets whose items are numbered: { el, appeared, kind } keyed by the container element. */
  const containers = new Map();
  const hooks = { attached: [], listener: [] };

  // ---------------------------------------------------------------- nodes

  class Node {
    constructor() {
      this.parentNode = null;
      this.childNodes = [];
      this._uid = ++uid;
      byUid.set(this._uid, this);
    }
    get parentElement() { return this.parentNode instanceof Element ? this.parentNode : null; }
    get firstChild() { return this.childNodes[0] || null; }
    get lastChild() { return this.childNodes[this.childNodes.length - 1] || null; }
    get nextSibling() {
      const p = this.parentNode;
      if (!p || !p.childNodes) return null;
      return p.childNodes[p.childNodes.indexOf(this) + 1] || null;
    }
    append(...cs) { for (const c of cs) this.insertBefore(typeof c === 'string' ? new Text(c) : c, null); }
    appendChild(c) { this.insertBefore(c, null); return c; }
    prepend(...cs) { const first = this.childNodes[0] || null; for (const c of cs) this.insertBefore(typeof c === 'string' ? new Text(c) : c, first); }
    insertBefore(n, ref) {
      if (n.parentNode) n._detach(true);
      const i = ref ? this.childNodes.indexOf(ref) : -1;
      n.parentNode = this;
      this.childNodes.splice(i < 0 ? this.childNodes.length : i, 0, n);
      attachedNode(n);
      return n;
    }
    removeChild(n) { n.remove(); return n; }
    remove() { this._detach(false); }
    replaceChildren(...cs) {
      for (const c of [...this.childNodes]) c.remove();
      this.append(...cs);
    }
    _detach(moving) {
      const p = this.parentNode;
      if (!p) return;
      const wasItem = Boolean(this._item && this._item.live);
      if (p.childNodes) p.childNodes.splice(p.childNodes.indexOf(this), 1);
      this.parentNode = null;
      if (wasItem) itemGone(this);
      else {
        const owner = itemOf(p);
        if (owner) contentChanged(owner);
      }
      detachedTree(this, moving);
    }
    replaceWith(n) {
      const p = this.parentNode;
      if (!p) return;
      if (this._item && this._item.live && containerOf(p)) {
        // Stage.replace: `remove #old`, then `+ <new>`.
        const at = p.childNodes.indexOf(this);
        itemGone(this);
        p.childNodes.splice(at, 1);
        this.parentNode = null;
        detachedTree(this, false);
        if (n.parentNode) n._detach(true);
        n.parentNode = p;
        p.childNodes.splice(at, 0, n);
        attachedNode(n);
        return;
      }
      p.insertBefore(n, this);
      this.remove();
    }
    get textContent() { return this.childNodes.map((c) => c.textContent).join(''); }
    set textContent(v) {
      for (const c of [...this.childNodes]) { c.parentNode = null; detachedTree(c, false); }
      this.childNodes = [];
      if (v !== '' && v != null) {
        const t = new Text(String(v));
        t.parentNode = this;
        this.childNodes.push(t);
      }
      const owner = itemOf(this);
      if (owner) contentChanged(owner);
    }
    contains(n) { for (let x = n; x; x = x.parentNode) if (x === this) return true; return false; }
    get isConnected() { let x = this; while (x.parentNode) x = x.parentNode; return x === document; }
    get ownerDocument() { return document; }
  }

  class Text extends Node {
    constructor(t) { super(); this._data = String(t); }
    get textContent() { return this._data; }
    set textContent(v) { this._data = String(v); const o = itemOf(this); if (o) contentChanged(o); }
    get data() { return this._data; }
    set data(v) { this.textContent = v; }
    get nodeValue() { return this._data; }
  }

  const matches = (el, sel) => {
    sel = sel.trim();
    const m = /^([a-z0-9-]*|\*)((?:\.[\w-]+)*)(?:\[([\w-]+)(?:="([^"]*)")?\])?$/i.exec(sel);
    if (!m) return false;
    const [, tag, cls, attr, val] = m;
    if (tag && tag !== '*' && el.localName !== tag.toLowerCase()) return false;
    for (const c of cls.split('.').filter(Boolean)) if (!el._cls.includes(c)) return false;
    if (attr) {
      const v = el.getAttribute(attr);
      if (v == null) return false;
      if (val !== undefined && v !== val) return false;
    }
    return true;
  };
  // Descendant selectors are matched on their last part (enough for the web's own queries).
  const matchesAny = (el, sel) => sel.split(',').some((s) => matches(el, s.trim().split(/\s+/).pop()));

  class Element extends Node {
    constructor(tag) {
      super();
      this.localName = tag.toLowerCase();
      this.tagName = tag.toUpperCase();
      this.nodeName = this.tagName;
      this.attrs = {};
      this.listeners = {};
      this._cls = [];
      this._value = '';
      this._html = '';
      this._htmlKids = [];
      const el = this;
      this.classList = {
        add: (...c) => { for (const x of c) if (!el._cls.includes(x)) { el._cls.push(x); classChanged(el, x, true); } },
        remove: (...c) => { for (const x of c) if (el._cls.includes(x)) { el._cls = el._cls.filter((y) => y !== x); classChanged(el, x, false); } },
        contains: (c) => el._cls.includes(c),
        toggle: (c, on) => {
          const has = el._cls.includes(c);
          const want = on === undefined ? !has : Boolean(on);
          if (want && !has) el.classList.add(c);
          if (!want && has) el.classList.remove(c);
          return want;
        },
        get length() { return el._cls.length; },
        item: (i) => el._cls[i] ?? null,
        [Symbol.iterator]: () => el._cls[Symbol.iterator](),
      };
      const props = {};
      this.style = new Proxy(props, {
        get: (o, k) => {
          if (k === 'setProperty') return (p, v) => { o[p] = String(v); };
          if (k === 'removeProperty') return (p) => { delete o[p]; };
          if (k === 'getPropertyValue') return (p) => o[p] ?? '';
          return o[k] ?? '';
        },
        set: (o, k, v) => { o[k] = String(v); return true; },
      });
    }
    get className() { return this._cls.join(' '); }
    set className(v) {
      const next = String(v).split(/\s+/).filter(Boolean);
      for (const c of [...this._cls]) if (!next.includes(c)) this.classList.remove(c);
      for (const c of next) this.classList.add(c);
    }
    get id() { return this.attrs.id || ''; }
    set id(v) { this.attrs.id = String(v); }
    get children() { return this.childNodes.filter((c) => c instanceof Element); }
    get firstElementChild() { return this.children[0] || null; }
    get childElementCount() { return this.children.length; }
    setAttribute(k, v) {
      if (k === 'class') { this.className = v; return; }
      this.attrs[k] = String(v);
    }
    getAttribute(k) { return k === 'class' ? this.className : (this.attrs[k] ?? null); }
    hasAttribute(k) { return k in this.attrs; }
    removeAttribute(k) { delete this.attrs[k]; }
    toggleAttribute(k, on) { if (on ?? !(k in this.attrs)) this.attrs[k] = ''; else delete this.attrs[k]; }
    get disabled() { return 'disabled' in this.attrs; }
    set disabled(v) { if (v) this.attrs.disabled = ''; else delete this.attrs.disabled; }
    get hidden() { return 'hidden' in this.attrs; }
    set hidden(v) { if (v) this.attrs.hidden = ''; else delete this.attrs.hidden; }
    get value() {
      if (this.localName === 'select') {
        const opts = this.querySelectorAll('option');
        const sel = opts.find((o) => o._selected) || opts.find((o) => 'selected' in o.attrs) || opts[0];
        return sel ? sel.value : '';
      }
      if (this.localName === 'option') return this.attrs.value ?? this.textContent;
      return this._value;
    }
    set value(v) {
      if (this.localName === 'select') {
        for (const o of this.querySelectorAll('option')) o._selected = o.value === String(v);
        return;
      }
      this._value = String(v);
    }
    get selected() { return Boolean(this._selected); }
    set selected(v) { this._selected = Boolean(v); }
    get type() { return this.attrs.type || (this.localName === 'input' ? 'text' : ''); }
    get href() { return this.attrs.href || ''; }
    get src() { return this.attrs.src || ''; }
    get width() { return this._w ?? 300; }
    set width(v) { this._w = v; }
    get height() { return this._h ?? 150; }
    set height(v) { this._h = v; }
    get scrollTop() { return 0; }
    set scrollTop(v) {}
    addEventListener(type, fn, opts) {
      if (!fn) return;
      const list = (this.listeners[type] ||= []);
      if (list.some((x) => x.fn === fn)) return;
      list.push({ fn, once: Boolean(opts && typeof opts === 'object' && opts.once) });
      for (const h of hooks.listener) h(this, type, fn);
    }
    removeEventListener(type, fn) { const l = this.listeners[type]; if (l) this.listeners[type] = l.filter((x) => x.fn !== fn); }
    dispatchEvent(ev) { return dispatch(this, ev.type, ev); }
    click() { if (!this.disabled) dispatch(this, 'click', {}); }
    closest(sel) {
      for (let x = this; x instanceof Element; x = x.parentNode) if (matchesAny(x, sel)) return x;
      return null;
    }
    matches(sel) { return matchesAny(this, sel); }
    querySelector(sel) { return this.querySelectorAll(sel)[0] || null; }
    querySelectorAll(sel) {
      const out = [];
      const walk = (n) => {
        for (const c of [...n._htmlKids, ...n.children]) { if (matchesAny(c, sel)) out.push(c); walk(c); }
      };
      walk(this);
      return out;
    }
    getBoundingClientRect() {
      const left = this._uid * BOX;
      return { left, top: 0, width: 1, height: 1, right: left + 1, bottom: 1, x: left, y: 0 };
    }
    get clientWidth() { return 1; }
    get clientHeight() { return 1; }
    get offsetWidth() { return 1; }
    get offsetHeight() { return 1; }
    /** Our own fixed SVG strings only: their elements are found by querySelector, and are never items or text. */
    set innerHTML(v) {
      this._html = String(v);
      this._htmlKids = [];
      for (const m of this._html.matchAll(/<([a-zA-Z][\w-]*)((?:\s+[\w:-]+(?:="[^"]*")?)*)\s*\/?>/g)) {
        const k = new Element(m[1]);
        for (const a of m[2].matchAll(/([\w:-]+)(?:="([^"]*)")?/g)) k.setAttribute(a[1], a[2] ?? '');
        k.parentNode = this;
        this._htmlKids.push(k);
      }
    }
    get innerHTML() { return this._html; }
    focus() { document.activeElement = this; }
    blur() { if (document.activeElement === this) document.activeElement = null; }
    setPointerCapture() {}
    releasePointerCapture() {}
    hasPointerCapture() { return false; }
    setSelectionRange() {}
    scrollIntoView() {}
    getContext() { return canvasCtx; }
    toBlob(cb) { cb(new Blob(['png'], { type: 'image/png' })); }
    toDataURL() { return 'data:image/png;base64,'; }
    decode() { return Promise.resolve(); }
    animate() { return { finished: Promise.resolve(), cancel() {}, onfinish: null }; }
  }

  const canvasCtx = new Proxy({}, {
    get: (o, k) => {
      if (k in o) return o[k];
      if (k === 'measureText') return () => ({ width: 10 });
      if (k === 'getImageData') return () => ({ data: new Uint8ClampedArray(4) });
      if (k === 'createRadialGradient' || k === 'createLinearGradient') return () => ({ addColorStop() {} });
      return () => {};
    },
    set: (o, k, v) => { o[k] = v; return true; },
  });

  function dispatch(target, type, init = {}) {
    let stopped = false;
    const ev = {
      pointerId: 1, clientX: 0, clientY: 0, button: 0, isPrimary: true, key: undefined, ...init, type, target,
      currentTarget: null, defaultPrevented: false,
      preventDefault() { ev.defaultPrevented = true; },
      stopPropagation() { stopped = true; },
      stopImmediatePropagation() { stopped = true; },
    };
    for (let x = target; x; x = x.parentNode) {
      ev.currentTarget = x;
      for (const h of [...(x.listeners?.[type] || [])]) {
        if (h.once) x.removeEventListener(type, h.fn);
        h.fn.call(x, ev);
      }
      if (stopped || x === document) break;
    }
    if (!stopped && windowListeners[type]) for (const h of [...windowListeners[type]]) h(ev);
    return !ev.defaultPrevented;
  }

  // ---------------------------------------------------------------- the document

  const html = new Element('html');
  const body = new Element('body');
  const stage = new Element('div');
  stage.attrs.id = 'stage';
  const dust = new Element('canvas');
  dust.attrs.id = 'dust';
  const fxCanvas = new Element('canvas');
  fxCanvas.attrs.id = 'fx';
  const windowListeners = {};
  const document = {
    listeners: {},
    documentElement: html,
    body,
    activeElement: null,
    hidden: false,
    visibilityState: 'visible',
    fonts: { load: async () => [], ready: Promise.resolve() },
    createElement: (t) => new Element(t),
    createElementNS: (_ns, t) => new Element(t),
    createTextNode: (t) => new Text(t),
    getElementById: (id) => (id === 'stage' ? stage : id === 'dust' ? dust : id === 'fx' ? fxCanvas : body.querySelector(`[id="${id}"]`)),
    querySelector: (s) => html.querySelector(s),
    querySelectorAll: (s) => html.querySelectorAll(s),
    addEventListener(type, fn) { (this.listeners[type] ||= []).push({ fn }); },
    removeEventListener(type, fn) { const l = this.listeners[type]; if (l) this.listeners[type] = l.filter((x) => x.fn !== fn); },
    dispatchEvent(ev) { for (const h of [...(this.listeners[ev.type] || [])]) h.fn(ev); return true; },
  };
  html.parentNode = document;
  html.childNodes.push(body);
  body.parentNode = html;
  for (const c of [dust, stage, fxCanvas]) { body.childNodes.push(c); c.parentNode = body; }

  // ---------------------------------------------------------------- items

  const isScreen = (el) => el instanceof Element && el.localName === 'section' && el._cls.includes('screen');
  const isRegion = (el) => el instanceof Element && el.localName === 'div'
    && (el._cls.includes('slot') || el._cls.includes('below') || el._cls.includes('home-words'));
  const isSheetIn = (el) => el instanceof Element && el._cls.includes('sheet-in');

  /** The screen or sheet record the items of `el` (a container element) are numbered in, if it is live. */
  function containerOf(el) {
    if (!(el instanceof Element) || !el.isConnected) return null;
    if (isScreen(el) || isSheetIn(el)) return containers.get(el) || null;
    if (isRegion(el)) {
      for (let x = el.parentNode; x; x = x.parentNode) if (isScreen(x) || isSheetIn(x)) return containerOf(x);
    }
    return null;
  }

  /** The item an element belongs to (itself, or its nearest item ancestor), if any. */
  function itemOf(n) {
    for (let x = n; x; x = x.parentNode) if (x._item && x._item.live) return x;
    return null;
  }

  function attachedNode(n) {
    if (!(n instanceof Element) || !n.isConnected) {
      const o = n.isConnected ? itemOf(n.parentNode) : null;
      if (o) contentChanged(o);
      return;
    }
    const p = n.parentNode;
    if (p === stage && isScreen(n)) {
      containers.set(n, { el: n, appeared: 0, kind: 'screen' });
      log(`screen ${screenSig(n)}`);
      for (const c of n.children) attachedNode(c);
      return;
    }
    if (p === body && n._cls.includes('sheet')) {
      const inner = n.querySelector('.sheet-in');
      if (inner) {
        containers.set(inner, { el: inner, appeared: 0, kind: 'sheet' });
        log(`sheet open ${n._sheetKind || 'keeping'}`);
        for (const c of inner.children) attachedNode(c);
      }
      return;
    }
    const box = containerOf(p);
    if (box) {
      if (isRegion(n)) {
        for (const c of n.children) attachedNode(c);
        return;
      }
      itemAppeared(n, box);
      return;
    }
    const o = itemOf(p);
    if (o) contentChanged(o);
  }

  function itemAppeared(el, box) {
    box.appeared += 1;
    el._item = { n: box.appeared, box, live: true, vanishing: false, base: [...el._cls], sig: null };
    if (el.localName === 'div' && el._cls.includes('hint')) {
      // ui.js hint(): its line is written by the ui hook, once its show time is known.
      el._item.sig = 'hint';
      return;
    }
    el._item.sig = sig(el);
    log(`+ ${el._item.sig}`);
    for (const h of hooks.attached) h(el);
  }

  function itemGone(el) {
    const it = el._item;
    it.live = false;
    if (!it.vanishing && it.box.el.isConnected) log(`remove #${it.n}`);
  }

  function detachedTree(n, moving) {
    if (isScreen(n)) containers.delete(n);
    if (n instanceof Element && n._cls.includes('sheet')) {
      const inner = n.querySelector('.sheet-in');
      if (inner && containers.has(inner)) {
        containers.delete(inner);
        log('sheet close');
      }
    }
    if (moving) return;
    const kill = (x) => {
      if (x._item) x._item.live = false;
      for (const c of x.childNodes) kill(c);
    };
    kill(n);
  }

  function classChanged(el, c, added) {
    const it = el._item;
    if (it && it.live) {
      if (it.sig === 'hint' || c === 'in') return;
      log(added ? `${c} #${it.n}` : `unset ${c} #${it.n}`);
      return;
    }
    if (isScreen(el) || isSheetIn(el) || el._cls.includes('sheet')) return;
    const o = itemOf(el);
    if (o) contentChanged(o);
  }

  function contentChanged(el) {
    const it = el._item;
    if (!it || !it.live || it.sig === 'hint' || it.vanishing) return;
    const next = sig(el);
    if (next !== it.sig) {
      it.sig = next;
      log(`update #${it.n} ${next}`);
    }
  }

  // ---------------------------------------------------------------- signatures

  function screenSig(el) {
    const c = el._cls.filter((x) => x !== 'screen' && !STATE_CLASSES.includes(x));
    return c.length ? c.join('.') : 'centred';
  }

  /** The classes an element was made with, without the transient ones. */
  const baseOf = (el) => (el._item ? el._item.base : el._cls).filter((x) => !STATE_CLASSES.includes(x));
  const q = (s) => `"${s}"`;
  const list = (xs) => `[${xs.join(' | ')}]`;
  const textOf = (el) => {
    const kids = el.childNodes;
    if (!kids.some((k) => k instanceof Element)) return el.textContent;
    return kids.map((k) => (k instanceof Element ? (k.localName === 'br' ? '' : textOf(k)) : k.textContent).trim())
      .filter(Boolean).join(' ');
  };
  const btnSig = (b) => {
    const c = baseOf(b);
    return `button.btn${c.includes('quiet') ? '.quiet' : ''}${c.includes('left') ? '.left' : ''}${c.includes('danger') ? '.danger' : ''} ${q(b.textContent.trim())}`;
  };

  function sig(el) {
    if (!(el instanceof Element)) return q(el.textContent);
    const c = baseOf(el);
    const tag = el.localName;
    const has = (x) => c.includes(x);
    if (el._ring) return `svg.ring natal=${el._ring.natal}${el._ring.tonight != null ? ` tonight=${el._ring.tonight}` : ''}`;
    if (tag === 'p') {
      if (has('voice') || has('matter')) {
        const v = has('matter') && !has('voice') ? 'p.matter'
          : `p.voice${['small', 'dim', 'big', 'quiet'].filter(has).map((x) => `.${x}`).join('')}`;
        return `${v} ${q(sentences(el.textContent).join(' '))}`;
      }
      return `${['p', ...c].join('.')} ${q(textOf(el))}`;
    }
    if (tag === 'div' && has('meta')) return `div.meta${has('red') ? '.red' : ''} ${q(el.textContent)}`;
    if (tag === 'div' && has('note')) return `div.note${has('plain') ? '.plain' : ''} ${q(el.textContent)}`;
    if (tag === 'button' && has('corner')) return `button.corner ${q(el.textContent.trim())}`;
    if (tag === 'h1' && has('title')) return `h1.title ${q(el.textContent)}`;
    if (tag === 'button' && has('btn')) return btnSig(el);
    // home.js `button.ask.fade`: Content.ask, which writes no fade (as btnSig).
    if (tag === 'button' && has('ask')) return `button.ask ${q(el.textContent.trim())}`;
    if (tag === 'div' && (has('row') || has('stack') || has('answers'))) {
      const bs = el.children.filter((b) => b.localName === 'button');
      if (bs.length && bs.length === el.children.length) {
        if (bs.length === 1) return btnSig(bs[0]);
        return `div.${has('row') ? 'row' : 'stack'} ${list(bs.map((b) => b.textContent.trim()))}`;
      }
    }
    if (tag === 'div' && has('anchor')) return `div.anchor ${q(el.textContent)}`;
    if (tag === 'textarea') return `textarea.tell max=${el.getAttribute('maxlength')}`;
    if (tag === 'input') return `input max=${el.getAttribute('maxlength')}`;
    if (tag === 'div' && has('datebox')) return `div.datebox ${list(el.children.map((s) => s.getAttribute('aria-label')))}`;
    if (tag === 'div' && has('date-big')) return `div.date-big ${q(el.textContent)}`;
    if (tag === 'div' && has('doors')) {
      return `div.doors [${el.children.map((b) => b.textContent.trim() + (b._cls.includes('lit') ? '*' : '')).join(' ')}]`;
    }
    if (tag === 'div' && has('cards')) return `div.cards ${list(el.children.map((b) => b.textContent.trim()))}`;
    if (tag === 'div' && has('objects')) return `div.objects ${list(el.children.map((b) => b.getAttribute('aria-label')))}`;
    if (tag === 'div' && has('orb-hit')) {
      const orb = el.querySelector('div.orb');
      const state = orb ? ['idle', 'flicker', 'out', 'gold'].find((s) => orb._cls.includes(s)) : null;
      const inside = el.children.filter((k) => !k._cls.includes('orb') && !k._cls.includes('halo'));
      return `div.orb${state ? `.${state}` : ''}${inside.length ? ` ${list(inside.map(sig))}` : ''}`;
    }
    if (tag === 'div' && has('nights')) return `div.nights lit=${el.children.filter((i) => i._cls.includes('lit')).length}`;
    if (tag === 'div' && (has('seal') || has('vow-seal'))) {
      const s = has('seal') ? el : el.querySelector('div.seal');
      const small = s && s._cls.includes('small');
      return `div.${has('seal') ? 'seal' : 'vow-seal'}${small ? '.small' : ''} ${q(el.querySelector('span.bija')?.textContent ?? '')}`;
    }
    if (tag === 'div' && has('hex')) return hexSig(el);
    if (tag === 'div' && has('plan')) return `div.plan ${list(el.children.map((r) => r.querySelector('p')?.textContent ?? ''))}`;
    if (tag === 'div' && has('plate')) {
      const src = el.querySelector('img')?.getAttribute('src') || '';
      const g = /plates\/([a-z]+)\./.exec(src)?.[1] ?? '?';
      return `div.plate ${g}${el.querySelector('canvas.haze') ? ' haze' : ''}`;
    }
    if (tag === 'div' && has('notice-body')) return `div.notice-body ${q(noticeVersion)}`;
    if (tag === 'div' && has('links')) return `div.links ${list(el.children.map((a) => a.textContent.trim()))}`;
    if (tag === 'div' && has('rule')) return 'div.rule';
    if (tag === 'canvas' && has('knot')) return 'canvas.knot';
    if (tag === 'div' && has('packs')) return `div.packs ${list(el.children.map((p) => p.querySelector('.pack-name')?.textContent ?? ''))}`;
    return generic(el);
  }

  function hexSig(el) {
    const lines = el.children.map((ln) => (ln._cls.includes('whole') ? 1 : 0));
    const moving = el.children.findIndex((ln) => ln._cls.includes('moving')) + 1;
    return `svg.hexagram [${lines.join(' ')}] moving=${moving}${el._cls.includes('small') ? '' : ' large'}`;
  }

  /** Any other element, as it is: `tag.classes "text"`, or `tag.classes [child | ...]` when it holds elements. */
  function generic(el) {
    const head = [el.localName, ...baseOf(el)].join('.');
    const kids = el.childNodes.filter((k) => (k instanceof Element ? k.localName !== 'br' : k.textContent.trim()));
    if (!kids.length) return head;
    if (!kids.some((k) => k instanceof Element)) return `${head} ${q(el.textContent)}`;
    return `${head} ${list(kids.map((k) => (k instanceof Element ? sig(k) : q(k.textContent.trim()))))}`;
  }

  // ---------------------------------------------------------------- points

  /**
   * What a point was made from: the element, the item it belongs to, where in it (0...1, exact), whether that is its
   * centre, or the ring star it names. An element positioned in its item by percentages (the eyes on the plate) lands
   * at that place in the item's unit square.
   */
  function pointAt(x, y) {
    const id = Math.floor(x / BOX);
    const el = byUid.get(id);
    if (!el) return null;
    const off = x - id * BOX;
    if (el._ring && off >= STAR) return { el, item: itemOf(el), star: Math.round(off - STAR) };
    const item = itemOf(el);
    let ux = off;
    let uy = y;
    if (item && item !== el) {
      const left = /^(-?[\d.]+)%$/.exec(el.style.left);
      const top = /^(-?[\d.]+)%$/.exec(el.style.top);
      if (left && top) { ux = Number(left[1]) / 100; uy = Number(top[1]) / 100; }
    }
    return { el, item, ux, uy, centre: ux === 0.5 && uy === 0.5 };
  }

  return {
    Node, Text, Element, document, body, stage, dispatch, windowListeners, hooks, sig, itemOf, pointAt, containerOf,
    isScreen, byUid,
    ref(el) { const it = el?._item; return it && it.live ? `#${it.n}` : '#?'; },
    starPoint(wrap, i) { return { x: wrap._uid * BOX + STAR + i, y: 0 }; },
    /** A change the shim cannot see (a ring lit): its signature again. */
    touched(el) { const o = itemOf(el); if (o) contentChanged(o); },
    /** ui.js hint(): the line, once the hint is placed (its show time from the caller). */
    hintLine(el, text, at) { if (el._item && el._item.live) log(`hint "${text}" @${at}`); },
    /** ui.js vanish(): `vanish #n ms`; the removal after it writes nothing. */
    vanishing(el, ms) {
      const it = el?._item;
      if (it && it.live && !it.vanishing && it.box.el.isConnected) {
        it.vanishing = true;
        log(`vanish #${it.n} ${ms}`);
      }
    },
    /** The live screen. */
    currentScreen() {
      const s = stage.children.filter((x) => isScreen(x) && containers.has(x));
      return s[s.length - 1] || null;
    },
    openSheet() {
      for (const [el, box] of containers) if (box.kind === 'sheet' && el.isConnected) return el;
      return null;
    },
    /** A launch ends (a kill, a reload): the page is gone without a line, as Stage.clear() empties the stage. */
    reset() {
      const kill = (x) => {
        if (x._item) x._item.live = false;
        for (const c of x.childNodes) kill(c);
      };
      for (const c of [...stage.childNodes]) { kill(c); c.parentNode = null; }
      stage.childNodes = [];
      for (const c of [...body.childNodes]) {
        if (c === dust || c === stage || c === fxCanvas) continue;
        kill(c);
        c.parentNode = null;
        body.childNodes.splice(body.childNodes.indexOf(c), 1);
      }
      containers.clear();
      document.listeners = {};
      document.activeElement = null;
      for (const k of Object.keys(windowListeners)) delete windowListeners[k];
    },
  };
}

/** localStorage, writing `store <keys>` for the phone's own key as the Swift LoggedPhoneStore does. */
export function createStorage(map, log) {
  const read = (s) => { try { return JSON.parse(s) || {}; } catch { return {}; } };
  return {
    get length() { return map.size; },
    key: (i) => [...map.keys()][i] ?? null,
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem(k, v) {
      const s = String(v);
      if (k === PHONE_KEY) {
        const a = read(map.get(k) ?? 'null');
        const b = read(s);
        const keys = PHONE_ORDER.filter((x) => canon(a[x]) !== canon(b[x]));
        map.set(k, s);
        if (keys.length) log(`store ${keys.join(' ')}`);
        return;
      }
      map.set(k, s);
    },
    removeItem(k) {
      const had = map.has(k);
      map.delete(k);
      if (k === PHONE_KEY && had) log('store clear');
    },
    clear() { map.clear(); },
  };
}
