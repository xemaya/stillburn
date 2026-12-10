// Someone to talk to tonight: the lines, and the page for when the words are heavier than a lamp
// can hold. Reached from a crisis word anywhere in the flow, and at any time from Privacy & help.

import { h, screen } from './ui.js';
import { CRISIS } from './copy.js';

const LINKS = {
  'Call or text 988': 'tel:988',
  'Text HOME to 741741': 'sms:741741&body=HOME',
  'Call Samaritans on 116 123': 'tel:116123',
  'Text SHOUT to 85258': 'sms:85258&body=SHOUT',
};

/** The help lines, in el: a title, a word, the numbers, and what to do in danger. */
export function helpLines(el, { body = CRISIS.body } = {}) {
  el.append(h('h1', {}, CRISIS.title), h('p', {}, body));
  for (const [where, what] of CRISIS.lines) el.append(h('a', { href: LINKS[what] }, what, h('span', {}, where)));
  el.append(h('p', {}, CRISIS.danger));
}

/** When the words are heavier than a lamp can hold. */
export async function crisis() {
  const el = await screen('top', 'help');
  helpLines(el);
  const back = h('button.btn.quiet', {}, CRISIS.back);
  el.append(back);
  await new Promise((r) => back.addEventListener('click', r, { once: true }));
}
