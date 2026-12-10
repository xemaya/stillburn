// The mark: a light-drawn sign for the day she walks in (docs/review-2026-12-08/12-the-guardian-as-agent.md
// §3 and §11.1). The guardian's seed syllable in its seal at the top, the six lines of her lot in the
// middle, her star at the bottom, on one stroke of light. She traces it once, top to bottom, and keeps it
// as a picture. It comes with the lamp, is never sold on its own, and is never said to ward anything off.

import { h, screen, say, wait, hint, vanish, choose, FAST } from './ui.js';
import { api } from './api.js';
import { addDays, dayKey, mansionName, parseDayKey, weekdayOf } from './rules.js';
import { GUARDIANS, MARK } from './copy.js';
import { flare } from './fx.js';
import { markFor } from './asking.js';

const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const stampOf = (date, label) => (date ? `${DAY_NAMES[weekdayOf(date)]} · ${MONTHS[date.m - 1]} ${date.d}` : label);

/**
 * The mark for this matter, if it has one: for the day she walks in, or for the night the stars chose
 * for her to act. { bija, lot, natal, label: "For Friday", day: "2026-12-11" | null, stamp }
 */
export function markOf({ plan, reading, chart, sealed }) {
  const label = plan ? markFor(plan, sealed) : null;
  if (!label) return null;
  let date = null;
  if (plan.occasion && plan.occasionInDays != null) date = addDays(sealed, plan.occasionInDays);
  else if (plan.route === 'when' && reading.when?.day) date = parseDayKey(reading.when.day);
  return {
    bija: GUARDIANS[chart.guardian].bija,
    lot: reading.lot,
    natal: chart.natal,
    label,
    day: date ? dayKey(date) : null,
    stamp: stampOf(date, label),
  };
}

/**
 * The mark of the lamp she is keeping, made again from what the lamp keeps (its lot, the mark's label
 * and day) and her chart. Null if the lamp was given no mark. It goes when the lamp closes.
 */
export function markOfLamp(lamp, chart) {
  const m = lamp?.reading?.mark;
  const lot = lamp?.reading?.lot;
  if (!m?.label || !Array.isArray(lot?.lines) || !chart || !GUARDIANS[chart.guardian]) return null;
  return {
    bija: GUARDIANS[chart.guardian].bija,
    lot,
    natal: chart.natal,
    label: m.label,
    day: m.day || null,
    stamp: stampOf(m.day ? parseDayKey(m.day) : null, m.label),
  };
}

const PEARL = '#EAE6DD';
const CINNABAR = '#C8372D';
const NIGHT = '#0B0C0E';

// The mark is drawn in a 300 x 470 box; everything scales from it.
const W = 300;
const H = 470;
const SPINE = { x: 150, top: 26, bottom: 448 };
const SEAL = { x: 150, y: 74, r: 38 };
const HEX = { top: 172, gap: 24, width: 124, thick: 7 };
const STAR = { x: 150, y: 382, r: 11 };

/** Draw the mark at scale `s`, lit down to `lit` (0..1 of the spine), faint below it. */
function drawMark(ctx, { bija, lot, natal }, { s = 1, lit = 1, ox = 0, oy = 0 } = {}) {
  const litY = SPINE.top + (SPINE.bottom - SPINE.top) * lit;
  const pass = (bright) => {
    ctx.save();
    ctx.translate(ox, oy);
    ctx.scale(s, s);
    ctx.globalAlpha = bright ? 1 : 0.16;
    ctx.shadowColor = bright ? 'rgba(242, 226, 196, .55)' : 'transparent';
    ctx.shadowBlur = bright ? 10 * s : 0;
    ctx.lineCap = 'round';

    // The stroke of light it all hangs on, broken where the seal and the star sit.
    ctx.strokeStyle = PEARL;
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(SPINE.x, SPINE.top);
    ctx.lineTo(SPINE.x, SEAL.y - SEAL.r - 6);
    ctx.moveTo(SPINE.x, SEAL.y + SEAL.r + 6);
    ctx.lineTo(SPINE.x, HEX.top - 14);
    ctx.moveTo(SPINE.x, HEX.top + HEX.gap * 5 + HEX.thick + 14);
    ctx.lineTo(SPINE.x, STAR.y - STAR.r - 8);
    ctx.moveTo(SPINE.x, STAR.y + STAR.r + 8);
    ctx.lineTo(SPINE.x, SPINE.bottom);
    ctx.stroke();

    // The seal, cinnabar, with the guardian's seed syllable.
    ctx.strokeStyle = CINNABAR;
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(SEAL.x, SEAL.y, SEAL.r, 0, Math.PI * 2);
    ctx.stroke();
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(SEAL.x, SEAL.y, SEAL.r - 6, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = CINNABAR;
    ctx.font = '600 30px "Noto Serif Devanagari", serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(bija, SEAL.x, SEAL.y + 3);

    // The six lines, bottom first; the moving line in cinnabar.
    const x0 = SPINE.x - HEX.width / 2;
    lot.lines.forEach((whole, i) => {
      const y = HEX.top + HEX.gap * (5 - i);
      ctx.fillStyle = i + 1 === lot.moving ? CINNABAR : PEARL;
      if (whole) ctx.fillRect(x0, y, HEX.width, HEX.thick);
      else {
        const part = HEX.width * 0.41;
        ctx.fillRect(x0, y, part, HEX.thick);
        ctx.fillRect(x0 + HEX.width - part, y, part, HEX.thick);
      }
    });

    // Her star: four points of light, and its name.
    ctx.fillStyle = PEARL;
    ctx.beginPath();
    for (let k = 0; k < 8; k++) {
      const a = (Math.PI / 4) * k - Math.PI / 2;
      const r = k % 2 ? STAR.r * 0.28 : STAR.r;
      ctx.lineTo(STAR.x + Math.cos(a) * r, STAR.y + Math.sin(a) * r);
    }
    ctx.closePath();
    ctx.fill();
    ctx.font = '400 10px "JetBrains Mono", ui-monospace, monospace';
    ctx.letterSpacing = '3px';
    ctx.fillText(mansionName(natal).toUpperCase(), STAR.x + 1.5, STAR.y + 34);
    ctx.restore();
  };

  pass(false);
  if (lit <= 0) return;
  ctx.save();
  ctx.beginPath();
  ctx.rect(0, 0, ctx.canvas.width, oy + litY * s);
  ctx.clip();
  pass(true);
  ctx.restore();
}

/** The picture she keeps: the mark lit, on the night, with what it is for. */
export async function markImage(mark) {
  await document.fonts.load('600 30px "Noto Serif Devanagari"').catch(() => {});
  const c = document.createElement('canvas');
  c.width = 1080;
  c.height = 1620;
  const ctx = c.getContext('2d');
  ctx.fillStyle = NIGHT;
  ctx.fillRect(0, 0, c.width, c.height);
  const glow = ctx.createRadialGradient(540, 760, 20, 540, 760, 760);
  glow.addColorStop(0, 'rgba(242, 226, 196, .10)');
  glow.addColorStop(1, 'rgba(242, 226, 196, 0)');
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, c.width, c.height);
  const s = 2.7;
  drawMark(ctx, mark, { s, lit: 1, ox: 540 - (W / 2) * s, oy: 150 });
  ctx.fillStyle = 'rgba(234, 230, 221, .55)';
  ctx.font = '400 30px "JetBrains Mono", ui-monospace, monospace';
  ctx.letterSpacing = '9px';
  ctx.textAlign = 'center';
  ctx.fillText(mark.stamp.toUpperCase(), 540, 108);
  ctx.fillStyle = 'rgba(234, 230, 221, .28)';
  ctx.font = '400 22px "JetBrains Mono", ui-monospace, monospace';
  ctx.letterSpacing = '8px';
  ctx.fillText('STILLBURN', 540, 1560);
  return new Promise((r) => c.toBlob(r, 'image/png'));
}

/** Keep the picture: the share sheet where there is one (save to Photos), a download where not. */
async function keep(blob) {
  const file = new File([blob], MARK.file, { type: 'image/png' });
  if (navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file] });
      return true;
    } catch (e) {
      if (e?.name === 'AbortError') return false;
    }
  }
  const url = URL.createObjectURL(blob);
  const a = h('a', { href: url, download: MARK.file });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
  return true;
}

/**
 * Give the mark: she traces it once, top to bottom, and may keep it.
 * mark: { bija, lot, natal, label ("For Friday"), dayText ("Friday, Dec 11" or null) }
 * lampLit: the lamp was already lit in the clearing, so she goes back to it rather than lighting it.
 */
export async function giveMark(mark, { lampLit = false } = {}) {
  await document.fonts.load('600 30px "Noto Serif Devanagari"').catch(() => {});
  const el = await screen();
  const v = say(el, MARK.give(mark.label), { cls: 'voice small' });
  const canvas = h('canvas.mark', { 'aria-label': MARK.aria });
  el.append(canvas);
  const box = () => canvas.getBoundingClientRect();
  const dpr = Math.min(2, window.devicePixelRatio || 1);
  const size = () => {
    const r = box();
    canvas.width = Math.round(r.width * dpr);
    canvas.height = Math.round(r.height * dpr);
  };
  size();
  const ctx = canvas.getContext('2d');
  let lit = 0;
  const paint = () => {
    const r = box();
    const s = (r.width / W) * dpr;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    drawMark(ctx, mark, { s, lit });
    // The point of light where her finger has brought it.
    if (lit > 0 && lit < 1) {
      const y = (SPINE.top + (SPINE.bottom - SPINE.top) * lit) * s;
      const g = ctx.createRadialGradient(SPINE.x * s, y, 0, SPINE.x * s, y, 16 * s);
      g.addColorStop(0, 'rgba(255, 246, 228, .95)');
      g.addColorStop(1, 'rgba(255, 246, 228, 0)');
      ctx.fillStyle = g;
      ctx.fillRect(SPINE.x * s - 16 * s, y - 16 * s, 32 * s, 32 * s);
    }
  };
  paint();
  await v.done;
  const tip = hint(el, MARK.hint, 1200);

  // Trace: her finger has to stay near the stroke and move down it, a little at a time.
  await new Promise((resolve) => {
    let down = false;
    const toMark = (e) => {
      const r = box();
      return { x: ((e.clientX - r.left) / r.width) * W, y: ((e.clientY - r.top) / r.height) * H };
    };
    const move = (e) => {
      if (!down) return;
      const p = toMark(e);
      const at = SPINE.top + (SPINE.bottom - SPINE.top) * lit;
      if (Math.abs(p.x - SPINE.x) > 46 || p.y < at - 70 || p.y > at + 70) return;
      lit = Math.max(lit, Math.min(1, (p.y - SPINE.top) / (SPINE.bottom - SPINE.top)));
      paint();
      if (lit >= 0.97) finish();
    };
    const start = (e) => {
      e.preventDefault();
      canvas.setPointerCapture?.(e.pointerId);
      down = true;
      tip.classList.remove('on');
      if (FAST) { lit = 1; return finish(); }
      move(e);
    };
    const end = () => { down = false; };
    const finish = () => {
      lit = 1;
      paint();
      canvas.removeEventListener('pointerdown', start);
      canvas.removeEventListener('pointermove', move);
      resolve();
    };
    canvas.addEventListener('pointerdown', start);
    canvas.addEventListener('pointermove', move);
    canvas.addEventListener('pointerup', end);
    canvas.addEventListener('pointercancel', end);
  });
  tip.clear();
  const r = box();
  flare(r.left + r.width / 2, r.top + (SEAL.y / H) * r.height, { r: 46, color: '#F6C9A8' });
  canvas.classList.add('lit');
  await vanish(v, 400);

  const blob = markImage(mark);
  const d = say(el, MARK.done, { cls: 'voice small', before: canvas });
  await d.done;
  const save = h('button.btn', {}, MARK.save);
  const next = h('button.btn.quiet', {}, lampLit ? MARK.back : MARK.next);
  const row = h('div.row', {}, save, next);
  el.append(row);
  let saved = false;
  for (;;) {
    const pick = await choose([[save, 'save'], [next, 'next']]);
    if (pick === 'next') break;
    saved = (await keep(await blob)) || saved;
    if (saved) {
      save.textContent = MARK.saved;
      save.disabled = true;
    }
  }
  api.event('mark', { saved });
  await wait(200);
}

let showing = false;

/**
 * The mark again, opened from the lamp at rest: lit as she traced it, with its day, over the lamp.
 * She may keep the picture, or go back to the lamp.
 */
export async function showMark(mark) {
  if (showing) return;
  showing = true;
  const from = document.activeElement;
  await document.fonts.load('600 30px "Noto Serif Devanagari"').catch(() => {});
  const canvas = h('canvas.mark.lit', { role: 'img', 'aria-label': MARK.aria });
  const save = h('button.btn', { type: 'button' }, MARK.save);
  const back = h('button.btn.quiet', { type: 'button' }, MARK.back);
  const inner = h('div.sheet-in.mark-again', {}, h('div.meta', {}, mark.stamp), canvas, h('div.row', {}, save, back));
  const sheet = h('div.sheet', { role: 'dialog', 'aria-modal': 'true', 'aria-label': MARK.aria, tabindex: '-1' }, inner);
  document.body.append(sheet);
  const r = canvas.getBoundingClientRect();
  const dpr = Math.min(2, window.devicePixelRatio || 1);
  canvas.width = Math.round(r.width * dpr);
  canvas.height = Math.round(r.height * dpr);
  drawMark(canvas.getContext('2d'), mark, { s: (r.width / W) * dpr, lit: 1 });
  sheet.classList.add('in');
  sheet.focus();

  const onKey = (e) => { if (e.key === 'Escape') back.click(); };
  document.addEventListener('keydown', onKey);
  const blob = markImage(mark);
  let saved = false;
  for (;;) {
    const pick = await choose([[save, 'save'], [back, 'back']]);
    if (pick === 'back') break;
    saved = (await keep(await blob)) || saved;
    if (saved) {
      save.textContent = MARK.saved;
      save.disabled = true;
    }
  }
  document.removeEventListener('keydown', onKey);
  api.event('markAgain', { saved });
  sheet.classList.remove('in');
  setTimeout(() => sheet.remove(), 400);
  from?.focus?.();
  showing = false;
}
