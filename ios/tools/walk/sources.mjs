// What a walk's golden and tape are made from (architecture.md 4.5, the fast path): the web, the server, the oracle
// itself, the calendar table the lunar shim reads, and the walk file. Their sha256 is written in each tape header;
// `run.mjs --check` regenerates only the walks whose header no longer matches (`--full`: every walk).

import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { basename, join } from 'node:path';

const DIRS = ['web/js', 'server/src', 'server/test/helpers', 'ios/tools/walk', 'ios/tools/walk/policy'];

/** The calendar table the lunar shim reads: A's fixture once it lands, the preview copy until then. */
export function calendarPath(repo) {
  return [
    join(repo, 'ios', 'StillburnKit', 'Tests', 'StillburnRulesTests', 'Fixtures', 'calendar.json'),
    join(repo, 'ios', 'docs', 'rebuild', 'fixtures-preview', 'calendar.json'),
  ].find((p) => existsSync(p));
}

/** sha256 over every source file (by its path in the repository, then its bytes) and the walk file. */
export function sourcesHash(repo, walkPath) {
  const h = createHash('sha256');
  const add = (label, bytes) => {
    h.update(`${label}\n`);
    h.update(bytes);
    h.update('\n');
  };
  for (const dir of DIRS) {
    const abs = join(repo, dir);
    if (!existsSync(abs)) continue;
    for (const f of readdirSync(abs).filter((x) => x.endsWith('.js') || x.endsWith('.mjs')).sort()) {
      add(`${dir}/${f}`, readFileSync(join(abs, f)));
    }
  }
  const cal = calendarPath(repo);
  if (cal) add(cal.slice(repo.length + 1), readFileSync(cal));
  add(`walks/${basename(walkPath)}`, readFileSync(walkPath));
  return h.digest('hex');
}
