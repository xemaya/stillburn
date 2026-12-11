// Records each guardian's appearing light, frame by frame, exactly as the web draws it (web/lab/light.html,
// dice fixed), and writes it as a video with an alpha channel for the app to play over the card.
//   node ios/tools/light/render.mjs <outdir> [key ...]     (needs the web server on :5280, and ffmpeg)
// Per guardian: <outdir>/<key>.mov (HEVC with alpha, premultiplied, 30 fps, the light only, at 2x, cropped to
// where it reaches on the web's 390 x 844 screen) and <outdir>/<key>.json (where the card was and the crop, so the
// app can line its card up with the light). KEEP=1 keeps each guardian's frames (their folder is printed).
// The app's copies live in StillburnKit/Resources/Plates/light.
import { spawn, execFileSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { join } from 'node:path';

const ALL = ['acala', 'akasagarbha', 'amitabha', 'mahasthamaprapta', 'manjushri', 'sahasrabhuja', 'samantabhadra', 'vairocana'];
const [out, ...want] = process.argv.slice(2);
if (!out) { console.error('usage: render.mjs <outdir> [key ...]'); process.exit(2); }
const keys = want.length ? want : ALL;
const FPS = 30;
mkdirSync(out, { recursive: true });

const base = join(homedir(), 'Library/Caches/ms-playwright');
const shell = readdirSync(base).filter((d) => d.startsWith('chromium_headless_shell')).sort().pop();
const bin = join(base, shell, 'chrome-headless-shell-mac-arm64/chrome-headless-shell');
const profile = mkdtempSync(join(tmpdir(), 'light-'));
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
const value = async (expression) => (await send('Runtime.evaluate', { expression, awaitPromise: true })).result?.result?.value;

await send('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 2, mobile: true });

for (const key of keys) {
  const frames = mkdtempSync(join(tmpdir(), `light-${key}-`));
  let geom = null;
  let n = 0;
  for (let i = 0; ; i++) {
    const t = geom ? Math.min(1, (i * 1000) / FPS / geom.ms) : 0;
    await send('Page.navigate', { url: `http://localhost:5280/lab/light.html?g=${key}&t=${t}&check=1` });
    const t0 = Date.now();
    while ((await value('document.title')) !== 'ready') {
      if (Date.now() - t0 > 20000) throw new Error(`${key}: timeout at t=${t}`);
      await new Promise((r) => setTimeout(r, 40));
    }
    if (!geom) {
      geom = JSON.parse(await value('JSON.stringify(window.__geom)'));
      continue; // that load was only for the geometry; frame 0 is drawn next
    }
    const png = await value("document.getElementById('fx').toDataURL('image/png')");
    writeFileSync(join(frames, `f${String(n++).padStart(4, '0')}.png`), Buffer.from(png.split(',')[1], 'base64'));
    if (t >= 1) break;
  }
  // Only the part of the screen the light ever reaches (the brightest of every frame, trimmed), with even sides.
  const box = execFileSync('magick', [join(frames, 'f*.png'), '-evaluate-sequence', 'max', '-alpha', 'extract', '-threshold', '1%',
    '-format', '%@', 'info:']).toString().trim();
  const [, bw, bh, bx, by] = box.match(/(\d+)x(\d+)\+(\d+)\+(\d+)/).map(Number);
  const pad = 8;
  const x = Math.max(0, bx - pad) & ~1;
  const y = Math.max(0, by - pad) & ~1;
  const cw = Math.min(geom.w * geom.dpr - x, bw + 2 * pad + 1) & ~1;
  const ch = Math.min(geom.h * geom.dpr - y, bh + 2 * pad + 1) & ~1;
  const mov = join(out, `${key}.mov`);
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', join(frames, 'f%04d.png'),
    // AVFoundation draws an alpha video as premultiplied: straight colours would glow far too bright at the edges.
    '-vf', `crop=${cw}:${ch}:${x}:${y},premultiply=inplace=1`,
    '-c:v', 'hevc_videotoolbox', '-alpha_quality', '0.75', '-q:v', '50', '-tag:v', 'hvc1', '-pix_fmt', 'bgra', mov]);
  // crop: where the video sits on the 390 x 844 screen, in points.
  const crop = { x: x / geom.dpr, y: y / geom.dpr, width: cw / geom.dpr, height: ch / geom.dpr };
  writeFileSync(join(out, `${key}.json`), JSON.stringify({ ...geom, fps: FPS, frames: n, crop }, null, 2) + '\n');
  if (process.env.KEEP) console.log(`frames kept in ${frames}`); else rmSync(frames, { recursive: true, force: true });
  console.log(`${key}: ${n} frames -> ${mov}`);
}
ws.close();
chrome.kill();
try { rmSync(profile, { recursive: true, force: true, maxRetries: 5 }); } catch {}
