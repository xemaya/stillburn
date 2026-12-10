// node walk-asking.mjs <repo> : runs the web's doors() then shadows() with virtual time and the
// same patient-reader policy as the Swift ScriptedRun, and prints the transcript.
import { clock, transcript, log, nextTimer, fire, settle, stage } from './dom-shim.mjs';

const repo = process.argv[2];
globalThis.fetch = async (path, init = {}) => {
  const body = init.body ? JSON.parse(init.body) : {};
  if (path === '/api/event') {
    const props = Object.entries(body.props || {}).sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, v]) => `${k}=${v}`).join(' ');
    log(`event ${body.name} ${props}`);
  } else log(`api ${init.method || 'GET'} ${path}`);
  return { ok: true, status: 200, json: async () => ({}) };
};

const { doors, shadows } = await import(`${repo}/web/js/asking.js`);
const choices = ['Love', 'One who left'];
const planned = new Set();

function policy() {
  const screen = stage.children.at(-1);
  if (!screen) return;
  // choose(): connected buttons with click listeners (not the corner), first matching label
  const buttons = [];
  const walk = (n) => { for (const c of n.children) { if (c.localName === 'button' && c.listeners.click?.length && !c._cls.includes('corner')) buttons.push(c); walk(c); } };
  walk(screen);
  const b = buttons.find((x) => x.textContent === choices[0]);
  if (b && !planned.has(b)) {
    planned.add(b);
    setTimeout(() => { choices.shift(); log(`choose -> ${b.textContent}`); b.click(); }, 1200);
  }
  // tap(): the screen listens for pointerup and its hint is showing
  const hintOn = screen.children.some((c) => c._cls.includes('hint') && c._cls.includes('on'));
  if (screen.listeners.pointerup?.length && hintOn && !planned.has(screen.listeners.pointerup[0].fn)) {
    planned.add(screen.listeners.pointerup[0].fn);
    setTimeout(() => { log('tap'); screen.dispatch('pointerup'); }, 900);
  }
}

let done = false;
(async () => {
  const door = await doors('work');
  const shadow = await shadows(door);
  log(`-> ${door}/${shadow}`);
  done = true;
})();

for (let steps = 0; !done && steps < 100000; steps++) {
  await settle();
  if (done) break;
  policy();
  const t = nextTimer();
  if (!t) { console.error('stuck at', clock.now); break; }
  fire(t);
}
console.log(transcript.join('\n'));
