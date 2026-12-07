import { fmtDate } from './almanac.js';

const CLEAR_AT = 0.5;    // share of dust wiped before the card counts as clear
const SEAL_MS = 900;     // hold needed to seal

/* ---------- Placeholder woodcut (stands in for the 8 commissioned plates) ---------- */

function drawArt(canvas, idx) {
  const dpr = window.devicePixelRatio || 1;
  const w = canvas.clientWidth, h = canvas.clientHeight;
  canvas.width = Math.round(w * dpr);
  canvas.height = Math.round(h * dpr);
  const c = canvas.getContext('2d');
  c.setTransform(canvas.width / 290, 0, 0, canvas.height / 387, 0, 0);
  c.fillStyle = '#0B0C0E';
  c.fillRect(0, 0, 290, 387);
  const ink = (a) => `rgba(234,230,221,${a})`;
  c.lineCap = 'round';

  const arch = (inset) => {
    const r = 127 - inset;
    c.beginPath();
    c.moveTo(18 + inset, 371 - inset);
    c.lineTo(18 + inset, 145);
    c.arc(145, 145, r, Math.PI, 0);
    c.lineTo(272 - inset, 371 - inset);
    c.closePath();
  };

  // woodblock hatching inside the arch
  c.save();
  arch(0);
  c.clip();
  c.strokeStyle = ink(0.07);
  c.lineWidth = 0.5;
  for (let y = 20; y < 372; y += 4) { c.beginPath(); c.moveTo(18, y); c.lineTo(272, y); c.stroke(); }
  c.restore();

  c.strokeStyle = ink(0.8); c.lineWidth = 0.9; arch(0); c.stroke();
  c.strokeStyle = ink(0.32); c.lineWidth = 0.6; arch(6); c.stroke();

  // mandorla and halo
  c.strokeStyle = ink(0.28);
  c.beginPath(); c.ellipse(145, 212, 94, 132, 0, 0, Math.PI * 2); c.stroke();
  c.strokeStyle = ink(0.7); c.lineWidth = 0.8;
  c.beginPath(); c.arc(145, 150, 58, 0, Math.PI * 2); c.stroke();
  const rays = 32 + idx * 4;
  c.strokeStyle = ink(0.42); c.lineWidth = 0.6;
  for (let i = 0; i < rays; i++) {
    const a = i / rays * Math.PI * 2, r0 = 62, r1 = 62 + (i % 2 ? 9 : 17);
    c.beginPath(); c.moveTo(145 + Math.cos(a) * r0, 150 + Math.sin(a) * r0); c.lineTo(145 + Math.cos(a) * r1, 150 + Math.sin(a) * r1); c.stroke();
  }

  // seated figure
  c.fillStyle = '#0B0C0E';
  c.strokeStyle = ink(0.86); c.lineWidth = 1;
  c.beginPath();
  c.moveTo(112, 184); c.quadraticCurveTo(145, 168, 178, 184);
  c.quadraticCurveTo(196, 222, 204, 262); c.lineTo(86, 262); c.quadraticCurveTo(94, 222, 112, 184);
  c.closePath(); c.fill(); c.stroke();
  c.beginPath(); c.arc(145, 152, 17, 0, Math.PI * 2); c.fill(); c.stroke();
  c.beginPath(); c.arc(145, 133, 6, Math.PI, 0); c.stroke();
  c.strokeStyle = ink(0.4); c.lineWidth = 0.6;
  for (let i = 0; i < 5; i++) {
    c.beginPath(); c.moveTo(118 + i * 4, 196 + i * 9); c.quadraticCurveTo(145, 206 + i * 11, 172 - i * 4, 196 + i * 9); c.stroke();
  }
  c.strokeStyle = ink(0.86); c.lineWidth = 1;
  c.beginPath(); c.ellipse(145, 240, 19, 7, 0, 0, Math.PI * 2); c.fill(); c.stroke();
  c.beginPath(); c.ellipse(145, 266, 66, 19, 0, 0, Math.PI * 2); c.fill(); c.stroke();

  // lotus seat
  c.strokeStyle = ink(0.7); c.lineWidth = 0.8;
  for (let i = -4; i <= 4; i++) {
    const x = 145 + i * 17;
    c.beginPath(); c.moveTo(x - 10, 290); c.quadraticCurveTo(x, 268 - Math.abs(i) * -1.5, x + 10, 290); c.quadraticCurveTo(x, 302, x - 10, 290); c.stroke();
  }
  c.beginPath(); c.ellipse(145, 305, 84, 9, 0, 0, Math.PI * 2); c.stroke();
}

/* ---------- The shrine card: dust on the front, typography on the back ---------- */

export class ShrineCard {
  constructor(root, guardian, idx) {
    this.root = root;
    this.g = guardian;
    this.clarity = 1;
    this.cleared = true;
    this.onClear = null;
    this.onFlip = null;
    this.onVowHold = null;
    root.innerHTML = `
      <div class="flipper">
        <div class="face front">
          <canvas class="art"></canvas>
          <div class="front-cap"><span class="deva">${guardian.front_devanagari}</span><span class="name">${guardian.name}</span></div>
          <canvas class="dust"></canvas>
          <button class="flip-btn" aria-label="Turn the card"><svg viewBox="0 0 24 24"><path d="M4 9a8 8 0 0 1 14-3l2 2M20 15a8 8 0 0 1-14 3l-2-2M20 4v4h-4M4 20v-4h4"/></svg></button>
        </div>
        <div class="face back">
          <div class="b-top"><span class="meta">${guardian.meta_header}</span>
            <button class="flip-btn" aria-label="Turn the card"><svg viewBox="0 0 24 24"><path d="M4 9a8 8 0 0 1 14-3l2 2M20 15a8 8 0 0 1-14 3l-2-2M20 4v4h-4M4 20v-4h4"/></svg></button></div>
          <div class="b-med"><span>${guardian.bija_devanagari}</span></div>
          <h3 class="b-name">${guardian.name}</h3>
          <p class="b-epithet">${guardian.epithet}</p>
          <p class="b-mirror">${guardian.psychological_mirror}</p>
          <div class="b-foot">
            <p class="micro">HEART MANTRA</p><p class="b-mantra">${guardian.heart_mantra}</p>
            <div class="b-vow is-hidden"><p class="micro red">SEALED VOW</p><p class="b-vow-text"></p>
              <div class="b-spoken is-hidden"><p class="micro">LAST SPOKEN</p><p class="b-spoken-text"></p></div></div>
            <div class="b-release is-hidden"><p class="b-vow-text">Set this vow down?</p><p><a class="mini-link" data-r="yes">Set it down</a> &nbsp;·&nbsp; <a class="mini-link" data-r="no">Keep it</a></p></div>
          </div>
        </div>
      </div>`;
    this.flipper = root.querySelector('.flipper');
    this.art = root.querySelector('.art');
    this.dust = root.querySelector('.dust');
    drawArt(this.art, idx);
    root.querySelectorAll('.flip-btn').forEach((b) => b.addEventListener('click', (e) => { e.stopPropagation(); this.flip(!this.flipped); }));
    this._bindDust();
    this._bindVowHold();
  }

  flip(on) {
    if (on && !this.cleared) return;
    this.flipped = on;
    this.flipper.classList.toggle('is-flipped', on);
    if (!on) this._release(false);
    this.onFlip?.(on);
  }

  setBack({ vow, lastSpoken }) {
    const box = this.root.querySelector('.b-vow');
    box.classList.toggle('is-hidden', !vow);
    this.root.querySelector('.back').classList.toggle('has-vow', !!vow);
    box.querySelector('.b-vow-text').textContent = vow ? `“${vow}”` : '';
    const sp = this.root.querySelector('.b-spoken');
    sp.classList.toggle('is-hidden', !lastSpoken);
    sp.querySelector('.b-spoken-text').textContent = lastSpoken || '';
  }

  _release(show) {
    this.root.querySelector('.b-release').classList.toggle('is-hidden', !show);
    const box = this.root.querySelector('.b-vow');
    if (show) box.classList.add('is-hidden');
    else if (box.querySelector('.b-vow-text').textContent) box.classList.remove('is-hidden');
  }

  _bindVowHold() {
    const box = this.root.querySelector('.b-vow');
    let t = 0;
    box.addEventListener('pointerdown', () => { t = window.setTimeout(() => this._release(true), 650); });
    ['pointerup', 'pointerleave', 'pointercancel'].forEach((ev) => box.addEventListener(ev, () => clearTimeout(t)));
    this.root.querySelectorAll('.b-release a').forEach((a) => a.addEventListener('click', () => {
      if (a.dataset.r === 'yes') this.onVowHold?.();
      this._release(false);
    }));
  }

  /* amount: 0 = clean, 1 = buried */
  setDust(amount) {
    const cv = this.dust, dpr = window.devicePixelRatio || 1;
    cv.width = Math.round(cv.clientWidth * dpr);
    cv.height = Math.round(cv.clientHeight * dpr);
    const c = cv.getContext('2d'), w = cv.width, h = cv.height;
    cv.style.opacity = '1';
    c.clearRect(0, 0, w, h);
    this.cleared = amount <= 0;
    this.clarity = this.cleared ? 1 : 0;
    this.root.classList.toggle('is-dusty', !this.cleared);
    if (this.cleared) return;
    c.fillStyle = `rgba(158,153,142,${0.42 + amount * 0.6})`;
    c.fillRect(0, 0, w, h);
    for (let i = 0; i < 260; i++) {
      c.fillStyle = `rgba(${200 + Math.random() * 30 | 0},${196 + Math.random() * 24 | 0},${182 + Math.random() * 20 | 0},${Math.random() * 0.07})`;
      c.beginPath(); c.arc(Math.random() * w, Math.random() * h, (4 + Math.random() * 46) * dpr, 0, Math.PI * 2); c.fill();
    }
    for (let i = 0; i < 5200; i++) {
      c.fillStyle = Math.random() < 0.5 ? 'rgba(240,236,226,0.16)' : 'rgba(60,58,54,0.14)';
      c.fillRect(Math.random() * w, Math.random() * h, dpr, dpr);
    }
    const g = c.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, 'rgba(120,116,108,0)');
    g.addColorStop(1, `rgba(120,116,108,${0.25 * amount})`);
    c.fillStyle = g;
    c.fillRect(0, 0, w, h);
  }

  _bindDust() {
    const cv = this.dust;
    let last = null, sampleAt = 0;
    const local = (e) => {
      const r = cv.getBoundingClientRect(), k = cv.width / r.width;
      return [(e.clientX - r.left) * k, (e.clientY - r.top) * k];
    };
    const dab = (x, y) => {
      const c = cv.getContext('2d'), r = 34 * (window.devicePixelRatio || 1);
      c.globalCompositeOperation = 'destination-out';
      const g = c.createRadialGradient(x, y, 0, x, y, r);
      g.addColorStop(0, 'rgba(0,0,0,0.85)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      c.fillStyle = g;
      c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill();
      c.globalCompositeOperation = 'source-over';
    };
    const sample = () => {
      const c = cv.getContext('2d'), d = c.getImageData(0, 0, cv.width, cv.height).data;
      let sum = 0, n = 0;
      for (let i = 3; i < d.length; i += 4 * 23) { sum += d[i] < 70 ? 1 : 0; n++; }
      this.clarity = sum / n;
      if (this.clarity >= CLEAR_AT) this._finishClear();
    };
    cv.addEventListener('pointerdown', (e) => {
      if (this.cleared) return;
      cv.setPointerCapture(e.pointerId);
      last = local(e);
      dab(...last);
      this.root.classList.add('is-touched');
    });
    cv.addEventListener('pointermove', (e) => {
      if (!last || this.cleared) return;
      const p = local(e), dist = Math.hypot(p[0] - last[0], p[1] - last[1]), step = 9 * (window.devicePixelRatio || 1);
      for (let s = step; s <= dist; s += step) dab(last[0] + (p[0] - last[0]) * s / dist, last[1] + (p[1] - last[1]) * s / dist);
      dab(...p);
      last = p;
      if (performance.now() > sampleAt) { sampleAt = performance.now() + 260; sample(); }
    });
    const end = () => { if (last && !this.cleared) sample(); last = null; };
    cv.addEventListener('pointerup', end);
    cv.addEventListener('pointercancel', end);
  }

  _finishClear() {
    if (this.cleared) return;
    this.cleared = true;
    this.clarity = 1;
    this.dust.style.opacity = '0';
    this.root.classList.remove('is-dusty');
    this.onClear?.();
  }
}

/* ---------- Censer smoke ---------- */

class Smoke {
  constructor(canvas) {
    this.cv = canvas;
    this.c = canvas.getContext('2d');
    this.p = [];
    this.until = 0;
    this.sparks = 0;
    requestAnimationFrame((t) => this.tick(t));
  }
  fit() {
    const dpr = window.devicePixelRatio || 1;
    this.w = this.cv.clientWidth; this.h = this.cv.clientHeight;
    this.cv.width = Math.round(this.w * dpr); this.cv.height = Math.round(this.h * dpr);
    this.c.setTransform(dpr, 0, 0, dpr, 0, 0);
  }
  rise(ms, sparks) { this.until = performance.now() + ms; this.sparks = sparks ? 18 : 0; }
  stop() { this.until = 0; }
  tick(t) {
    const c = this.c, { w, h } = this;
    if (w) {
      if (t < this.until && Math.random() < 0.55) {
        this.p.push({ x: w / 2 + (Math.random() - 0.5) * 6, y: h - 26, vx: (Math.random() - 0.5) * 0.12, vy: -0.42 - Math.random() * 0.3, r: 5 + Math.random() * 5, life: 1, k: Math.random() * 6, ember: false });
      }
      while (this.sparks > 0) {
        this.sparks--;
        this.p.push({ x: w / 2 + (Math.random() - 0.5) * 60, y: h - 20, vx: (Math.random() - 0.5) * 0.4, vy: -0.9 - Math.random() * 1.3, r: 1.3, life: 1, k: 0, ember: true });
      }
      c.clearRect(0, 0, w, h);
      for (let i = this.p.length - 1; i >= 0; i--) {
        const q = this.p[i];
        q.x += q.vx + Math.sin(t / 900 + q.k) * 0.28;
        q.y += q.vy;
        q.life -= q.ember ? 0.012 : 0.0042;
        if (q.life <= 0) { this.p.splice(i, 1); continue; }
        if (q.ember) {
          c.fillStyle = `rgba(217,107,39,${q.life})`;
          c.beginPath(); c.arc(q.x, q.y, q.r, 0, Math.PI * 2); c.fill();
        } else {
          q.r += 0.09;
          const g = c.createRadialGradient(q.x, q.y, 0, q.x, q.y, q.r);
          g.addColorStop(0, `rgba(214,222,220,${0.085 * q.life})`);
          g.addColorStop(1, 'rgba(214,222,220,0)');
          c.fillStyle = g;
          c.beginPath(); c.arc(q.x, q.y, q.r, 0, Math.PI * 2); c.fill();
        }
      }
    }
    requestAnimationFrame((tt) => this.tick(tt));
  }
}

/* ---------- Screen III ---------- */

export function initSanctuary(ctx) {
  const $ = (id) => document.getElementById(id);
  const ring = $('sealRing'), label = $('vowLabel'), line = $('vowLine'), spoken = $('spokenLine');
  const seeds = $('vowSeeds'), form = $('vowForm'), input = $('vowInput'), write = $('vowWrite'), stamp = $('vowStamp');
  const smoke = new Smoke($('smoke'));
  const { state } = ctx;

  let card = null, cardKey = '', draft = '', heard = '', holding = false, holdStart = 0, rec = null, speechDead = false;

  const sameDay = (a, b) => new Date(a).toDateString() === new Date(b).toDateString();
  const keptTonight = () => !!state.vow && !!state.lastRitualAt && sameDay(state.lastRitualAt, ctx.now().getTime());
  const phase = () => !card?.cleared ? 'dust' : keptTonight() ? 'kept' : state.vow ? 'ready' : draft ? 'draft' : 'novow';

  function render() {
    const p = phase();
    const texts = {
      dust: ['', state.vow ? `“${state.vow}”` : 'Clear the dust', ''],
      novow: ['NO VOW YET', 'Hold the seal and speak your vow', ''],
      draft: ['UNSEALED · TAP THE WORDS TO CHANGE THEM', `“${draft}”`, 'Hold the seal to bind it'],
      ready: ['YOUR VOW', `“${state.vow}”`, holding ? (heard || 'Listening…') : 'Hold the seal. Say it, and what it met today.'],
      kept: ['KEPT TONIGHT', `“${state.vow}”`, state.lastSpoken || '']
    }[p];
    label.textContent = texts[0];
    line.textContent = holding && p === 'novow' ? (heard || 'Listening…') : texts[1];
    line.classList.toggle('is-quiet', p === 'novow' || (p === 'dust' && !state.vow));
    line.classList.toggle('is-dim', p === 'dust');
    spoken.textContent = texts[2];
    ring.classList.toggle('is-off', p === 'dust' || p === 'kept');
    ring.classList.toggle('is-holding', holding);
    seeds.classList.toggle('is-hidden', p !== 'novow' || holding);
    write.classList.toggle('is-hidden', p !== 'novow' || holding || !form.classList.contains('is-hidden'));
    if (p !== 'novow' && p !== 'draft') form.classList.add('is-hidden');
    stamp.classList.toggle('is-hidden', p !== 'kept');
    stamp.textContent = ctx.guardian().bija_devanagari;
    card?.setBack({ vow: state.vow, lastSpoken: state.lastSpoken });
  }

  function listen() {
    heard = '';
    const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
    if (!SR || speechDead) return;
    try {
      rec = new SR();
      rec.lang = 'en-US';
      rec.interimResults = true;
      rec.continuous = true;
      rec.onresult = (e) => { heard = Array.from(e.results).map((r) => r[0].transcript).join(' ').trim(); render(); };
      rec.onerror = () => { speechDead = true; };
      rec.start();
    } catch (err) { speechDead = true; }
  }

  function seal(sparks) {
    state.lastRitualAt = ctx.now().getTime();
    ctx.save();
    stamp.classList.remove('is-landing');
    void stamp.offsetWidth;
    stamp.classList.add('is-landing');
    smoke.rise(26000, sparks);
  }

  ring.addEventListener('pointerdown', (e) => {
    const p = phase();
    if (p === 'dust' || p === 'kept') return;
    e.preventDefault();
    try { ring.setPointerCapture(e.pointerId); } catch (err) { /* synthetic pointer */ }
    holding = true;
    holdStart = performance.now();
    if (p !== 'draft') listen();
    render();
  });
  const up = () => {
    if (!holding) return;
    holding = false;
    try { rec?.stop(); } catch (err) { /* already stopped */ }
    const held = performance.now() - holdStart, p = phase();
    if (held >= 380) {
      if (p === 'novow') {
        if (heard) draft = heard.slice(0, 90);
        else { form.classList.remove('is-hidden'); input.focus(); }
      } else if (p === 'draft' && held >= SEAL_MS) {
        state.vow = draft; draft = ''; state.lastSpoken = '';
        seal(true);
      } else if (p === 'ready' && held >= SEAL_MS) {
        if (heard) state.lastSpoken = heard.slice(0, 160);
        seal(true);
      }
    }
    heard = '';
    render();
  };
  ring.addEventListener('pointerup', up);
  ring.addEventListener('pointercancel', up);

  write.addEventListener('click', () => { form.classList.remove('is-hidden'); input.focus(); render(); });
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    const v = input.value.trim();
    if (v) draft = v;
    input.value = '';
    form.classList.add('is-hidden');
    render();
  });
  line.addEventListener('click', () => {
    if (phase() !== 'draft') return;
    input.value = draft;
    draft = '';
    form.classList.remove('is-hidden');
    input.focus();
    render();
  });

  return {
    enter() {
      const g = ctx.guardian(), now = ctx.now();
      $('s-date').textContent = fmtDate(now);
      $('s-natal').textContent = g.meta_header.replace('NATAL GUARDIAN · ', '');
      if (cardKey !== g.key) {
        card = new ShrineCard($('sanctShrine'), g, ctx.guardianIndex());
        cardKey = g.key;
        card.onClear = render;
        card.onVowHold = () => { state.vow = ''; state.lastSpoken = ''; state.lastRitualAt = 0; ctx.save(); card.flip(false); render(); };
      }
      card.flip(false);
      let amount = 0;
      if (!keptTonight()) {
        const hours = state.lastRitualAt ? (now.getTime() - state.lastRitualAt) / 36e5 : 30;
        amount = Math.min(0.9, Math.max(0.3, 0.28 + hours / 96));
      }
      card.setDust(amount);
      seeds.innerHTML = '';
      g.sample_vows.forEach((v) => {
        const a = document.createElement('a');
        a.textContent = v;
        a.addEventListener('click', () => { draft = v; render(); });
        seeds.appendChild(a);
      });
      smoke.fit();
      if (keptTonight()) smoke.rise(9000, false); else smoke.stop();
      render();
    }
  };
}
