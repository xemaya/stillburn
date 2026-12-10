import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadCases, runCase } from '../eval/suites.js';

// The eval without the model (server/eval/README.md): the field checks against canned answers, the
// crisis check and the refusals on the phone, and every matter's path with the prewritten lines.
test('the eval, without the model, passes every case', async () => {
  const failed = [];
  for (const c of loadCases()) {
    const r = await runCase(c, null);
    if (r.status === 'fail') failed.push(`${c.suite}/${c.id}: ${r.fails.join('; ')}`);
  }
  assert.deepEqual(failed, []);
});
