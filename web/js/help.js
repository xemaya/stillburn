// Someone to talk to tonight: the lines, and the page for when the words are heavier than a lamp
// can hold. Reached from a crisis word anywhere in the flow, and at any time from Privacy & help.

import { h, screen } from './ui.js';
import { CRISIS } from './copy.js';
import { countryOf } from './where.js';

const away = { target: '_blank', rel: 'noopener' };
const line = (what, who, href) => h('a', { href, ...(href.startsWith('https:') ? away : {}) }, what, h('span', {}, who));

/**
 * The help lines, in el: a title, a word, the lines where she is, what to do in danger, and the
 * public page with every country's lines, in case the phone has her in the wrong place.
 */
export function helpLines(el, { body = CRISIS.body } = {}) {
  const where = countryOf();
  el.append(h('h1', {}, CRISIS.title), h('p', {}, body));
  for (const [what, who, href] of CRISIS.lines[where] || CRISIS.lines.other) el.append(line(what, who, href));
  const sos = CRISIS.emergency[where];
  if (sos) el.append(h('p', {}, CRISIS.danger), line(`Call ${sos.join(' or ')}`, CRISIS.emergencyName, `tel:${sos[0]}`));
  else el.append(h('p', {}, CRISIS.dangerElsewhere));
  el.append(h('a.more', { href: '/crisis.html', ...away }, CRISIS.everywhere));
}

/** When the words are heavier than a lamp can hold. */
export async function crisis() {
  const el = await screen('top', 'help');
  helpLines(el);
  const back = h('button.btn.quiet', {}, CRISIS.back);
  el.append(back);
  await new Promise((r) => back.addEventListener('click', r, { once: true }));
}
