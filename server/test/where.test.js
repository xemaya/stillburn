// The help lines follow where the phone is (web/js/where.js, doc 13 §5–6).

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { countryOf } from '../../web/js/where.js';
import { CRISIS } from '../../web/js/copy.js';

test('the time zone says where she is', () => {
  assert.equal(countryOf('America/Chicago', []), 'US');
  assert.equal(countryOf('America/Indiana/Indianapolis', []), 'US');
  assert.equal(countryOf('Pacific/Honolulu', []), 'US');
  assert.equal(countryOf('America/Toronto', ['en-US']), 'CA');
  assert.equal(countryOf('America/Vancouver', []), 'CA');
  assert.equal(countryOf('Europe/London', []), 'GB');
  assert.equal(countryOf('Europe/Dublin', ['en-GB']), 'IE');
  assert.equal(countryOf('Australia/Sydney', []), 'AU');
  assert.equal(countryOf('Pacific/Auckland', []), 'NZ');
});

test('a zone we have no lines for wins over the language', () => {
  assert.equal(countryOf('Europe/Paris', ['en-US']), 'other');
  assert.equal(countryOf('America/Mexico_City', ['es-MX']), 'other');
});

test('a zone that says nothing falls back to the language', () => {
  assert.equal(countryOf('UTC', ['en-GB', 'en']), 'GB');
  assert.equal(countryOf('', ['en-AU']), 'AU');
  assert.equal(countryOf('Etc/UTC', ['fr-FR']), 'other');
});

test('every country we know has its lines and an emergency number, and texts open on any phone', () => {
  for (const c of ['US', 'GB', 'CA', 'AU', 'IE', 'NZ']) {
    assert.ok(CRISIS.lines[c]?.length, c);
    assert.ok(CRISIS.emergency[c]?.length, c);
  }
  assert.ok(CRISIS.lines.other.length);
  for (const lines of Object.values(CRISIS.lines)) {
    for (const [what, who, href] of lines) {
      assert.ok(what && who, href);
      assert.match(href, /^(tel:\d+|sms:\d+(\?&body=[A-Z]+)?|https:\/\/\S+)$/);
    }
  }
});
