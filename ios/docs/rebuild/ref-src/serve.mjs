// A read-only static server for the reference renders: the web prototype's css/js/img and the iOS
// package's fonts and plates, exactly as the real server maps them, plus this folder under /g/.
// No database, no model. /api/me answers with a sample account so the sheets show their full state.
// Usage: node serve.mjs <repo> <port>
import { createServer } from 'node:http';
import { createReadStream, statSync } from 'node:fs';
import { join, normalize, extname, dirname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = process.argv[2];
const port = Number(process.argv[3] || 5391);
const here = dirname(fileURLToPath(import.meta.url));
const res_ = join(repo, 'ios/StillburnKit/Sources/StillburnKit/Resources');
const ROOTS = [
  ['/assets/plates/', join(res_, 'Plates')],
  ['/assets/fonts/', join(res_, 'Fonts')],
  ['/g/', here],
  ['/css/', join(repo, 'web/css')],
  ['/js/', join(repo, 'web/js')],
  ['/img/', join(repo, 'web/img')],
];
const MIME = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.jpg': 'image/jpeg', '.png': 'image/png', '.ttf': 'font/ttf', '.json': 'application/json' };

const ME = {
  ai: { on: true, provider: 'Example Provider', version: 'ai-2026-12-09' },
  consent: { granted: true, current: true },
  wallet: { balance: 0, bought: 0, refunded: 0, gift: true },
};

createServer((req, res) => {
  const path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (path === '/api/me') { res.setHeader('content-type', 'application/json'); return res.end(JSON.stringify(ME)); }
  if (path.startsWith('/api/')) { res.setHeader('content-type', 'application/json'); return res.end('{}'); }
  for (const [prefix, dir] of ROOTS) {
    if (!path.startsWith(prefix)) continue;
    const full = normalize(join(dir, path.slice(prefix.length)));
    if (!full.startsWith(dir + sep)) break;
    try {
      if (!statSync(full).isFile()) break;
    } catch { break; }
    res.setHeader('content-type', MIME[extname(full)] || 'application/octet-stream');
    return createReadStream(full).pipe(res);
  }
  res.statusCode = 404;
  res.end('not found');
}).listen(port, '127.0.0.1', () => console.log(`reference server on http://127.0.0.1:${port}`));
