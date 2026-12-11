// Line drawings for the seal and the lot's six lines. (The four objects are images in img/objects/.)

import { h } from './ui.js';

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
