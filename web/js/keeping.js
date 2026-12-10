// Privacy & help: a quiet sheet over whatever screen she is on, reached from a word in the top
// corner of the resting screens (the doors, the lamp at rest, the sanctuary). It says what is kept
// and where, lets her change her answer to the notice, links the privacy notice and the terms, and
// has someone to talk to tonight. Closing it leaves the screen under it as it was.

import { h } from './ui.js';
import { api, account } from './api.js';
import { KEEPING } from './copy.js';
import { aiAllowed, legalLinks, notice } from './consent.js';
import { helpLines } from './help.js';

/** The way in: a quiet word in the top corner of a resting screen. */
export function keepingEntry(el) {
  const b = h('button.corner', { type: 'button' }, KEEPING.entry);
  b.addEventListener('click', () => openKeeping());
  el.append(b);
  return b;
}

let openSheet = null;

export function openKeeping() {
  if (openSheet) return;
  const inner = h('div.sheet-in');
  const sheet = h('div.sheet', { role: 'dialog', 'aria-modal': 'true', 'aria-label': KEEPING.entry, tabindex: '-1' }, inner);
  const close = () => {
    sheet.classList.remove('in');
    document.removeEventListener('keydown', onKey);
    setTimeout(() => sheet.remove(), 400);
    openSheet = null;
  };
  const onKey = (e) => { if (e.key === 'Escape') close(); };
  document.addEventListener('keydown', onKey);
  openSheet = { sheet, inner, close };
  document.body.append(sheet);
  sheet.getBoundingClientRect();
  sheet.classList.add('in');
  mainView();
  sheet.focus();
}

/** Clear the sheet and start a view at its top. Null once the sheet has been closed. */
function view() {
  if (!openSheet) return null;
  const { sheet, inner } = openSheet;
  inner.replaceChildren();
  sheet.scrollTop = 0;
  return inner;
}

const button = (text, cls, onClick) => {
  const b = h(`button.btn${cls}`, { type: 'button' }, text);
  b.addEventListener('click', onClick);
  return b;
};

function mainView() {
  const el = view();
  if (!el) return;
  const me = account.get();
  el.append(h('div.meta', {}, KEEPING.entry), h('h1', {}, KEEPING.title), h('p', {}, KEEPING.phone), h('p', {}, KEEPING.server));

  // Her answer to the notice, and the way to change it.
  el.append(h('h2', {}, KEEPING.aiMeta));
  const p = me?.ai?.provider;
  if (!me?.ai?.on) el.append(h('p', {}, KEEPING.aiNone));
  else if (aiAllowed(me)) {
    el.append(h('p', {}, KEEPING.aiOn(p || KEEPING.unset)));
    el.append(button(KEEPING.stop, '.quiet.left', async (e) => {
      e.currentTarget.disabled = true;
      await api.consent({ version: me.ai.version, ai: false, health: false }).catch(() => {});
      mainView();
    }));
  } else {
    el.append(h('p', {}, KEEPING.aiOff));
    el.append(button(KEEPING.read, '.quiet.left', () => noticeView()));
  }
  el.append(legalLinks());

  el.append(h('h2', {}, KEEPING.helpMeta));
  el.append(button(KEEPING.help, '.left', () => helpView()));
  el.append(button(KEEPING.close, '.quiet.left', () => openSheet.close()));
}

async function noticeView() {
  const el = view();
  if (!el) return;
  el.classList.add('notice');
  await notice(el, { quick: true });
  el.classList.remove('notice');
  mainView();
}

function helpView() {
  const el = view();
  if (!el) return;
  const box = h('div.help.helpbox');
  helpLines(box, { body: KEEPING.helpBody });
  el.append(box, button(KEEPING.back, '.quiet.left', () => mainView()));
}
