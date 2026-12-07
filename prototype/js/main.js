import { BRANCHES, parseDate, natalBranch, dayBranch, dayMansion, relation, fmtDate } from './almanac.js';
import { HELD, READINGS, MANSIONS, QUADRANTS } from './content.js';
import { renderCompass, initCompassGestures } from './compass.js';
import { initWard } from './ward.js';
import { ShrineCard, initSanctuary } from './sanctuary.js';

const KEY = 'stillburn.proto.v2';
const DEFAULTS = { birth: '', held: '', onboarded: false, vow: '', lastSpoken: '', lastRitualAt: 0, dayOffset: 0 };
const state = Object.assign({}, DEFAULTS, JSON.parse(localStorage.getItem(KEY) || '{}'));
const $ = (id) => document.getElementById(id);

const data = await fetch('../data/guardians.json').then((r) => r.json());

const ctx = {
  state,
  save: () => localStorage.setItem(KEY, JSON.stringify(state)),
  now: () => { const d = new Date(); d.setDate(d.getDate() + state.dayOffset); return d; },
  natal: () => natalBranch(parseDate(state.birth || '1998-03-15')),
  guardian: () => data.guardians.find((g) => g.key === data.zodiac_branch_mapping[BRANCHES[ctx.natal()]]),
  guardianIndex: () => data.guardians.indexOf(ctx.guardian()),
  today: () => {
    const now = ctx.now(), n = ctx.natal(), d = dayBranch(now);
    return { natal: n, day: d, mansion: dayMansion(now), rel: relation(n, d) };
  }
};

/* ---------- Views ---------- */

function show(view) {
  document.querySelectorAll('.view').forEach((v) => v.classList.toggle('active', v.id === `view-${view}`));
  if (view === 'reveal') enterReveal();
  if (view === 'paywall') enterPaywall();
  railState();
}

const ward = initWard(ctx);
const sanctuary = initSanctuary(ctx);
const compassGestures = initCompassGestures($('compassStage'), $('compassPan'));
let screen = 1;

function go(n) {
  screen = n;
  show('app');
  document.querySelectorAll('.screen').forEach((s) => s.classList.toggle('active', s.id === `screen-${n}`));
  document.querySelectorAll('#index a').forEach((a) => a.classList.toggle('on', Number(a.dataset.go) === n));
  if (n === 1) enterCompass();
  if (n === 2) ward.enter();
  if (n === 3) sanctuary.enter();
}

function enterCompass() {
  const t = ctx.today(), g = ctx.guardian(), r = READINGS[t.rel], q = QUADRANTS[Math.floor(t.mansion / 7)];
  renderCompass($('compassPan'), { ...t, bija: g.bija_devanagari });
  $('c-date').textContent = fmtDate(ctx.now());
  $('c-natal').textContent = `YEAR OF THE ${BRANCHES[t.natal].toUpperCase()}`;
  $('c-title').textContent = r.title;
  $('c-pair').textContent = `${BRANCHES[t.day].toUpperCase()} DAY`;
  $('c-text').textContent = r.text;
  $('c-lodge').textContent = `${MANSIONS[t.mansion]} · ${q.name}, ${q.note}`;
}

/* ---------- Onboarding ---------- */

$('birthNext').addEventListener('click', () => {
  state.birth = $('birthInput').value || '1998-03-15';
  ctx.save();
  show('question');
});

HELD.forEach((h) => {
  const a = document.createElement('a');
  a.className = 'choice';
  a.textContent = h.line;
  a.addEventListener('click', () => { state.held = h.key; ctx.save(); show('reveal'); });
  $('heldList').appendChild(a);
});

function enterReveal() {
  const hint = $('revealHint'), next = $('revealNext');
  const card = new ShrineCard($('revealShrine'), ctx.guardian(), ctx.guardianIndex());
  hint.textContent = 'Clear the dust';
  next.classList.add('is-hidden');
  card.setDust(0.92);
  card.onClear = () => { hint.textContent = 'Turn the card'; };
  card.onFlip = (on) => { if (on) { hint.textContent = ''; next.classList.remove('is-hidden'); } };
}
$('revealNext').addEventListener('click', () => show('paywall'));

function enterPaywall() {
  const g = ctx.guardian();
  $('pwMeta').textContent = `${g.name.toUpperCase()} · ${g.meta_header.replace('NATAL GUARDIAN · ', '')}`;
  renderCompass($('paywallCompass'), { ...ctx.today(), bija: g.bija_devanagari });
}
document.querySelectorAll('#plans .plan').forEach((p) => p.addEventListener('click', () => {
  document.querySelectorAll('#plans .plan').forEach((x) => x.classList.toggle('sel', x === p));
  $('paywallGo').textContent = p.dataset.plan === 'year' ? 'Begin 3-day trial' : 'Subscribe';
}));
$('paywallGo').addEventListener('click', () => { state.onboarded = true; ctx.save(); go(1); });

/* ---------- Navigation inside the app ---------- */

document.querySelectorAll('[data-go]').forEach((a) => a.addEventListener('click', () => go(Number(a.dataset.go))));

/* ---------- Reviewer rail (not app UI) ---------- */

function railState() {
  const t = ctx.today(), g = ctx.guardian();
  $('railState').innerHTML = `生日 ${state.birth || '(未填)'} → ${BRANCHES[t.natal]} → ${g.name}<br>模拟日期 ${fmtDate(ctx.now())}<br>当日 ${BRANCHES[t.day]} 日 · ${MANSIONS[t.mansion]} 宿<br>关系 ${READINGS[t.rel].title}`;
}

$('rail').addEventListener('click', (e) => {
  const a = e.target.closest('a');
  if (!a) return;
  if (a.dataset.view) show(a.dataset.view);
  if (a.dataset.screen) go(Number(a.dataset.screen));
  if (a.dataset.act === 'reset') { localStorage.removeItem(KEY); location.hash = ''; location.reload(); }
  if (a.dataset.act === 'day-1' || a.dataset.act === 'day+1') {
    state.dayOffset += a.dataset.act === 'day+1' ? 1 : -1;
    ctx.save();
    ward.reset();
    if ($('view-app').classList.contains('active')) go(screen); else railState();
  }
  if (a.dataset.act === 'night') {
    if (state.lastRitualAt) state.lastRitualAt -= 26 * 36e5;
    ctx.save();
    go(3);
  }
});

/* ---------- Boot ---------- */

function fitPhone() {
  const wide = window.innerWidth > 760;
  $('phone').style.transform = wide ? `scale(${Math.min(1, (window.innerHeight - 24) / 844)})` : '';
}
window.addEventListener('resize', fitPhone);
fitPhone();

if (state.birth) $('birthInput').value = state.birth;
const hash = location.hash.replace('#', '');
if (/^[123]$/.test(hash)) go(Number(hash));
else if (['birth', 'question', 'reveal', 'paywall'].includes(hash)) show(hash);
else if (state.onboarded) go(1);
else show('birth');
