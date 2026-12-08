// Line drawings for the four objects, the seal, and the lot's six lines.

import { h } from './ui.js';

const line = 'fill="none" stroke="currentColor" stroke-width="1.25" stroke-linecap="round" stroke-linejoin="round"';

export const OBJECT_SVG = {
  lamp: `<svg viewBox="0 0 64 64" ${line}>
    <path d="M32 9c3.6 5.2 5.8 8.4 5.8 12.2a5.8 5.8 0 0 1-11.6 0C26.2 17.4 28.4 14.2 32 9z"/>
    <path d="M32 27v6"/>
    <path d="M17 35h30c-.6 8.2-6.8 13.6-15 13.6S17.6 43.2 17 35z"/>
    <path d="M26 53.5h12"/></svg>`,
  key: `<svg viewBox="0 0 64 64" ${line}>
    <circle cx="21" cy="21" r="9.5"/><circle cx="21" cy="21" r="3.2"/>
    <path d="M27.8 27.8 52 52"/><path d="M45.5 45.5 51 40"/><path d="M40.5 40.5 45 36"/></svg>`,
  thread: `<svg viewBox="0 0 64 64" fill="none" stroke="#C8372D" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round">
    <path d="M8 46c7-1 9-14 17-17 7-2.6 13 4 9.6 9.4-3.4 5.4-12.6 1.6-9.2-6.4C29 23.6 41 20 46.5 25.5 51 30 52 38 57 40"/></svg>`,
  paper: `<svg viewBox="0 0 64 64" ${line}>
    <path d="M12 20.5 32 13l20 7.5v24L32 52l-20-7.5z"/><path d="M32 13v39"/>
    <path d="M18 27.5l8 3M18 33.5l8 3"/></svg>`,
};

/** The seal: a rough cinnabar ring with the guardian's seed syllable. */
export function seal(bija, { small = false } = {}) {
  const el = h(`div.seal${small ? '.small' : ''}`, { role: 'button', 'aria-label': 'Seal' });
  el.innerHTML = `<svg viewBox="0 0 120 120" aria-hidden="true">
    <defs><filter id="rough-${small ? 's' : 'l'}"><feTurbulence type="fractalNoise" baseFrequency="1.1" numOctaves="2" seed="7"/>
    <feDisplacementMap in="SourceGraphic" scale="2.6"/></filter></defs>
    <circle class="disc" cx="60" cy="60" r="54" filter="url(#rough-${small ? 's' : 'l'})"/>
    <circle cx="60" cy="60" r="54" fill="none" stroke="#C8372D" stroke-width="4.5" filter="url(#rough-${small ? 's' : 'l'})"/>
    <circle cx="60" cy="60" r="47" fill="none" stroke="#C8372D" stroke-width="1" opacity=".7" filter="url(#rough-${small ? 's' : 'l'})"/>
    <circle class="progress" cx="60" cy="60" r="63" stroke-dasharray="0 400" transform="rotate(-90 60 60)"/>
  </svg>`;
  el.append(h('span.bija', {}, bija));
  el.setProgress = (p) => {
    const c = 2 * Math.PI * 63;
    el.querySelector('.progress').setAttribute('stroke-dasharray', `${(c * p).toFixed(1)} 400`);
  };
  return el;
}

/** The six lines of the lot, bottom first. The moving line is cinnabar. */
export function hexagram(lot, { small = false, shown = false } = {}) {
  const el = h(`div.hex${small ? '.small' : ''}`, { 'aria-label': `Lot ${lot.number}` });
  lot.lines.forEach((whole, i) => {
    const ln = h(`div.ln.${whole ? 'whole' : 'broken'}${i + 1 === lot.moving ? '.moving' : ''}${shown ? '.on' : ''}`);
    ln.append(h('i'));
    if (!whole) ln.append(h('i'));
    el.append(ln);
  });
  return el;
}
