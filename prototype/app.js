(function () {
  'use strict';

  const GUARDIANS = [
    {
      key: 'sahasrabhuja',
      name: 'Sahasrabhuja',
      devanagari: 'ॐ सहस्रभुज',
      bija: 'ह्रीः',
      epithet: 'Watcher of a Thousand Reachings',
      signs: 'RAT',
      mantra: 'oṃ maṇi padme hūṃ hrīḥ',
      essence: 'You read every shift in the room before speaking, quietly carrying tensions that were never yours to mend. Sahasrabhuja steadies wide perception so empathy stops costing you your own center.',
      sampleVows: [
        'I will listen without carrying what is not mine to mend.',
        'I soften my grip on outcomes I cannot force.'
      ]
    },
    {
      key: 'akasagarbha',
      name: 'Ākāśagarbha',
      devanagari: 'ॐ आकाशगर्भ',
      bija: 'त्राः',
      epithet: 'Keeper of the Unshaken Vault',
      signs: 'OX & TIGER',
      mantra: 'oṃ ākāśagarbhāya svāhā',
      essence: 'Beneath your composed surface sits a habit of over-rehearsing against failure before taking a single step. Ākāśagarbha widens the space around your chest, trading rigid control for quiet, decisive motion.',
      sampleVows: [
        'I release perfection and begin with what is in my hands.',
        'I let today be enough without rehearsing tomorrow.'
      ]
    },
    {
      key: 'manjushri',
      name: 'Mañjuśrī',
      devanagari: 'ॐ मञ्जुश्री',
      bija: 'धीः',
      epithet: 'Bearer of the Lucid Blade',
      signs: 'RABBIT',
      mantra: 'oṃ a ra pa ca na dhīḥ',
      essence: 'Your mind builds intricate labyrinths of hesitation to delay the discomfort of choosing cleanly. Mañjuśrī severs circular overthinking in a single stroke, leaving only the priority you already know.',
      sampleVows: [
        'I cut the noise and finish the one task that matters.',
        'I choose clear truth over comfortable hesitation.'
      ]
    },
    {
      key: 'samantabhadra',
      name: 'Samantabhadra',
      devanagari: 'ॐ समन्तभद्र',
      bija: 'अं',
      epithet: 'Steward of Grounded Vow',
      signs: 'DRAGON & SNAKE',
      mantra: 'oṃ samantabhadrāya svāhā',
      essence: 'You hold uncompromising standards for your trajectory, yet stall when daily reality feels ordinary and slow. Samantabhadra binds grand vision to patient, repeatable craft—one unhurried hour at a time.',
      sampleVows: [
        'I honor thirty quiet minutes of steady craft today.',
        'I walk one deliberate step without demanding arrival.'
      ]
    },
    {
      key: 'mahasthamaprapta',
      name: 'Mahāsthāmaprāpta',
      devanagari: 'ॐ महास्थामप्राप्त',
      bija: 'सः',
      epithet: 'Gatherer of Quiet Force',
      signs: 'HORSE',
      mantra: 'oṃ mahāsthāmaprāptāya svāhā',
      essence: 'Restless urgency pulls your attention across ten horizons until momentum scatters into burnout. Mahāsthāmaprāpta draws raw fire back into the spine, turning scattered speed into poised weight.',
      sampleVows: [
        'I guard my energy and speak one clean boundary today.',
        'I channel restless heat into calm, undivided focus.'
      ]
    },
    {
      key: 'vairocana',
      name: 'Vairocana',
      devanagari: 'ॐ वैरोचन',
      bija: 'वं',
      epithet: 'Still Axis of the Sun',
      signs: 'GOAT & MONKEY',
      mantra: 'oṃ vairocana māla svāhā',
      essence: 'Quick to adapt to every room, you quietly lose track of where others’ expectations end and your own desire begins. Vairocana holds the unmoving meridian—illuminating without borrowing light.',
      sampleVows: [
        'I measure this day by my own rhythm, never another’s.',
        'I return to my center before answering the world.'
      ]
    },
    {
      key: 'acala',
      name: 'Acala',
      devanagari: 'ॐ अचलनाथ',
      bija: 'हं',
      epithet: 'The Immovable Threshold',
      signs: 'ROOSTER',
      mantra: 'namaḥ samanta vajrāṇāṃ hāṃ',
      essence: 'Sharp-eyed toward every flaw, you burn strength fighting friction instead of standing still inside it. Acala plants bare feet on cold stone, turning inner resistance into unblinking resolve.',
      sampleVows: [
        'I sit through three breaths of discomfort without fleeing.',
        'I keep my word to myself when resistance rises.'
      ]
    },
    {
      key: 'amitabha',
      name: 'Amitābha',
      devanagari: 'ॐ अमिताभ',
      bija: 'ह्रीः',
      epithet: 'Measureless Still Light',
      signs: 'DOG & PIG',
      mantra: 'oṃ amitābha hrīḥ',
      essence: 'Loyal to a fault, you stand watch long after danger has passed and judge yourself for growing tired. Amitābha loosens clenched vigilance, granting clean permission to set the weight down at dusk.',
      sampleVows: [
        'I forgive unfinished things at dusk and rest cleanly.',
        'I meet my own fatigue with quiet mercy tonight.'
      ]
    }
  ];

  const ZODIAC_SIGNS = [
    { name: 'Rat', sampleYear: 1996, patronIdx: 0 },
    { name: 'Ox', sampleYear: 1997, patronIdx: 1 },
    { name: 'Tiger', sampleYear: 1998, patronIdx: 1 },
    { name: 'Rabbit', sampleYear: 1999, patronIdx: 2 },
    { name: 'Dragon', sampleYear: 2000, patronIdx: 3 },
    { name: 'Snake', sampleYear: 2001, patronIdx: 3 },
    { name: 'Horse', sampleYear: 2002, patronIdx: 4 },
    { name: 'Goat', sampleYear: 2003, patronIdx: 5 },
    { name: 'Monkey', sampleYear: 2004, patronIdx: 5 },
    { name: 'Rooster', sampleYear: 2005, patronIdx: 6 },
    { name: 'Dog', sampleYear: 1994, patronIdx: 7 },
    { name: 'Pig', sampleYear: 1995, patronIdx: 7 }
  ];

  const state = {
    patronIdx: 1,
    birthYear: 1998,
    zodiacName: 'Tiger',
    hasExternalAsset: false,
    isFlipped: false,
    isCrisis: false,
    dustClarity: 0.64,
    dustCleared: false,
    isPointerDownOnCard: false,
    pointerDownPos: { x: 0, y: 0 },
    pointerMovedDist: 0,
    wipeMotes: [],
    hintDismissed: false,
    incenseSticks: 1,
    censerHitBox: { x: 0, y: 0, r: 44 },
    pointerNormX: 0.5,
    vowAscendSparks: [],
    isHoldingVoice: false,
    holdStartTs: 0,
    liveTranscript: '',
    sealedVow: '',
    speechRec: null,
    droneNodes: null,
    soundOn: false,
    audioCtx: null,
    lastBrushTs: 0
  };

  const el = {
    shrineFlipper: document.getElementById('shrineFlipper'),
    frontSanskritLine: document.getElementById('frontSanskritLine'),
    frontPatronName: document.getElementById('frontPatronName'),
    haloAura: document.getElementById('haloAura'),
    guardianAssetImg: document.getElementById('guardianAssetImg'),
    woodcutArtworkCanvas: document.getElementById('woodcutArtworkCanvas'),
    dustVeilCanvas: document.getElementById('dustVeilCanvas'),
    censerSmokeCanvas: document.getElementById('censerSmokeCanvas'),
    ephemeralGestureHint: document.getElementById('ephemeralGestureHint'),
    backNatalTag: document.getElementById('backNatalTag'),
    backBijaGlyph: document.getElementById('backBijaGlyph'),
    backPatronTitle: document.getElementById('backPatronTitle'),
    backEpithet: document.getElementById('backEpithet'),
    backEssenceCopy: document.getElementById('backEssenceCopy'),
    backMantraIast: document.getElementById('backMantraIast'),
    backVowBlock: document.getElementById('backVowBlock'),
    backVowText: document.getElementById('backVowText'),
    archetypeIndexLabel: document.getElementById('archetypeIndexLabel'),
    natalZodiacPill: document.getElementById('natalZodiacPill'),
    whisperedVowDisplay: document.getElementById('whisperedVowDisplay'),
    vowBijaStamp: document.getElementById('vowBijaStamp'),
    holdSpeakOrb: document.getElementById('holdSpeakOrb'),
    voiceRippleCanvas: document.getElementById('voiceRippleCanvas'),
    silentVowForm: document.getElementById('silentVowForm'),
    silentVowInput: document.getElementById('silentVowInput'),
    natalSheet: document.getElementById('natalSheet'),
    solarBirthInput: document.getElementById('solarBirthInput'),
    zodiacSignGrid: document.getElementById('zodiacSignGrid'),
    sheetBijaPreview: document.getElementById('sheetBijaPreview'),
    sheetPatronPreview: document.getElementById('sheetPatronPreview'),
    sheetSubtitlePreview: document.getElementById('sheetSubtitlePreview'),
    crisisOverlay: document.getElementById('crisisOverlay'),
    urushiSpecular: document.getElementById('urushiSpecular')
  };

  el.guardianAssetImg.addEventListener('load', () => {
    state.hasExternalAsset = true;
    el.guardianAssetImg.classList.remove('hidden');
    el.woodcutArtworkCanvas.classList.add('hidden');
  });
  el.guardianAssetImg.addEventListener('error', () => {
    state.hasExternalAsset = false;
    el.guardianAssetImg.classList.add('hidden');
    el.woodcutArtworkCanvas.classList.remove('hidden');
    drawWoodcutEngraving();
  });

  function initAudio() {
    if (!state.audioCtx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) state.audioCtx = new AC();
    }
    if (state.audioCtx && state.audioCtx.state === 'suspended') {
      state.audioCtx.resume();
    }
  }

  function playSingingBowl(baseFreq) {
    if (!state.soundOn || !state.audioCtx) return;
    try {
      const now = state.audioCtx.currentTime;
      const f0 = baseFreq || 432;
      [f0, f0 * 2.01, f0 * 2.98].forEach((freq, i) => {
        const osc = state.audioCtx.createOscillator();
        const gain = state.audioCtx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, now);
        const peak = i === 0 ? 0.085 : (i === 1 ? 0.035 : 0.015);
        const dur = i === 0 ? 2.1 : (i === 1 ? 1.3 : 0.75);
        gain.gain.setValueAtTime(0.0008, now);
        gain.gain.linearRampToValueAtTime(peak, now + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.0005, now + dur);
        osc.connect(gain);
        gain.connect(state.audioCtx.destination);
        osc.start(now);
        osc.stop(now + dur + 0.03);
      });
    } catch (e) {}
  }

  function playSilkBrush() {
    if (!state.soundOn || !state.audioCtx) return;
    const t = performance.now();
    if (t - state.lastBrushTs < 95) return;
    state.lastBrushTs = t;
    try {
      const ctx = state.audioCtx;
      const len = Math.floor(ctx.sampleRate * 0.055);
      const buf = ctx.createBuffer(1, len, ctx.sampleRate);
      const ch = buf.getChannelData(0);
      for (let i = 0; i < len; i++) ch[i] = (Math.random() * 2 - 1) * Math.sin((i / len) * Math.PI);
      const src = ctx.createBufferSource();
      src.buffer = buf;
      const flt = ctx.createBiquadFilter();
      flt.type = 'bandpass';
      flt.frequency.value = 920;
      const gain = ctx.createGain();
      gain.gain.value = 0.03;
      src.connect(flt);
      flt.connect(gain);
      gain.connect(ctx.destination);
      src.start();
    } catch (e) {}
  }

  function drawWoodcutEngraving() {
    const canvas = el.woodcutArtworkCanvas;
    if (!canvas || state.hasExternalAsset) return;
    const dpr = window.devicePixelRatio || 1;
    const rect = canvas.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;

    canvas.width = Math.round(rect.width * dpr);
    canvas.height = Math.round(rect.height * dpr);
    const w = rect.width;
    const h = rect.height;

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, w, h);

    const ivory = '#DFDBD0';
    const silver = 'rgba(218, 214, 204, 0.56)';
    const obsidian = '#0B0C0E';
    const cx = w * 0.5;
    const pillarLeft = 26;
    const pillarRight = w - 26;
    const roofY = 74;
    const baseFloorY = h - 78;

    [pillarLeft, pillarRight - 14].forEach((px) => {
      ctx.fillStyle = 'rgba(222, 217, 206, 0.08)';
      ctx.fillRect(px, roofY + 24, 14, baseFloorY - roofY - 24);
      ctx.strokeStyle = silver;
      ctx.lineWidth = 1.15;
      ctx.strokeRect(px, roofY + 24, 14, baseFloorY - roofY - 24);
    });

    ctx.beginPath();
    ctx.moveTo(14, roofY + 18);
    ctx.quadraticCurveTo(cx * 0.45, roofY - 4, cx, roofY - 8);
    ctx.quadraticCurveTo(w - cx * 0.45, roofY - 4, w - 14, roofY + 18);
    ctx.strokeStyle = ivory;
    ctx.lineWidth = 1.6;
    ctx.stroke();

    const key = GUARDIANS[state.patronIdx].key;
    const headY = h * 0.35;
    const torsoY = h * 0.47;
    const seatY = h * 0.61;

    if (key === 'sahasrabhuja') {
      for (let side = -1; side <= 1; side += 2) {
        for (let arm = 0; arm < 7; arm++) {
          const spread = -0.52 + arm * 0.21;
          const hx = cx + side * Math.cos(spread) * (82 + (arm % 2) * 12);
          const hy = torsoY - 6 + Math.sin(spread) * 68;
          ctx.beginPath();
          ctx.moveTo(cx + side * 22, torsoY - 12);
          ctx.quadraticCurveTo(cx + side * 50, hy + 10, hx, hy);
          ctx.strokeStyle = ivory;
          ctx.lineWidth = 2.2;
          ctx.stroke();
        }
      }
    } else if (key === 'vairocana') {
      for (let r = 0; r < 32; r++) {
        const a = (r / 32) * Math.PI * 2;
        ctx.beginPath();
        ctx.moveTo(cx + Math.cos(a) * 52, headY + 20 + Math.sin(a) * 52);
        ctx.lineTo(cx + Math.cos(a) * 82, headY + 20 + Math.sin(a) * 82);
        ctx.strokeStyle = silver;
        ctx.lineWidth = 0.85;
        ctx.stroke();
      }
    } else if (key === 'acala') {
      for (let f = -6; f <= 6; f++) {
        const ang = (f / 6) * 1.25 - Math.PI / 2;
        ctx.beginPath();
        ctx.moveTo(cx + Math.cos(ang) * 46, headY + 26 + Math.sin(ang) * 46);
        ctx.lineTo(cx + Math.cos(ang) * 94, headY + 14 + Math.sin(ang) * 94);
        ctx.strokeStyle = ivory;
        ctx.lineWidth = 1.2;
        ctx.stroke();
      }
    }

    ctx.beginPath();
    ctx.arc(cx, headY, 44, 0, Math.PI * 2);
    ctx.strokeStyle = ivory;
    ctx.lineWidth = 1.3;
    ctx.stroke();

    ctx.fillStyle = obsidian;
    ctx.strokeStyle = ivory;
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.ellipse(cx, seatY, 68, 22, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(cx - 42, seatY - 12);
    ctx.quadraticCurveTo(cx - 46, torsoY - 26, cx - 22, headY + 22);
    ctx.lineTo(cx + 22, headY + 22);
    ctx.quadraticCurveTo(cx + 46, torsoY - 26, cx + 42, seatY - 12);
    ctx.closePath();
    ctx.fillStyle = 'rgba(222, 217, 206, 0.11)';
    ctx.fill();
    ctx.stroke();

    ctx.beginPath();
    ctx.ellipse(cx, headY + 2, 18, 22, 0, 0, Math.PI * 2);
    ctx.fillStyle = obsidian;
    ctx.fill();
    ctx.stroke();

    if (key === 'manjushri' || key === 'acala') {
      ctx.beginPath();
      ctx.moveTo(cx - 36, torsoY + 6);
      ctx.lineTo(cx - 36, headY - 34);
      ctx.lineWidth = 2.6;
      ctx.stroke();
    }

    ctx.restore();
  }

  function applySettledDust(amount) {
    const canvas = el.dustVeilCanvas;
    if (!canvas) return;
    const dpr = window.devicePixelRatio || 1;
    const rect = canvas.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;

    canvas.width = Math.round(rect.width * dpr);
    canvas.height = Math.round(rect.height * dpr);
    const w = rect.width;
    const h = rect.height;

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, w, h);

    if (amount > 0.02) {
      const haze = ctx.createRadialGradient(w * 0.5, h * 0.45, 12, w * 0.5, h * 0.45, Math.max(w, h) * 0.65);
      haze.addColorStop(0, `rgba(176, 170, 156, ${amount * 0.72})`);
      haze.addColorStop(0.65, `rgba(138, 132, 120, ${amount * 0.88})`);
      haze.addColorStop(1, `rgba(88, 84, 76, ${amount * 0.42})`);
      ctx.fillStyle = haze;
      ctx.fillRect(0, 0, w, h - 68);

      for (let i = 0; i < Math.round(820 * amount); i++) {
        ctx.fillStyle = `rgba(220, 214, 200, ${0.14 + Math.random() * 0.22})`;
        ctx.beginPath();
        ctx.arc(Math.random() * w, Math.random() * (h - 72), 0.5 + Math.random() * 1.4, 0, Math.PI * 2);
        ctx.fill();
      }
    }

    ctx.restore();
    state.dustClarity = 1 - amount;
    state.dustCleared = amount <= 0.03;
    syncHaloLuminance();
  }

  function wipeAtPoint(clientX, clientY) {
    const canvas = el.dustVeilCanvas;
    const rect = canvas.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    const dpr = window.devicePixelRatio || 1;
    const x = clientX - rect.left;
    const y = clientY - rect.top;
    if (y > rect.height - 74) return;

    if (!state.hintDismissed) {
      state.hintDismissed = true;
      el.ephemeralGestureHint.style.opacity = '0';
    }

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.globalCompositeOperation = 'destination-out';
    const grad = ctx.createRadialGradient(x, y, 5, x, y, 36);
    grad.addColorStop(0, 'rgba(0,0,0,0.94)');
    grad.addColorStop(0.58, 'rgba(0,0,0,0.55)');
    grad.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(x, y, 36, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    playSilkBrush();

    if (!state.dustCleared && Math.random() > 0.42) {
      state.wipeMotes.push({ x: x + (Math.random() - 0.5) * 22, y, vy: -0.45, life: 1.0, r: 1.2 });
    }
    sampleRemainingDust();
  }

  let lastSampleTs = 0;
  function sampleRemainingDust() {
    const now = performance.now();
    if (now - lastSampleTs < 160) return;
    lastSampleTs = now;

    const canvas = el.dustVeilCanvas;
    if (!canvas || canvas.width <= 0) return;
    const ctx = canvas.getContext('2d');
    const sw = canvas.width;
    const sh = Math.max(1, Math.floor(canvas.height * 0.82));
    const step = Math.max(12, Math.floor(sw / 20));
    const data = ctx.getImageData(0, 0, sw, sh).data;

    let count = 0;
    let sum = 0;
    for (let y = step; y < sh; y += step) {
      for (let x = step; x < sw; x += step) {
        sum += data[(y * sw + x) * 4 + 3] / 255;
        count++;
      }
    }
    state.dustClarity = Math.min(1, Math.max(0, 1 - (count ? sum / count : 0) * 1.7));
    if (state.dustClarity >= 0.94 && !state.dustCleared) {
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      state.dustClarity = 1;
      state.dustCleared = true;
      playSingingBowl(528);
    }
    syncHaloLuminance();
  }

  function syncHaloLuminance() {
    const incenseLift = state.incenseSticks > 0 ? 0.18 : 0;
    el.haloAura.style.opacity = Math.min(0.95, 0.25 + state.dustClarity * 0.52 + incenseLift).toFixed(2);
    const artOp = (0.72 + state.dustClarity * 0.28).toFixed(2);
    el.woodcutArtworkCanvas.style.opacity = artOp;
    el.guardianAssetImg.style.opacity = artOp;
  }

  function drawCenserAndSmoke(ts) {
    const canvas = el.censerSmokeCanvas;
    if (!canvas || state.isFlipped || state.isCrisis) return;
    const dpr = window.devicePixelRatio || 1;
    const w = canvas.width / dpr;
    const h = canvas.height / dpr;
    if (w <= 0 || h <= 0) return;

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, w, h);

    const censerX = w * 0.5;
    const censerY = h - 36;
    state.censerHitBox = { x: censerX, y: censerY, r: 46 };

    for (let i = state.wipeMotes.length - 1; i >= 0; i--) {
      const m = state.wipeMotes[i];
      m.y += m.vy;
      m.life -= 0.03;
      if (m.life <= 0) { state.wipeMotes.splice(i, 1); continue; }
      ctx.beginPath();
      ctx.arc(m.x, m.y, m.r, 0, Math.PI * 2);
      ctx.fillStyle = `rgba(201, 231, 226, ${m.life * 0.85})`;
      ctx.fill();
    }

    for (let i = state.vowAscendSparks.length - 1; i >= 0; i--) {
      const sp = state.vowAscendSparks[i];
      sp.y += sp.vy;
      sp.x += Math.sin(sp.life * 7 + sp.seed) * 0.55;
      sp.life -= 0.013;
      if (sp.life <= 0) { state.vowAscendSparks.splice(i, 1); continue; }
      ctx.beginPath();
      ctx.arc(sp.x, sp.y, sp.r, 0, Math.PI * 2);
      ctx.fillStyle = `rgba(217, 107, 39, ${sp.life * 0.9})`;
      ctx.fill();
    }

    const sticks = state.incenseSticks === 3
      ? [{ dx: -10, tilt: -0.06 }, { dx: 0, tilt: 0 }, { dx: 10, tilt: 0.06 }]
      : (state.incenseSticks === 1 ? [{ dx: 0, tilt: 0 }] : []);

    const tips = [];
    sticks.forEach((st, idx) => {
      const bx = censerX + st.dx;
      const by = censerY + 1;
      const len = idx === 1 || sticks.length === 1 ? 34 : 31;
      const tx = bx + Math.sin(st.tilt) * len;
      const ty = by - Math.cos(st.tilt) * len;
      tips.push({ x: tx, y: ty, seed: idx * 2.2 });

      ctx.beginPath();
      ctx.moveTo(bx, by + 4);
      ctx.lineTo(tx, ty);
      ctx.strokeStyle = '#705B48';
      ctx.lineWidth = 1.65;
      ctx.stroke();

      const pulse = 0.72 + 0.28 * Math.sin((ts || 0) * 0.0045 + idx * 1.5);
      const glow = ctx.createRadialGradient(tx, ty, 0.4, tx, ty, 7);
      glow.addColorStop(0, `rgba(255, 200, 138, ${0.95 * pulse})`);
      glow.addColorStop(0.42, `rgba(217, 107, 39, ${0.7 * pulse})`);
      glow.addColorStop(1, 'rgba(200, 55, 45, 0)');
      ctx.fillStyle = glow;
      ctx.beginPath();
      ctx.arc(tx, ty, 7, 0, Math.PI * 2);
      ctx.fill();
    });

    if (tips.length > 0) {
      const wind = (state.pointerNormX - 0.5) * 32;
      const tSec = (ts || 0) * 0.0011;
      tips.forEach((tip) => {
        const rise = Math.min(270, tip.y - 24);
        ctx.beginPath();
        ctx.moveTo(tip.x, tip.y - 2);
        for (let s = 1; s <= 36; s++) {
          const u = s / 36;
          const py = tip.y - 2 - u * rise;
          const wx = Math.sin(u * 5.5 - tSec * 1.6 + tip.seed) * (11 * u) + wind * Math.pow(u, 1.35);
          ctx.lineTo(tip.x + wx, py);
        }
        const sg = ctx.createLinearGradient(tip.x, tip.y, tip.x + wind * 0.6, tip.y - rise);
        sg.addColorStop(0, 'rgba(228, 225, 218, 0.34)');
        sg.addColorStop(0.4, 'rgba(205, 218, 222, 0.20)');
        sg.addColorStop(1, 'rgba(195, 205, 212, 0)');
        ctx.strokeStyle = sg;
        ctx.lineWidth = 2.1;
        ctx.lineCap = 'round';
        ctx.stroke();
      });
    }

    ctx.beginPath();
    ctx.ellipse(censerX, censerY, 25, 4.2, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#32302E';
    ctx.fill();
    ctx.strokeStyle = 'rgba(201, 231, 226, 0.38)';
    ctx.lineWidth = 0.85;
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(censerX - 26, censerY);
    ctx.bezierCurveTo(censerX - 30, censerY + 17, censerX - 15, censerY + 21, censerX, censerY + 21);
    ctx.bezierCurveTo(censerX + 15, censerY + 21, censerX + 30, censerY + 17, censerX + 26, censerY);
    ctx.closePath();
    ctx.fillStyle = '#16181E';
    ctx.fill();
    ctx.strokeStyle = 'rgba(243, 239, 230, 0.24)';
    ctx.lineWidth = 0.9;
    ctx.stroke();

    ctx.restore();
  }

  function drawVoiceRipples(ts) {
    const canvas = el.voiceRippleCanvas;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    if (!state.isHoldingVoice) return;

    const t = ((ts || 0) * 0.0024) % 1;
    for (let i = 0; i < 3; i++) {
      const prog = (t + i / 3) % 1;
      ctx.beginPath();
      ctx.arc(60, 36, 22 + prog * 32, 0, Math.PI * 2);
      ctx.strokeStyle = `rgba(200, 55, 45, ${(1 - prog) * 0.55})`;
      ctx.lineWidth = 1.1;
      ctx.stroke();
    }
  }

  function sealSpokenVow(vowText) {
    const crisisRe = /(suicide|kill myself|end my life|self-harm|want to die)/i;
    if (crisisRe.test(vowText || '')) {
      state.isCrisis = true;
      syncSanctuaryUI();
      return;
    }

    state.sealedVow = vowText;
    playSingingBowl(396);

    const canvas = el.censerSmokeCanvas;
    if (canvas) {
      const dpr = window.devicePixelRatio || 1;
      const w = canvas.width / dpr;
      const h = canvas.height / dpr;
      for (let i = 0; i < 16; i++) {
        state.vowAscendSparks.push({
          x: w * 0.5 + (Math.random() - 0.5) * 80,
          y: h - 14,
          vy: -1.2 - Math.random() * 1.2,
          r: 1.4,
          life: 1.0,
          seed: Math.random() * 6
        });
      }
    }
    syncSanctuaryUI();
  }

  function syncSanctuaryUI() {
    const g = GUARDIANS[state.patronIdx];
    el.crisisOverlay.classList.toggle('hidden', !state.isCrisis);
    el.shrineFlipper.classList.toggle('is-flipped', state.isFlipped);

    el.natalZodiacPill.textContent = `${state.zodiacName} · ${state.birthYear}`;
    el.frontSanskritLine.textContent = g.devanagari;
    el.frontPatronName.textContent = g.name;

    el.backNatalTag.textContent = `NATAL GUARDIAN · ${g.signs}`;
    el.backBijaGlyph.textContent = g.bija;
    el.backPatronTitle.textContent = g.name;
    el.backEpithet.textContent = g.epithet;
    el.backEssenceCopy.textContent = g.essence;
    el.backMantraIast.textContent = g.mantra;
    el.archetypeIndexLabel.textContent = `${state.patronIdx + 1} / ${GUARDIANS.length} ARCHETYPES`;

    if (state.sealedVow) {
      el.backVowBlock.classList.remove('hidden');
      el.backVowText.textContent = `“${state.sealedVow}”`;
      el.whisperedVowDisplay.textContent = state.sealedVow;
      el.whisperedVowDisplay.classList.add('is-sealed');
      el.vowBijaStamp.textContent = g.bija;
      el.vowBijaStamp.classList.remove('hidden');
    } else if (!state.isHoldingVoice) {
      el.backVowBlock.classList.add('hidden');
      el.whisperedVowDisplay.textContent = 'Hold seal to whisper your vow';
      el.whisperedVowDisplay.classList.remove('is-sealed');
      el.vowBijaStamp.classList.add('hidden');
    }

    el.guardianAssetImg.src = `../assets/guardians/${g.key}.jpg`;
    drawWoodcutEngraving();
    syncHaloLuminance();
  }

  function populateZodiacGrid() {
    el.zodiacSignGrid.innerHTML = '';
    ZODIAC_SIGNS.forEach((z) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'zodiac-btn' + (z.name === state.zodiacName ? ' active' : '');
      btn.textContent = z.name;
      btn.addEventListener('click', () => {
        state.zodiacName = z.name;
        state.birthYear = z.sampleYear;
        el.solarBirthInput.value = `${z.sampleYear}-03-15`;
        updateNatalSheetPreview(z.patronIdx);
        populateZodiacGrid();
      });
      el.zodiacSignGrid.appendChild(btn);
    });
  }

  let pendingPatronIdx = 1;
  function updateNatalSheetPreview(forcedIdx) {
    if (typeof forcedIdx === 'number') {
      pendingPatronIdx = forcedIdx;
    } else {
      const yr = Number((el.solarBirthInput.value || '1998-03-15').split('-')[0]) || 1998;
      const matched = ZODIAC_SIGNS[((yr - 4) % 12 + 12) % 12];
      state.birthYear = yr;
      state.zodiacName = matched.name;
      pendingPatronIdx = matched.patronIdx;
      populateZodiacGrid();
    }
    const g = GUARDIANS[pendingPatronIdx];
    el.sheetBijaPreview.textContent = g.bija;
    el.sheetPatronPreview.textContent = g.name;
    el.sheetSubtitlePreview.textContent = `${g.epithet} · ${g.signs}`;
  }

  function resizeOverlayCanvases() {
    const dpr = window.devicePixelRatio || 1;
    const rect = el.censerSmokeCanvas.getBoundingClientRect();
    if (rect.width > 0 && rect.height > 0) {
      el.censerSmokeCanvas.width = Math.round(rect.width * dpr);
      el.censerSmokeCanvas.height = Math.round(rect.height * dpr);
    }
  }

  function animate(ts) {
    drawCenserAndSmoke(ts);
    drawVoiceRipples(ts);
    if (state.isHoldingVoice && !state.liveTranscript) {
      const elapsed = (performance.now() - state.holdStartTs) / 1000;
      if (elapsed > 0.55) {
        const words = GUARDIANS[state.patronIdx].sampleVows[0].split(' ');
        const count = Math.min(words.length, Math.max(1, Math.floor((elapsed - 0.4) * 3.6)));
        el.whisperedVowDisplay.textContent = words.slice(0, count).join(' ') + (count < words.length ? '...' : '');
      }
    }
    requestAnimationFrame(animate);
  }

  el.dustVeilCanvas.addEventListener('pointerdown', (e) => {
    initAudio();
    const rect = el.dustVeilCanvas.getBoundingClientRect();
    const lx = e.clientX - rect.left;
    const ly = e.clientY - rect.top;
    state.isPointerDownOnCard = true;
    state.pointerDownPos = { x: lx, y: ly };
    state.pointerMovedDist = 0;
    el.dustVeilCanvas.setPointerCapture(e.pointerId);
    if (Math.hypot(lx - state.censerHitBox.x, ly - state.censerHitBox.y) > state.censerHitBox.r) {
      wipeAtPoint(e.clientX, e.clientY);
    }
  });

  el.dustVeilCanvas.addEventListener('pointermove', (e) => {
    const rect = el.dustVeilCanvas.getBoundingClientRect();
    if (rect.width > 0) state.pointerNormX = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
    if (!state.isPointerDownOnCard) return;
    const lx = e.clientX - rect.left;
    const ly = e.clientY - rect.top;
    state.pointerMovedDist += Math.hypot(lx - state.pointerDownPos.x, ly - state.pointerDownPos.y);
    state.pointerDownPos = { x: lx, y: ly };
    wipeAtPoint(e.clientX, e.clientY);
  });

  el.dustVeilCanvas.addEventListener('pointerup', (e) => {
    if (!state.isPointerDownOnCard) return;
    state.isPointerDownOnCard = false;
    const rect = el.dustVeilCanvas.getBoundingClientRect();
    const dist = Math.hypot((e.clientX - rect.left) - state.censerHitBox.x, (e.clientY - rect.top) - state.censerHitBox.y);
    if (dist <= state.censerHitBox.r + 12 && state.pointerMovedDist < 36) {
      state.incenseSticks = state.incenseSticks === 0 ? 1 : (state.incenseSticks === 1 ? 3 : 0);
      if (state.incenseSticks > 0) playSingingBowl(480);
      syncHaloLuminance();
    }
  });

  document.getElementById('flipToBackBtn').addEventListener('click', (e) => { e.stopPropagation(); state.isFlipped = true; syncSanctuaryUI(); });
  document.getElementById('flipToFrontBtn').addEventListener('click', (e) => { e.stopPropagation(); state.isFlipped = false; syncSanctuaryUI(); });
  document.getElementById('cardBackSurface').addEventListener('click', (e) => {
    if (!e.target.closest('#backStepperBar')) { state.isFlipped = false; syncSanctuaryUI(); }
  });
  document.getElementById('prevPatronBtn').addEventListener('click', (e) => { e.stopPropagation(); state.patronIdx = (state.patronIdx - 1 + GUARDIANS.length) % GUARDIANS.length; syncSanctuaryUI(); });
  document.getElementById('nextPatronBtn').addEventListener('click', (e) => { e.stopPropagation(); state.patronIdx = (state.patronIdx + 1) % GUARDIANS.length; syncSanctuaryUI(); });

  el.holdSpeakOrb.addEventListener('pointerdown', (e) => {
    e.preventDefault();
    initAudio();
    state.isHoldingVoice = true;
    state.holdStartTs = performance.now();
    state.liveTranscript = '';
    el.whisperedVowDisplay.textContent = 'Listening...';
  });

  window.addEventListener('pointerup', () => {
    if (!state.isHoldingVoice) return;
    state.isHoldingVoice = false;
    if (performance.now() - state.holdStartTs < 360) { syncSanctuaryUI(); return; }
    const g = GUARDIANS[state.patronIdx];
    sealSpokenVow(state.liveTranscript || g.sampleVows[Math.floor(Math.random() * g.sampleVows.length)]);
  });

  el.whisperedVowDisplay.addEventListener('dblclick', () => {
    el.silentVowForm.classList.toggle('hidden');
    if (!el.silentVowForm.classList.contains('hidden')) el.silentVowInput.focus();
  });

  el.silentVowForm.addEventListener('submit', (e) => {
    e.preventDefault();
    const val = el.silentVowInput.value.trim();
    el.silentVowForm.classList.add('hidden');
    if (val) sealSpokenVow(val);
  });

  document.getElementById('natalTriggerBtn').addEventListener('click', () => {
    pendingPatronIdx = state.patronIdx;
    populateZodiacGrid();
    updateNatalSheetPreview(state.patronIdx);
    el.natalSheet.classList.remove('hidden');
  });
  document.getElementById('closeNatalSheetBtn').addEventListener('click', () => el.natalSheet.classList.add('hidden'));
  el.solarBirthInput.addEventListener('change', () => updateNatalSheetPreview());
  document.getElementById('confirmNatalBtn').addEventListener('click', () => {
    state.patronIdx = pendingPatronIdx;
    state.isFlipped = false;
    el.natalSheet.classList.add('hidden');
    applySettledDust(0.36);
    syncSanctuaryUI();
  });
  document.getElementById('reseedDustBtn').addEventListener('click', () => { state.isFlipped = false; applySettledDust(0.42); syncSanctuaryUI(); });
  document.getElementById('soundToggleBtn').addEventListener('click', () => {
    initAudio();
    state.soundOn = !state.soundOn;
    if (state.soundOn) playSingingBowl(528);
  });
  document.getElementById('closeCrisisOverlayBtn').addEventListener('click', () => { state.isCrisis = false; syncSanctuaryUI(); });

  window.addEventListener('resize', () => { resizeOverlayCanvases(); drawWoodcutEngraving(); });
  window.addEventListener('load', () => {
    resizeOverlayCanvases();
    drawWoodcutEngraving();
    applySettledDust(0.36);
    syncSanctuaryUI();
    requestAnimationFrame(animate);
  });
})();
