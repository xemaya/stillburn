// fx.js, headless (architecture.md 5.3 step 3): each effect is logged the way the Swift FXQueue logs its request,
// and resolves after the duration the Swift flow waits. The gestures fx.js owns (the haze, the ring's drag) are
// prompts here, answered by the walk policy. Loaded in place of web/js/fx.js by loader.mjs, one copy per launch.
//
// Where an effect lands is read back from the point the script computed (shim.mjs `pointAt`): the centre of an item,
// a ring's star, or a point in an item's (or the screen's) unit square.

const W = () => globalThis.__walk;
/** policy/back.mjs may stand in for any effect here, by name (policy/index.mjs). */
const theirs = (name) => W()?.back?.fx?.[name];

// FlareUse (FX.swift): r, colour and duration of every flare the web makes.
const FLARES = [
  ['star', 30, '#FFF4DE', 1100], ['birth', 36, '#FFF4DE', 1100], ['eye', 18, '#FF8E7E', 800],
  ['stampSeal', 70, '#C8372D', 900], ['stampMatter', 40, '#C8372D', 800], ['stampVow', 60, '#C8372D', 900],
  ['lamp', 60, '#FFF4DE', 1100], ['callBack', 70, '#FFF4DE', 1100], ['gift', 44, '#F6C9A8', 1100],
  ['mark', 46, '#F6C9A8', 1100], ['gold', 70, '#F4CF7E', 1100],
];
// DissolveStyle (FX.swift), by duration.
const DISSOLVES = { 2200: 'plain', 1900: 'gift', 2000: 'vow' };

export const reduceMotion = Boolean(globalThis.__walk?.reduced);

export function startDust() {
  if (theirs('startDust')) return theirs('startDust')(...arguments);
  W().fx('dust true');
}

/** Where a point lands: `#n` and its suffix (` star=k`, ` at=x,y`), or null if it names nothing. */
function landing(x, y) {
  const w = W();
  const at = w.shim.pointAt(x, y);
  if (!at) return { ref: '#?', more: ` at=${x},${y}` };
  if (at.star != null) return { ref: w.shim.ref(at.item), more: ` star=${at.star}`, star: true };
  // A point on the screen itself (not an item) is `#?`, as Swift's ref of a screen id.
  const exact = at.centre && (!at.item || at.item === at.el);
  return { ref: at.item ? w.shim.ref(at.item) : '#?', more: exact ? '' : ` at=${at.ux},${at.uy}` };
}

export function flare(x, y, { color = '#FFF4DE', r = 30, ms = 1100 } = {}) {
  if (theirs('flare')) return theirs('flare')(...arguments);
  const w = W();
  const hit = FLARES.find(([, fr, fc, fm]) => fr === r && fc === color && fm === ms);
  let use = hit ? hit[0] : `r${r}${color}${ms}`;
  const l = landing(x, y);
  // reading.js lights the ring's stars; the same flare anywhere else is asking.js their star.
  if (use === 'star' && !l.star) use = 'theirStar';
  w.fx(`flare ${l.ref} ${use}${l.more}`);
}

export function embers(x0, x1, y, n = 6) {
  if (theirs('embers')) return theirs('embers')(...arguments);
  const w = W();
  const at = w.shim.pointAt(x0, y);
  w.fx(`embers ${at?.item ? w.shim.ref(at.item) : '#?'} ${n}`);
}

/**
 * Words to light. A line of a group (a gift's lines, the vow's lines) is one dissolve of the group: logged once, at the
 * first line, with the count of lines; each line still resolves `ms` after its own call, as Swift's lifetime adds the
 * stagger.
 */
export function dissolveToPoint(el, target, { color = '#F6ECD8', ms = 2200 } = {}) {
  if (theirs('dissolveToPoint')) return theirs('dissolveToPoint')(...arguments);
  const w = W();
  const style = DISSOLVES[ms] || `ms${ms}`;
  const item = w.shim.itemOf(el);
  el.style.opacity = '0';
  if (item && (item === el || !item._dissolved)) {
    let words = 1;
    if (item !== el) {
      item._dissolved = true;
      words = item.children.filter((c) => c._cls[0] === el._cls[0]).length;
    }
    const to = w.shim.pointAt(target.x, target.y);
    let dest = '';
    if (to && to.item && to.item === to.el && to.centre) dest = ` to=${w.shim.ref(to.item)}`;
    else if (to && !to.item && to.centre) dest = '';
    else if (to) dest = ` at=${to.ux},${to.uy}`;
    w.fx(`dissolve ${w.shim.ref(item)} ${style} words=${words}${dest}`);
  }
  return new Promise((resolve) => w.clock.setTimeout(resolve, ms));
}

export function scattered(center, n = 70) {
  if (theirs('scattered')) return theirs('scattered')(...arguments);
  const w = W();
  const at = w.shim.pointAt(center.x, center.y);
  w.fx(`scattered ${at?.item ? w.shim.ref(at.item) : '#?'}`);
  let resolveDone;
  const done = new Promise((r) => { resolveDone = r; });
  let home = 0;
  const c = { pulling: false };
  const pull = (on) => { c.pulling = on; };
  w.gestures.scattered = { pull, finish: () => { home = n; resolveDone(); }, c };
  return { pull, done, homeCount: () => home, total: n };
}

/** The haze over the plate: a `wipe` prompt. Resolves 900 ms after enough of it is gone (fx.js finish). */
export function haze(canvas, need = 0.55) {
  if (theirs('haze')) return theirs('haze')(...arguments);
  const w = W();
  return w.prompt('wipe', { el: canvas, need }, (p) => new Promise((resolve) => {
    p.finish = () => {
      canvas.style.opacity = '0';
      w.clock.setTimeout(() => { w.answered(p); resolve(); }, 900);
    };
  }));
}

/** The knot: drawn by the hold that loosens it. */
export function knot(canvas) {
  if (theirs('knot')) return theirs('knot')(...arguments);
  const w = W();
  const it = w.shim.itemOf(canvas);
  w.knots.set(canvas, it);
  return { set: () => {} };
}

/** The ring of 27. Index i sits at the top when the ring is turned to i (fx.js angleFor). */
export function ring({ natal, small = false, labels = true }) {
  if (theirs('ring')) return theirs('ring')(...arguments);
  const w = W();
  const { document } = w.env;
  const step = 360 / 27;
  const wrap = document.createElement('div');
  wrap.className = `ring-wrap${small ? ' small' : ''}`;
  wrap._ring = { natal, tonight: null, small, labels };
  const center = document.createElement('div');
  center.className = 'ring-center';
  wrap.append(center);
  let rot = 0;
  const angleFor = (i) => -i * step;
  const mod = (x) => ((x % 360) + 360) % 360;

  function rotateTo(i) { rot = angleFor(i); }

  /** Her finger on the ring: a `ring` prompt. Resolves with the speed she let go at (deg/ms). */
  function drag() {
    return w.prompt('ring', { el: wrap, rot: () => rot }, (p) => new Promise((resolve) => {
      p.release = (v) => { w.answered(p, v); resolve(Math.abs(v) < 0.05 ? 0.6 : v); };
    }));
  }

  /** fx.js spin as numbers (RingSpin): logged, and done after its duration. */
  function spin(i, velocity) {
    const dir = velocity >= 0 ? 1 : -1;
    const turns = 1 + Math.min(3, Math.abs(velocity) * 1.2);
    let end = rot + dir * turns * 360;
    const target = angleFor(i);
    end = dir > 0 ? end + mod(target - end) : end - mod(end - target);
    const from = rot;
    const ms = reduceMotion ? 600 : Math.min(5600, 2600 + Math.abs(end - from) * 1.6);
    w.fx(`spin ${w.shim.ref(w.shim.itemOf(wrap))} ${from} ${end} ${ms}`);
    rot = end;
    return new Promise((resolve) => w.clock.setTimeout(resolve, ms));
  }

  function light(i) {
    wrap._ring.tonight = i;
    w.shim.touched(wrap);
  }

  /** Where mansion i is: the ring's own point for star i (shim.mjs decodes it). */
  function pointOf(i) {
    return w.shim.starPoint(wrap, i);
  }

  return { el: wrap, center, rotateTo, drag, spin, light, pointOf };
}
