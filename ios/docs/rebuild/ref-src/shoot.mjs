// Drive headless Chrome over the DevTools protocol: emulate a phone (width, height, scale 2, touch),
// open each reference view, wait for it to settle, save a PNG and the geometry of what is on screen.
// Usage: node shoot.mjs <outdir> <jobs.json>
//   jobs.json: [{ "name", "view", "w", "h", "t", "b", "wait", "tz"?, "reduce"?, "fullPage"? }]
import { spawn } from 'node:child_process';
import { writeFileSync, readFileSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const out = process.argv[2];
const jobs = JSON.parse(readFileSync(process.argv[3], 'utf8'));
const BASE = process.env.REF_BASE || 'http://127.0.0.1:5391';
const PORT = 9333;
mkdirSync(out, { recursive: true });

const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', [
  '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', '--no-default-browser-check',
  `--remote-debugging-port=${PORT}`, `--user-data-dir=${join(here, 'profile')}`, 'about:blank',
], { stdio: 'ignore' });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let targets = null;
for (let i = 0; i < 50 && !targets; i++) {
  await sleep(200);
  try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); } catch { /* not up yet */ }
}
const page = targets.find((t) => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r, { once: true }));
let id = 0;
const pending = new Map();
const listeners = [];
ws.addEventListener('message', (e) => {
  const msg = JSON.parse(e.data);
  if (msg.id && pending.has(msg.id)) {
    const { resolve, reject } = pending.get(msg.id);
    pending.delete(msg.id);
    msg.error ? reject(new Error(JSON.stringify(msg.error))) : resolve(msg.result);
  } else if (msg.method) listeners.forEach((l) => l(msg));
});
const send = (method, params = {}) => new Promise((resolve, reject) => {
  const n = ++id;
  pending.set(n, { resolve, reject });
  ws.send(JSON.stringify({ id: n, method, params }));
});
const once = (method) => new Promise((r) => {
  const l = (m) => { if (m.method === method) { listeners.splice(listeners.indexOf(l), 1); r(m.params); } };
  listeners.push(l);
});

await send('Page.enable');
await send('Runtime.enable');
const errors = [];
listeners.push((m) => {
  if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails?.exception?.description || m.params.exceptionDetails?.text);
});

for (const job of jobs) {
  const { name, view, w, h, t = 0, b = 0, wait = 3500, tz = null, reduce = false, fullPage = false, page: path = null, dsf = 2, transparent = false } = job;
  await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: dsf, mobile: true, screenWidth: w, screenHeight: h });
  await send('Emulation.setDefaultBackgroundColorOverride', transparent ? { color: { r: 0, g: 0, b: 0, a: 0 } } : {});
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: reduce ? 'reduce' : 'no-preference' }] });
  const q = new URLSearchParams({ v: view, w, h, t, b, ...(tz ? { tz } : {}) });
  const loaded = once('Page.loadEventFired');
  await send('Page.navigate', { url: path ? `${BASE}/g/${path}` : `${BASE}/g/index.html?${q}` });
  await loaded;
  await sleep(wait);
  const m = await send('Runtime.evaluate', { expression: 'window.__metrics ? JSON.stringify(window.__metrics()) : null', returnByValue: true });
  if (m.result.value) writeFileSync(join(out, `${name}.json`), JSON.stringify(JSON.parse(m.result.value), null, 1));
  let clip = job.clip || null;
  if (fullPage) {
    // The reading scrolls inside its screen: grow the viewport to the content, keeping vh at h.
    const r = await send('Runtime.evaluate', { expression: 'document.querySelector(".screen.scroll")?.scrollHeight || 0', returnByValue: true });
    const full = Math.max(h, r.result.value);
    await send('Emulation.setDeviceMetricsOverride', { width: w, height: full, deviceScaleFactor: 2, mobile: true, screenWidth: w, screenHeight: full });
    await sleep(600);
    clip = { x: 0, y: 0, width: w, height: full, scale: 1 };
  }
  const shot = await send('Page.captureScreenshot', { format: 'png', ...(clip ? { clip, captureBeyondViewport: true } : {}) });
  writeFileSync(join(out, `${name}.png`), Buffer.from(shot.data, 'base64'));
  console.log(`${name}: ok${errors.length ? ` (errors: ${errors.splice(0).join(' | ')})` : ''}`);
}

ws.close();
chrome.kill();
