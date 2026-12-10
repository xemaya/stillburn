// Before her words go to the model: one quiet page, once (App Review 5.1.2(i); Washington's My
// Health My Data Act; UK GDPR article 9. Doc 04 §6 items 9, 11 and 15, doc 12 §9).
// It names the provider, says what the model writes and that it is not a person, and asks two
// separate things: her words sent to that provider, and what she writes, which may touch on her
// health, used for this alone. Both, or her words stay on this phone and the lines are written ones.
// The server keeps her answer; it is asked again only when the notice or the provider changes.

import { h, screen, say, wait, choose } from './ui.js';
import { api, account } from './api.js';
import { AI_NOTICE } from './copy.js';

/** Whether her words may go to the model now: a model is on, and she agreed to the notice as it reads. */
export function aiAllowed(me = account.get()) {
  return Boolean(me?.ai?.on && me.consent?.granted);
}

/** Whether the notice must come first: a model is on, and she has not answered this notice for this provider. */
export function noticeDue(me = account.get()) {
  return Boolean(me?.ai?.on && !me.consent?.current);
}

/** Before she first tells a matter: the notice if it is due. Resolves with whether her words may go. */
export async function beforeTelling() {
  if (noticeDue()) await notice(await screen('scroll', 'notice'));
  return aiAllowed();
}

/** One of the two agreements: a ring she fills with a touch. */
function tick(text, onChange) {
  const b = h('button.tick', { type: 'button', role: 'checkbox', 'aria-checked': 'false' },
    h('span.box', { 'aria-hidden': 'true' }), h('span', {}, text));
  b.addEventListener('click', () => {
    const on = b.getAttribute('aria-checked') !== 'true';
    b.setAttribute('aria-checked', String(on));
    b.classList.toggle('on', on);
    onChange();
  });
  return b;
}

export function legalLinks() {
  const link = (href, text) => h('a', { href, target: '_blank', rel: 'noopener' }, text);
  return h('div.links', {}, link('/privacy.html', AI_NOTICE.privacy), link('/health-data.html', AI_NOTICE.healthData),
    link('/terms.html', AI_NOTICE.terms));
}

/**
 * The notice, written into el (a screen, or the Privacy & help sheet). Her answer is sent to the server
 * and kept there. Resolves true if she agreed to both, false if she keeps her words here. If the answer
 * can't be kept, her words stay here this time, and she is asked again next time.
 */
export async function notice(el, { me = account.get(), quick = false } = {}) {
  const p = me?.ai?.provider || AI_NOTICE.unset;
  el.append(h('div.meta', {}, AI_NOTICE.meta));
  const title = quick ? h('p.voice.small', {}, AI_NOTICE.title) : say(el, AI_NOTICE.title, { cls: 'voice small' });
  if (quick) el.append(title);
  const body = h('div.notice-body.fade', {},
    h('p', {}, AI_NOTICE.what(p)), h('p', {}, `${AI_NOTICE.who} ${AI_NOTICE.minors}`), h('p', {}, AI_NOTICE.kept(p)));
  const agree = h('button.btn', { type: 'button', disabled: true }, AI_NOTICE.agree);
  const ticks = [];
  const update = () => { agree.disabled = !ticks.every((t) => t.classList.contains('on')); };
  ticks.push(tick(AI_NOTICE.ai(p), update), tick(AI_NOTICE.health, update));
  const keep = h('button.btn.quiet', { type: 'button' }, AI_NOTICE.keep);
  const rest = h('div.fade.notice-rest', {},
    ...ticks, legalLinks(), h('div.row', {}, agree, keep),
    h('p.notice-foot', {}, `${AI_NOTICE.keepNote} ${AI_NOTICE.change}`));
  el.append(body, rest);
  if (!quick) await title.done;
  body.classList.add('on');
  if (!quick) await wait(500);
  rest.classList.add('on');

  const yes = await choose([[agree, true], [keep, false]]);
  agree.disabled = true;
  keep.disabled = true;
  try {
    await api.consent({ version: me?.ai?.version || AI_NOTICE.version, ai: yes, health: yes });
  } catch {
    return false;
  }
  return yes;
}
