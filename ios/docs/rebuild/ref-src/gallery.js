// Reference renders of the web prototype for the SwiftUI rebuild. Every view is built from the
// prototype's own modules and classes, so what is drawn is what the prototype draws.
// URL: /g/index.html?v=<view>&w=<css width>&h=<css height>&t=<safe top>&b=<safe bottom>[&tz=America/New_York][&settle=ms]
// The safe-area insets are emulated (headless Chrome has none): every rule in app.css that adds
// env(safe-area-inset-*) is restated here with the given insets, and vh is taken from h.
// The clock is the gallery's night, Thursday 10 December 2026 at 9:41 PM, wherever and whenever it runs: the main
// screen reads the day from it (the date line, tonight's line, where the lamp stands).

const P = new URLSearchParams(location.search);
const W = +P.get('w') || innerWidth;
const H = +P.get('h') || innerHeight;
const T = +P.get('t') || 0;
const B = +P.get('b') || 0;
const vh = (n) => `${((H * n) / 100).toFixed(2)}px`;
document.getElementById('insets').textContent = `
.screen { padding: ${T + 28}px 26px ${B + 64}px; }
.home { padding-bottom: ${B + 34}px; }
.home-card { width: min(86vw, 370px, calc((${H}px - 356px) * 896 / 1200),
  calc((${H}px - ${T}px - ${B}px - 315px - var(--more, 0px)) * 896 / 1200)); }
.screen.top { padding-top: calc(${T}px + ${vh(9)}); }
.screen.scroll { padding-top: calc(${T}px + ${vh(7)}); }
.screen.night { padding-top: calc(${T}px + ${vh(5)}); }
.plate-screen { padding-top: calc(${T}px + ${vh(4)}); }
.hint { bottom: ${B + 26}px; }
.corner { top: ${T + 6}px; }
.sheet-in { padding: calc(${T}px + ${vh(7)}) 26px ${B + 48}px; }
`;

// where.js reads the time zone when the help lines are drawn: pin it for a known country.
if (P.get('tz')) {
  const real = Intl.DateTimeFormat.prototype.resolvedOptions;
  Intl.DateTimeFormat.prototype.resolvedOptions = function () { return { ...real.call(this), timeZone: P.get('tz') }; };
}

// The gallery's night, in local time: the clock starts there and runs on, so waits and animations keep their pace.
{
  const Real = Date;
  const offset = new Real(2026, 11, 10, 21, 41).getTime() - Real.now();
  globalThis.Date = class extends Real {
    constructor(...a) { if (a.length) super(...a); else super(Real.now() + offset); }
    static now() { return Real.now() + offset; }
  };
}

const { h, screen, say, hint } = await import('/js/ui.js');
const { seal, hexagram } = await import('/js/glyphs.js');
const { startDust, ring, knot } = await import('/js/fx.js');
const C = await import('/js/copy.js');
const R = await import('/js/rules.js');
const { api, local } = await import('/js/api.js');

// One reader for every view: born 15 March 1998, matter sealed 10 December 2026.
const chart = R.chartOf({ y: 1998, m: 3, d: 15 });
const sealed = { y: 2026, m: 12, d: 10 };
const shadow = R.SHADOWS.work[0];
const line = C.RESTATE_FALLBACK[shadow.block];
const sk = R.skeleton({ door: 'work', shadowKey: shadow.key, line, natal: chart.natal, sealed });
const G = C.GUARDIANS[chart.guardian];
const lotName = C.LOTS[sk.lot.number][0];
local.clear();
local.set({ chart: { ...chart, birth: '1998-03-15' } });

function room(night, { lit = true } = {}) {
  return (async () => {
    const el = await screen('night');
    const orb = h(`div.orb${lit ? '.flicker' : '.out'}`, { style: { '--s': '1.7' } });
    const hit = h('div.orb-hit', { role: 'button', 'aria-label': 'The lamp' }, orb);
    const meta = h('div.meta', {}, C.LAMP.meta(night));
    const nights = h('div.nights', {}, ...Array.from({ length: 7 }, (_, i) => h(`i${i < night ? '.lit' : ''}`)));
    const slot = h('div.slot.talk');
    const below = h('div.below');
    el.append(hit, meta, nights, slot, below);
    return { el, orb, hit, meta, nights, slot, below };
  })();
}

const mark = {
  bija: G.bija, lot: sk.lot, natal: chart.natal, label: 'For Friday', day: '2026-12-11', stamp: 'Friday · Dec 11',
};

const VIEWS = {
  // ---------------------------------------------------------------- the opening
  async gate() { (await import('/js/opening.js')).gate(null); },
  async arrival() {
    const el = await screen();
    el.append(h('div.meta.fade.on', {}, C.arrivalMeta({ date: new Date(2026, 11, 10, 21, 41), weekday: 4, phase: 'Waning crescent' })));
    say(el, C.arrivalLine({ date: new Date(2026, 11, 10, 21, 41), holiday: null, fullMoon: false, weekday: 4 }));
    hint(el, 'Tap to go on', 0);
  },
  async breath() { (await import('/js/opening.js')).breath(); },
  async take() { (await import('/js/opening.js')).take(); },
  async 'take-lifted'() {
    const el = await screen();
    say(el, C.TAKE_PROMPT);
    const grid = h('div.objects.fade.on.has-lift');
    ['lamp', 'key', 'thread', 'paper'].forEach((k, i) => grid.append(h(`button.obj${k === 'thread' ? '.lifted' : ''}`,
      { 'aria-label': C.OBJECTS[k].name, style: { animationDelay: `${-i * 1.7}s` } },
      h('img', { src: `/img/objects/${k}.png`, alt: '', draggable: 'false' }))));
    el.append(grid, h('div.meta', {}, C.OBJECTS.thread.name), h('button.btn.fade.on', {}, 'Take it'));
  },
  async birth() { (await import('/js/opening.js')).birth(); },
  // The plate as its light seeps out of the engraving, under the waiting line (opening.js inviteGuardian).
  async 'plate-appear'() { (await import('/js/opening.js')).inviteGuardian(chart, { bucket: 'even' }); },
  async 'plate-name'() {
    const el = await screen('plate-screen');
    const slot = h('div.slot');
    const src = `/img/plates/${chart.guardian}.png`;
    const img = h('img', { src, alt: '', draggable: 'false' });
    const plate = h('div.plate.unseen.appearing.awake.small', {},
      h('div.plate-in', {}, h('img.glow', { src, alt: '', 'aria-hidden': 'true' }), img));
    slot.append(h('div.fade.on', {}, h('h1.title', {}, G.name), h('div.deva', {}, G.deva)));
    el.append(slot, plate);
    say(el, `${C.INVITE.watching} ${C.BREATH[2].callback} ${G.own}`, { cls: 'voice small', stagger: 1500 });
  },
  async 'seal-invite'() {
    const el = await screen();
    say(el, C.INVITE.seal, { cls: 'voice small' });
    const s = seal(G.bija);
    el.append(s);
    s.setProgress(0.62);
    hint(el, C.INVITE.sealHint, 0);
  },
  // ---------------------------------------------------------------- the asking
  async doors() { (await import('/js/asking.js')).doors('work', { note: C.PAYWALL.doors }); },
  async 'doors-chosen'() {
    const el = await screen();
    const row = h('div.doors.fade.on.chosen');
    R.DOORS.forEach((d) => row.append(h(`button.door${d === 'work' ? '.open' : ''}`, {}, h('span.frame'), h('span.label', {}, R.DOOR_NAMES[d]))));
    el.append(row);
    say(el, C.ASK.hit, { cls: 'voice small', before: row });
  },
  async shadows() { (await import('/js/asking.js')).shadows('work'); },
  async notice() {
    await api.me();
    const el = await screen('scroll', 'notice');
    (await import('/js/consent.js')).notice(el);
  },
  async tell() {
    await api.me();
    (await import('/js/asking.js')).tell('work', shadow.key, { ai: true });
  },
  async listening() {
    const el = await screen();
    el.append(h('div.meta', {}, C.ASK.listening), h('div.orb-hit', {}, h('div.orb.idle')));
  },
  async confirm() {
    const el = await screen('top');
    el.append(h('div.meta', {}, C.ASK.isThis));
    say(el, line, { cls: 'matter', stagger: 0 });
    el.append(h('div.row.fade.on', {}, h('button.btn', {}, C.ASK.yes), h('button.btn.quiet', {}, C.ASK.no)));
  },
  async probe() {
    const el = await screen('top');
    say(el, 'Is it something they said, or something they did?', { cls: 'voice small' });
    el.append(h('div.stack.fade.on', {}, h('button.btn', {}, 'Something they said'), h('button.btn', {}, 'Something they did'),
      h('button.btn.quiet', {}, C.ASK.none)));
  },
  async sealed() {
    const el = await screen();
    el.append(h('div.meta', {}, 'The matter'), h('p.matter', {}, line));
    const s = seal(G.bija, { small: true });
    s.classList.add('stamped');
    el.append(s);
    say(el, C.ASK.sealed, { cls: 'voice small' });
  },
  async paywall() {
    const el = await screen();
    el.append(h('div.meta', {}, C.PAYWALL.meta));
    say(el, C.PAYWALL.line, { cls: 'voice small' });
    const { packs } = await import('/js/paywall.js');
    const p = packs();
    p.classList.add('on');
    el.append(p, h('div.note.fade.on', {}, C.VOW.preview),
      h('div.row.fade.on', {}, h('button.btn', {}, C.PAYWALL.light), h('button.btn.quiet', {}, C.VOW.later)));
  },
  async plan() {
    (await import('/js/asking.js')).planAhead({
      plan: { route: 'when', act: 'speak', occasion: true, occasionInDays: 2 }, guardian: chart.guardian, sealed,
    });
  },
  async between() { (await import('/js/asking.js')).theirStar(chart.natal); },
  async declined() { (await import('/js/asking.js')).declined('health'); },
  // ---------------------------------------------------------------- the sky and the reading
  async 'sky-born'() {
    const el = await screen();
    const slot = h('div.slot');
    const r = ring({ natal: chart.natal });
    r.rotateTo(chart.natal);
    r.el.classList.add('fade', 'on');
    el.append(slot, r.el, h('div.fade.on', {}, h('div.meta', {}, C.TURN.yourStar), h('div.note', {}, R.MANSION_STARS[chart.natal])));
    say(slot, C.TURN.born(chart.natal), { cls: 'voice small', stagger: 1300 });
  },
  async 'sky-lot'() {
    const el = await screen();
    const slot = h('div.slot');
    const r = ring({ natal: chart.natal });
    r.rotateTo(sk.tonight);
    r.light(sk.tonight);
    if ([1, 26].includes((sk.tonight - chart.natal + 27) % 27)) r.el.querySelector('text.natal')?.classList.add('quiet');
    r.el.classList.add('fade', 'on');
    r.center.append(hexagram(sk.lot, { shown: true }));
    el.append(slot, r.el, h('div.fade.on', {}, h('div.meta', {}, `Lot ${sk.lot.number} · ${lotName}`), h('div.meta', {}, C.TURN.cast)));
    say(slot, `${C.TURN.tonight(sk.tonight)} ${C.TURN.forYou(sk.kind)}`, { cls: 'voice small', stagger: 1300 });
    hint(el, 'Tap to go on', 0);
  },
  async reading() {
    const { compose, showReading } = await import('/js/reading.js');
    const r = { block: sk.block, focus: null, line: null, source: 'local',
      ...R.chooseRemedy({ candidates: sk.candidates, object: 'paper', pick: null, still: sk.still }) };
    const plan = { route: 'when', act: 'speak', occasion: false, occasionInDays: null };
    showReading({ ...compose({ sk, r, chart, warm: { object: 'paper' }, sealed, line, plan }), plan, matter: null });
  },
  // ---------------------------------------------------------------- the clearing and the mark
  async burn() {
    const el = await screen();
    say(el, C.REMEDIES.burn.say, { cls: 'voice small' });
    el.append(h('div.paperline', { style: { '--burn': '0.42' } }, line));
    hint(el, C.REMEDIES.burn.hint, 0);
  },
  async seal() {
    const el = await screen();
    say(el, C.REMEDIES.seal.say, { cls: 'voice small' });
    el.append(h('div.paperline', { style: { cursor: 'default' } }, line), h('div', {}, seal(G.bija)));
    hint(el, C.REMEDIES.seal.hint, 0);
  },
  async untie() {
    const el = await screen();
    say(el, C.REMEDIES.untie.say, { cls: 'voice small' });
    const canvas = h('canvas.knot');
    el.append(canvas);
    await new Promise((r) => setTimeout(r, 30));
    knot(canvas).set(0.35);
    hint(el, C.REMEDIES.untie.hint, 0);
  },
  async 'lamp-act'() {
    const el = await screen();
    say(el, C.REMEDIES.lamp.say, { cls: 'voice small' });
    el.append(h('div.orb-hit', {}, h('div.orb.out', { style: { '--s': '1.4' } })));
    hint(el, C.REMEDIES.lamp.hint, 0);
  },
  async callback() {
    const el = await screen();
    say(el, C.REMEDIES.callback.say, { cls: 'voice small' });
    const hit = h('div.gather', {}, h('div.orb', { style: { '--s': '.6' } }));
    el.append(hit);
    hint(el, C.REMEDIES.callback.hint, 0);
    const { scattered } = await import('/js/fx.js');
    await new Promise((r) => setTimeout(r, 80));
    const b = hit.getBoundingClientRect();
    scattered({ x: b.left + b.width / 2, y: b.top + b.height / 2 });
  },
  async 'mark-trace'() { (await import('/js/mark.js')).giveMark(mark); },
  async 'mark-again'() {
    const el = await screen();
    el.append(h('div.meta', {}, 'Behind the sheet'));
    (await import('/js/mark.js')).showMark(mark);
  },
  // ---------------------------------------------------------------- the lamp
  async 'lamp-first'() {
    const el = await screen();
    el.append(h('div.orb-hit', {}, h('div.orb.flicker', { style: { '--s': '1.7' } })), h('div.meta', {}, C.LAMP.meta(1)),
      h('div.nights', {}, ...Array.from({ length: 7 }, (_, i) => h(`i${i < 1 ? '.lit' : ''}`))));
    say(el, C.LAMP.first, { cls: 'voice small', stagger: 1400 });
    hint(el, 'Rest', 0);
  },
  // The main screen after the first night's Rest (home.js), her first time there: the lamp lit until tomorrow night,
  // the mark given with it, and the first note under tonight's line.
  async 'home-lamp'() {
    local.set({ lamp: {
      id: null, night: 1, lastDay: '2026-12-10', vow: null,
      reading: { line, sealedDay: '2026-12-10', lot: sk.lot, mark: { label: 'For Friday', day: '2026-12-11' } },
    } });
    (await import('/js/home.js')).home();
  },
  async 'night-ask'() {
    const r = await room(3, { lit: false });
    const [q, ...a] = C.NIGHT_ASK[sk.block];
    say(r.slot, q, { cls: 'voice small', stagger: 1100 });
    r.below.append(h('div.answers.fade.on', {}, ...a.map((t) => h('button.btn', {}, t))));
  },
  async 'night-gift'() {
    const r = await room(3, { lit: false });
    say(r.slot, C.GIFT.ask, { cls: 'voice small', stagger: 1100 });
    r.below.append(h('div.giftbox.fade.on', {},
      h('input.gift', { type: 'text', placeholder: C.GIFT.placeholder }), h('div.note', {}, C.GIFT.note),
      h('div.row', {}, h('button.btn', { disabled: true }, C.GIFT.give), h('button.btn.quiet', {}, C.GIFT.skip))));
  },
  async 'night-giftwords'() {
    const r = await room(3, { lit: false });
    r.below.append(h('div.giftwords', {}, h('div.giftline', {}, 'The email I still have'), h('div.giftline', {}, 'not answered')));
  },
  async 'night-tend'() {
    const r = await room(4, { lit: false });
    r.orb.style.setProperty('--s', '2.2');
    say(r.slot, C.LAMP.tend, { cls: 'voice small', stagger: 1100 });
    hint(r.el, C.LAMP.tendHint, 0);
  },
  async 'night-seventh'() {
    const r = await room(7);
    say(r.slot, C.NIGHTLY.seventh, { cls: 'voice small', stagger: 1100 });
    r.below.append(h('div.row', {}, h('button.btn', {}, C.NIGHTLY.yes), h('button.btn.quiet', {}, C.NIGHTLY.notYet)));
  },
  async 'vow-gold'() {
    const r = await room(7);
    r.orb.classList.remove('flicker');
    r.orb.classList.add('gold');
    r.orb.style.setProperty('--s', '2.5');
    r.nights.classList.add('gold');
    r.slot.append(h('div.giftwords.fade.on', {}, ...['The one above you is pressing', 'on you, and you’ve been', 'carrying it quietly.'].map((s) => h('div.giftline.dim', {}, s))));
  },
  async 'vow-returned'() {
    const r = await room(7);
    r.orb.className = 'orb gold away';
    r.nights.classList.add('gold');
    const s = seal(G.bija, { small: true });
    s.removeAttribute('role');
    s.classList.add('stamped');
    r.hit.append(h('div.vow-seal', {}, s));
    r.meta.textContent = C.VOW.meta;
    say(r.slot, C.VOW.taken, { cls: 'voice small', stagger: 1100 });
  },
  async shop() {
    const el = await screen();
    el.append(h('div.meta', {}, C.VOW.shopMeta));
    say(el, C.VOW.shop, { cls: 'voice small' });
    const { packs } = await import('/js/paywall.js');
    const p = packs();
    p.classList.add('on');
    el.append(p, h('div.note.fade.on', {}, C.VOW.preview),
      h('div.row.fade.on', {}, h('button.btn', {}, C.VOW.bring), h('button.btn.quiet', {}, C.VOW.later)));
  },
  // The main screen with no lamp burning, on an ordinary night (home.js): the card, tonight's line and the way in.
  async home() {
    local.set({ homeSeen: true });
    (await import('/js/home.js')).home();
  },
  // ---------------------------------------------------------------- help and privacy
  async crisis() { (await import('/js/help.js')).crisis(); },
  async privacy() {
    await api.me();
    const el = await screen();
    (await import('/js/keeping.js')).keepingEntry(el);
    (await import('/js/keeping.js')).openKeeping();
  },
  async 'privacy-erase'() {
    await api.me();
    await screen();
    (await import('/js/keeping.js')).openKeeping();
    await new Promise((r) => setTimeout(r, 300));
    [...document.querySelectorAll('.sheet button')].find((b) => b.textContent === C.KEEPING.forget)?.click();
  },
  async 'privacy-help'() {
    await api.me();
    await screen();
    (await import('/js/keeping.js')).openKeeping();
    await new Promise((r) => setTimeout(r, 300));
    [...document.querySelectorAll('.sheet button')].find((b) => b.textContent === C.KEEPING.help)?.click();
  },
  // ---------------------------------------------------------------- specimens
  async type() {
    const el = await screen('scroll');
    el.style.gap = '14px';
    el.append(h('div.meta', {}, '.meta  Night 3 of 7'), h('div.meta.red', {}, '.meta.red  A Tight Knot'));
    el.append(h('p.voice', {}, h('span.s.on', {}, '.voice  Bring me what weighs on you.')));
    el.append(h('p.voice.small', {}, h('span.s.on', {}, '.voice.small  It has waited a long time. '), h('span.s', {}, 'This sentence is still hidden.')));
    el.append(h('p.voice.small.dim', {}, h('span.s.on', {}, '.voice.small.dim  (opacity .28)')));
    el.append(h('div', {}, h('h1.title', {}, G.name), h('div.deva', {}, G.deva)));
    el.append(h('p.matter', {}, '.matter  The one above you is pressing on you.'));
    el.append(h('div.anchor', {}, '.anchor  One above you'));
    el.append(h('div.note', {}, '.note  It stays on this phone.'), h('div.note.plain', {}, '.note.plain  An AI model reads this, not a person.'));
    el.append(h('div.date-big', {}, 'March 15 1998'));
    el.append(h('div.giftline', {}, '.giftline  The email I never sent'));
  },
  async controls() {
    const el = await screen('scroll');
    el.style.gap = '14px';
    el.append(h('div.meta', {}, '.btn  .btn.quiet'), h('div.row', {}, h('button.btn', {}, C.ASK.yes), h('button.btn.quiet', {}, C.ASK.no)));
    el.append(h('div.meta', {}, '.btn[disabled]'), h('button.btn', { disabled: true }, C.GIFT.give));
    el.append(h('div.meta', {}, '.answers (290 wide)'), h('div.answers', {}, ...C.NIGHT_ASK[sk.block].slice(1).map((t) => h('button.btn', {}, t))));
    el.append(h('div.meta', {}, '.stack'), h('div.stack', {}, h('button.btn', {}, 'Something they said'), h('button.btn.quiet', {}, C.ASK.none)));
    const box = h('div', { style: { display: 'flex', flexDirection: 'column', gap: '10px', width: '100%', textAlign: 'left' } });
    const tick = (on, text) => h(`button.tick${on ? '.on' : ''}`, {}, h('span.box'), h('span', {}, text));
    box.append(tick(false, 'A tick, off: I agree to my words being sent.'), tick(true, 'A tick, on: I understand what I write may say something about my health.'));
    const links = h('div.links', {}, h('a', { href: '#' }, C.AI_NOTICE.privacy), h('a', { href: '#' }, C.AI_NOTICE.healthData), h('a', { href: '#' }, C.AI_NOTICE.terms));
    el.append(box, links);
  },
  async lights() {
    const el = await screen('scroll');
    el.style.gap = '10px';
    const cell = (label, node) => h('div', { style: { display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '0' } },
      node, h('div.meta', {}, label));
    const orb = (cls, s = '1.7') => h('div.orb-hit', { style: { width: '150px', height: '150px' } }, h(`div.orb.${cls}`, { style: { '--s': s } }));
    const grid = h('div', { style: { display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0 8px', width: '100%' } });
    grid.append(cell('.orb.idle (1)', orb('idle', '1')), cell('.orb.flicker (1.7)', orb('flicker')), cell('.orb.out (1.4)', orb('out', '1.4')),
      cell('.orb.gold (1.7)', orb('gold')));
    el.append(grid);
    el.append(h('div.nights', {}, ...Array.from({ length: 7 }, (_, i) => h(`i${i < 3 ? '.lit' : ''}`))), h('div.meta', {}, '.nights 3 lit'));
    el.append(h('div.nights.gold', {}, ...Array.from({ length: 7 }, () => h('i.lit'))), h('div.meta', {}, '.nights.gold'));
  },
  async seals() {
    const el = await screen('scroll');
    el.style.gap = '12px';
    const a = seal(G.bija);
    a.setProgress(0.62);
    const b = seal(G.bija);
    b.classList.add('stamped');
    const c = seal(G.bija, { small: true });
    c.classList.add('stamped');
    const d = seal(G.bija, { small: true });
    d.classList.add('stamped');
    el.append(h('div', { style: { display: 'flex', gap: '30px', alignItems: 'center' } }, a, b), h('div.meta', {}, '.seal held 62%  ·  .seal.stamped'));
    el.append(h('div', { style: { display: 'flex', gap: '30px', alignItems: 'center' } }, c,
      h('div.plan-row.on', {}, h('div.ic', {}, d)), hexagram(sk.lot, { shown: true }), hexagram(sk.lot, { small: true, shown: true })),
    h('div.meta', {}, '.seal.small  ·  plan-row seal  ·  .hex  ·  .hex.small'));
    el.append(h('div.reading', { style: { display: 'contents' } }, h('div.bija-mark.on', { style: { opacity: 1, transform: 'none' } }, G.bija)));
  },
};

const view = P.get('v') || 'doors';
if (P.has('dust')) startDust();
await VIEWS[view]();

// Geometry and type of what is on screen, for the spec's tables. Called by shoot.mjs.
window.__metrics = () => {
  const pick = '.screen > *, .slot > *, .below > *, .row > *, .answers > *, .stack > *, .sheet-in > *, .help > *, .lotline, .reading > *, .doors > *, .cards > *, .plan-row, .giftbox > *, .datebox > *, .home-words > *, .hint.on, .corner, .orb, .nights i';
  const out = [];
  for (const n of document.querySelectorAll(pick)) {
    const r = n.getBoundingClientRect();
    if (!r.width && !r.height) continue;
    const cs = getComputedStyle(n);
    out.push({
      el: n.tagName.toLowerCase() + (typeof n.className === 'string' && n.className.trim() ? `.${n.className.trim().split(/\s+/).join('.')}` : ''),
      text: (n.textContent || '').trim().replace(/\s+/g, ' ').slice(0, 48),
      x: +r.left.toFixed(1), y: +r.top.toFixed(1), w: +r.width.toFixed(1), h: +r.height.toFixed(1),
      font: `${cs.fontStyle === 'italic' ? 'italic ' : ''}${cs.fontWeight} ${cs.fontSize}/${cs.lineHeight} ${cs.fontFamily.split(',')[0]}`,
      ls: cs.letterSpacing, color: cs.color, opacity: cs.opacity,
    });
  }
  return { view, W: innerWidth, H: innerHeight, T, B, out };
};
window.__ready = true;
