// Contact sheet of one guardian's appearing, waiting for each frame to finish drawing.
//   node lab/shoot.mjs <key> <outdir> [t ...]      (needs the server on :5280)
// Writes <outdir>/<key>-<t>.png per moment and <outdir>/<key>-sheet.png side by side.
//   LAB_QUERY=...  more of the lab's query (light=0, check=1, bench=1, mod=...)
//   LAB_TAG=-x     appended to each file name; with check=1 also writes <key><tag>-info.json
import { spawn, execFileSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { join } from 'node:path';

const [key, out, ...ts] = process.argv.slice(2);
const extra = process.env.LAB_QUERY ? `&${process.env.LAB_QUERY}` : '';
const tag = process.env.LAB_TAG || '';
const times = ts.length ? ts : ['0.12', '0.25', '0.4', '0.55', '0.7', '0.85'];
mkdirSync(out, { recursive: true });

const base = join(homedir(), 'Library/Caches/ms-playwright');
const shell = readdirSync(base).filter((d) => d.startsWith('chromium_headless_shell')).sort().pop();
const bin = join(base, shell, 'chrome-headless-shell-mac-arm64/chrome-headless-shell');
const profile = mkdtempSync(join(tmpdir(), 'lab-'));
const chrome = spawn(bin, ['--remote-debugging-port=0', `--user-data-dir=${profile}`, '--hide-scrollbars', '--mute-audio', '--no-first-run', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const wsUrl = await new Promise((resolve, reject) => {
  let buf = '';
  chrome.stderr.on('data', (d) => { buf += d; const m = buf.match(/ws:\/\/\S+/); if (m) resolve(m[0]); });
  setTimeout(() => reject(new Error('no devtools url')), 15000);
});

const port = new URL(wsUrl).port;
const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' })).json();
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r));
let id = 0;
const waiting = new Map();
ws.addEventListener('message', (e) => { const m = JSON.parse(e.data); if (m.id && waiting.has(m.id)) { waiting.get(m.id)(m); waiting.delete(m.id); } });
const send = (method, params = {}) => new Promise((resolve) => { const i = ++id; waiting.set(i, resolve); ws.send(JSON.stringify({ id: i, method, params })); });

await send('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
const files = [];
for (const t of times) {
  await send('Page.navigate', { url: `http://localhost:5280/lab/light.html?g=${key}&t=${t}${extra}` });
  const t0 = Date.now();
  for (;;) {
    const r = await send('Runtime.evaluate', { expression: 'document.title' });
    if (r.result?.result?.value === 'ready') break;
    if (Date.now() - t0 > 20000) { console.error(`timeout at t=${t}`); break; }
    await new Promise((r) => setTimeout(r, 100));
  }
  await new Promise((r) => setTimeout(r, 120));
  const info = await send('Runtime.evaluate', { expression: 'JSON.stringify({ geom: window.__geom || null, bench: window.__bench || null })' });
  const parsed = JSON.parse(info.result?.result?.value || '{}');
  if (parsed.geom) writeFileSync(join(out, `${key}${tag}-info.json`), JSON.stringify(parsed));
  const shot = await send('Page.captureScreenshot', { format: 'png' });
  const f = join(out, `${key}-${t}${tag}.png`);
  writeFileSync(f, Buffer.from(shot.result.data, 'base64'));
  files.push(f);
}
ws.close();
chrome.kill();
try { rmSync(profile, { recursive: true, force: true, maxRetries: 5 }); } catch {}
const sheet = join(out, `${key}-sheet.png`);
if (files.length <= 12) execFileSync('magick', ['montage', ...files, '-tile', `${files.length}x1`, '-geometry', '390x844+6+0', '-background', '#000', sheet]);
console.log(sheet);
