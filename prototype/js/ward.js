import { fmtShort } from './almanac.js';
import { READINGS, WARD_SEEDS } from './content.js';

const BURN_MS = 3400;   // full hold to burn the whole paper
const HOLD_MS = 320;    // press shorter than this is a tap (edit), not a hold

export function initWard(ctx) {
  const $ = (id) => document.getElementById(id);
  const talisman = $('talisman'), paper = $('tPaper'), words = $('tWords');
  const hint = $('wardHint'), seeds = $('wardSeeds'), next = $('wardNext');
  const canvas = $('wardSparks'), stage = $('wardStage');
  const g2 = canvas.getContext('2d');

  let text = '', burn = 0, holding = false, holdTimer = 0, lastTs = 0, done = false, prompt = '';
  const sparks = [];

  function render() {
    talisman.style.setProperty('--b', burn.toFixed(2));
    talisman.classList.toggle('is-burning', holding && burn > 0 && !done);
    talisman.classList.toggle('is-lit', burn > 0 && !done);
    talisman.classList.toggle('is-gone', done);
    if (document.activeElement !== words) {
      words.textContent = text || prompt;
      words.classList.toggle('is-empty', !text);
    }
    seeds.classList.toggle('is-hidden', !!text || done);
    next.classList.toggle('is-hidden', !done);
    hint.textContent = done ? 'It is set down.'
      : !text ? 'Touch the paper. Name it in a few words.'
        : burn > 0 ? 'Keep holding.' : 'Press and hold the paper. Let it burn.';
  }

  function setText(t) {
    text = t.trim().slice(0, 80);
    render();
  }

  function edit() {
    if (done || burn > 0) return;
    words.contentEditable = 'true';
    words.classList.remove('is-empty');
    words.textContent = text;
    words.focus();
  }
  words.addEventListener('blur', () => { words.contentEditable = 'false'; setText(words.textContent); });
  words.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); words.blur(); } });

  talisman.addEventListener('pointerdown', (e) => {
    if (done || document.activeElement === words) return;
    e.preventDefault();
    try { talisman.setPointerCapture(e.pointerId); } catch (err) { /* synthetic pointer */ }
    holdTimer = window.setTimeout(() => {
      holdTimer = 0;
      if (!text) return;
      holding = true;
      render();
    }, HOLD_MS);
  });
  const release = () => {
    if (holdTimer) { clearTimeout(holdTimer); holdTimer = 0; edit(); }
    holding = false;
    render();
  };
  talisman.addEventListener('pointerup', release);
  talisman.addEventListener('pointercancel', () => { clearTimeout(holdTimer); holdTimer = 0; holding = false; render(); });

  function fit() {
    const dpr = window.devicePixelRatio || 1, r = stage.getBoundingClientRect();
    if (!r.width) return;
    canvas.width = Math.round(r.width * dpr);
    canvas.height = Math.round(r.height * dpr);
    g2.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  function frame(ts) {
    const dt = Math.min(200, ts - lastTs || 16);
    lastTs = ts;
    if (holding && !done) {
      burn = Math.min(100, burn + dt / BURN_MS * 100);
      const pr = paper.getBoundingClientRect(), sr = stage.getBoundingClientRect();
      const k = stage.clientWidth / sr.width;
      const y = (pr.bottom - sr.top - pr.height * burn / 100) * k;
      for (let i = 0; i < 3; i++) {
        sparks.push({ x: (pr.left - sr.left + Math.random() * pr.width) * k, y, vx: (Math.random() - 0.5) * 30, vy: -150 - Math.random() * 170, life: 1, r: 0.7 + Math.random() * 1.5 });
      }
      if (burn >= 100) { done = true; holding = false; ctx.onWardBurned?.(); }
      render();
    }
    const w = canvas.width / (window.devicePixelRatio || 1), h = canvas.height / (window.devicePixelRatio || 1);
    g2.clearRect(0, 0, w, h);
    for (let i = sparks.length - 1; i >= 0; i--) {
      const p = sparks[i];
      p.x += (p.vx + Math.sin((ts + i * 97) / 420) * 14) * dt / 1000;
      p.y += p.vy * dt / 1000;
      p.vy *= 1 - 0.6 * dt / 1000;
      p.life -= dt / 2200;
      if (p.life <= 0) { sparks.splice(i, 1); continue; }
      // ember first, then cooling to ash
      const hot = p.life > 0.62;
      g2.fillStyle = hot ? `rgba(217,107,39,${p.life})` : `rgba(150,146,140,${p.life * 0.75})`;
      g2.beginPath();
      g2.arc(p.x, p.y, p.r, 0, Math.PI * 2);
      g2.fill();
    }
    requestAnimationFrame(frame);
  }
  window.addEventListener('resize', fit);
  requestAnimationFrame(frame);

  return {
    enter() {
      const g = ctx.guardian(), now = ctx.now();
      $('w-date').textContent = `WARD · ${fmtShort(now)}`;
      $('tSeal').textContent = g.bija_devanagari;
      $('tFoot').textContent = `SET DOWN · ${fmtShort(now)}`;
      prompt = READINGS[ctx.today().rel].ward;
      seeds.innerHTML = '';
      (WARD_SEEDS[ctx.state.held] || WARD_SEEDS.hesitation).forEach((line) => {
        const a = document.createElement('a');
        a.textContent = line;
        a.addEventListener('click', () => setText(line));
        seeds.appendChild(a);
      });
      fit();
      render();
    },
    reset() { text = ''; burn = 0; done = false; holding = false; sparks.length = 0; render(); }
  };
}
