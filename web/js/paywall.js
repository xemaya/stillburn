// The next lamp (doc 07 §9.1). The first lamp is free. A new matter after it needs a lamp of its own,
// and it is offered once she has been heard ("This is it") and before the lot is cast: when a new
// trouble is in front of her, not before she has said it. Never at the tying of a lamp (doc 10 §8),
// and never between the reading and its lamp (doc 10 §7). The doors say so first, so it is no surprise.
// The web preview has no App Store: with the server's preview switch on, the next lamp is given here.
// In the app, the two packs are bought here with StoreKit, and the server counts what Apple signed.

import { h, screen, say, wait, choose } from './ui.js';
import { api } from './api.js';
import { PAYWALL, VOW } from './copy.js';

/** The two packs, as the app sells them. Their prices come from the App Store. */
export function packs() {
  return h('div.packs.fade', {},
    ...VOW.packs.map(([name, note]) => h('div.pack', {}, h('div.pack-name', {}, name), h('div.note', {}, note))));
}

/** Her lamps as the server counts them now. Null if the server can't be asked. */
export async function lampsLeft() {
  const me = await api.me().catch(() => null);
  return me?.wallet || null;
}

/**
 * A lamp for the matter she has just confirmed. Resolves true to go on to the lot, false if she sets
 * it down for now. If the server can't be asked, she goes on: the lamp is kept on this phone, as it
 * is whenever the server is away.
 */
export async function lampFor() {
  const w = await lampsLeft();
  if (!w || w.balance >= 1) return true;
  const el = await screen();
  el.append(h('div.meta', {}, PAYWALL.meta));
  await say(el, PAYWALL.line, { cls: 'voice small' }).done;
  const shown = packs();
  const note = h('div.note.fade', {}, w.gift ? VOW.preview : PAYWALL.previewOff);
  const light = w.gift ? h('button.btn', {}, PAYWALL.light) : null;
  const later = h('button.btn.quiet', {}, VOW.later);
  const row = h('div.row.fade', {}, ...(light ? [light] : []), later);
  el.append(shown, note, row);
  await wait(60);
  for (const x of [shown, note, row]) x.classList.add('on');
  for (;;) {
    const choice = await choose([...(light ? [[light, 'gift']] : []), [later, 'later']]);
    api.event('paywall', { choice });
    if (choice === 'later') return false;
    light.disabled = true;
    const r = await api.gift().catch(() => null);
    if (r?.wallet?.balance >= 1) return true;
    light.disabled = false;
  }
}
