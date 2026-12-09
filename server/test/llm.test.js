import { test } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createLlm, extractJson, validate, wireSchema } from '../src/llm.js';
import { RESTATE_SCHEMA, readingSchema } from '../src/oracle.js';

// A stand-in for an OpenAI-compatible endpoint. `script` decides each answer from the request body.
async function fakeEndpoint(script) {
  const seen = [];
  const server = http.createServer(async (req, res) => {
    let raw = '';
    for await (const chunk of req) raw += chunk;
    const body = JSON.parse(raw);
    seen.push({ auth: req.headers.authorization, effort: body.reasoning_effort ?? null, format: body.response_format?.type, body });
    const [status, reply] = script(body, seen.length);
    res.writeHead(status, { 'content-type': 'application/json' });
    res.end(JSON.stringify(reply));
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  return { server, seen, url: `http://127.0.0.1:${server.address().port}/v1` };
}

const answer = (content) => [200, { choices: [{ message: { content } }], usage: { prompt_tokens: 10, completion_tokens: 5 } }];
const LINE_SCHEMA = {
  type: 'object',
  properties: { line: { type: 'string', maxLength: 40 } },
  required: ['line'],
  additionalProperties: false,
};
const cfg = (url, more = {}) => ({ baseUrl: url, apiKey: 'secret-key', model: 'm', reasoningEffort: '', timeoutMs: 5000, ...more });

test('a model that turns down reasoning_effort is asked again without it, and never again with it', async () => {
  const { server, seen, url } = await fakeEndpoint((body) => (body.reasoning_effort
    ? [400, { error: { message: 'reasoning_effort is not supported' } }]
    : answer('```json\n{"line": "It weighs on you."}\n```')));
  const logs = [];
  const llm = createLlm(cfg(url, { reasoningEffort: 'low' }), (m) => logs.push(m));
  try {
    const first = await llm.chatJSON({ job: 'restate', version: 'v1', system: 's', user: 'u' });
    assert.equal(first.ok, true);
    assert.equal(first.data.line, 'It weighs on you.');
    assert.deepEqual(seen.map((s) => s.effort), ['low', null]);
    await llm.chatJSON({ system: 's', user: 'u' });
    assert.deepEqual(seen.map((s) => s.effort), ['low', null, null]);
    // No schema given: a plain JSON object is asked for.
    assert.ok(seen.every((s) => s.auth === 'Bearer secret-key' && s.format === 'json_object'));
    // The log says what happened, by job and prompt version, never the key or the address.
    assert.ok(logs.some((l) => l.includes('restate@v1') && l.includes('turned down reasoning_effort')));
    assert.ok(logs.some((l) => /ok \d+ms in=10 out=5/.test(l)));
    assert.ok(logs.every((l) => !l.includes('secret-key') && !l.includes('127.0.0.1')));
  } finally {
    server.close();
  }
});

test('a schema is sent as strict json_schema, without the limits only this side checks', async () => {
  const { server, seen, url } = await fakeEndpoint(() => answer('{"line": "It weighs on you."}'));
  const llm = createLlm(cfg(url));
  try {
    const r = await llm.chatJSON({ job: 'restate', system: 's', user: 'u', schema: LINE_SCHEMA });
    assert.equal(r.ok, true);
    const rf = seen[0].body.response_format;
    assert.equal(rf.type, 'json_schema');
    assert.equal(rf.json_schema.strict, true);
    assert.equal(rf.json_schema.name, 'restate');
    assert.deepEqual(rf.json_schema.schema.properties.line, { type: 'string' });
  } finally {
    server.close();
  }
});

test('a model that turns down json_schema gets json_object from then on, and the answer is still checked', async () => {
  const { server, seen, url } = await fakeEndpoint((body) => (body.response_format.type === 'json_schema'
    ? [400, { error: { message: "Invalid parameter: 'response_format' of type 'json_schema' is not supported with this model." } }]
    : answer('{"line": "It weighs on you."}')));
  const logs = [];
  const llm = createLlm(cfg(url), (m) => logs.push(m));
  try {
    assert.equal((await llm.chatJSON({ system: 's', user: 'u', schema: LINE_SCHEMA })).ok, true);
    assert.equal((await llm.chatJSON({ system: 's', user: 'u', schema: LINE_SCHEMA })).ok, true);
    assert.deepEqual(seen.map((s) => s.format), ['json_schema', 'json_object', 'json_object']);
    assert.ok(logs.some((l) => l.includes('turned down json_schema')));
  } finally {
    server.close();
  }
});

test('an answer that does not fit the schema is refused, and the words are not logged', async () => {
  const { server, url } = await fakeEndpoint(() => answer('{"line": "This line is far too long to fit inside forty characters, surely."}'));
  const logs = [];
  const llm = createLlm(cfg(url), (m) => logs.push(m));
  try {
    const r = await llm.chatJSON({ job: 'restate', system: 's', user: 'u', schema: LINE_SCHEMA });
    assert.deepEqual(r, { ok: false, reason: 'schema' });
    assert.ok(logs.some((l) => l.includes('off-schema ($.line: too long)')));
    assert.ok(logs.every((l) => !l.includes('forty characters')));
  } finally {
    server.close();
  }
});

test('a busy or failing endpoint is tried once more, and only once', async () => {
  const { server, seen, url } = await fakeEndpoint((body, n) => (n === 1 ? [503, { error: 'busy' }] : answer('{"line": "Again."}')));
  const llm = createLlm(cfg(url));
  try {
    const r = await llm.chatJSON({ system: 's', user: 'u', schema: LINE_SCHEMA });
    assert.equal(r.ok, true);
    assert.equal(seen.length, 2);
  } finally {
    server.close();
  }
  const down = await fakeEndpoint(() => [429, { error: 'slow down' }]);
  const llm2 = createLlm(cfg(down.url));
  try {
    const r = await llm2.chatJSON({ system: 's', user: 'u', schema: LINE_SCHEMA });
    assert.deepEqual(r, { ok: false, reason: 'http 429' });
    assert.equal(down.seen.length, 2);
  } finally {
    down.server.close();
  }
});

test('a dead endpoint is a network failure, retried once, inside the time limit', async () => {
  const llm = createLlm(cfg('http://127.0.0.1:9/v1', { timeoutMs: 4000 }));
  const t0 = Date.now();
  const r = await llm.chatJSON({ system: 's', user: 'u' });
  assert.deepEqual(r, { ok: false, reason: 'network' });
  assert.ok(Date.now() - t0 < 4000);
});

test('no model configured: nothing is sent', async () => {
  const llm = createLlm({ baseUrl: '', apiKey: '', model: 'm' });
  assert.equal(llm.configured, false);
  assert.deepEqual(await llm.chatJSON({ system: 's', user: 'u' }), { ok: false, reason: 'off' });
});

test('JSON is found with or without fences, and only objects count', () => {
  assert.deepEqual(extractJson('{"a":1}'), { a: 1 });
  assert.deepEqual(extractJson('Sure:\n```json\n{"a": [1]}\n```'), { a: [1] });
  assert.equal(extractJson('[1,2]'), null);
  assert.equal(extractJson('no json'), null);
  assert.equal(extractJson(null), null);
});

test('the restatement schema: what passes and what does not', () => {
  const ok = {
    line: 'You carry it alone.', need_more: false, probe: null, decline: 'none', route: 'when', act: 'leave',
    occasion: true, occasion_in_days: 3, is_crisis: false,
  };
  assert.deepEqual(validate(RESTATE_SCHEMA, ok), []);
  assert.deepEqual(validate(RESTATE_SCHEMA, { ...ok, probe: { question: 'Tired from what?', options: ['a', 'b', 'c'] } }), []);
  assert.ok(validate(RESTATE_SCHEMA, { ...ok, probe: { question: 'Why?', options: ['a', 'b'] } }).length);
  assert.ok(validate(RESTATE_SCHEMA, { ...ok, route: 'decline' }).length);
  assert.ok(validate(RESTATE_SCHEMA, { ...ok, act: 'jump' }).length);
  assert.ok(validate(RESTATE_SCHEMA, { ...ok, occasion_in_days: 3.5 }).length);
  assert.ok(validate(RESTATE_SCHEMA, { ...ok, occasion_in_days: 90 }).length);
  const { decline, ...missing } = ok;
  assert.deepEqual(validate(RESTATE_SCHEMA, missing), ['$.decline: missing']);
  // Strict mode wants every property required and no extras, at every level.
  const wire = wireSchema(RESTATE_SCHEMA);
  assert.deepEqual(wire.required, Object.keys(wire.properties));
  assert.equal(wire.additionalProperties, false);
  assert.ok(!JSON.stringify(wire).match(/maxLength|minimum|maximum|minItems|maxItems/));
});

test('the reading schema only lets the model pick one of the two remedies', () => {
  const s = readingSchema(['burn', 'seal']);
  const ok = { focus: 'on your project', line: 'It is not the measure of you.', remedy: 'seal', emotion: 'anger', is_crisis: false };
  assert.deepEqual(validate(s, ok), []);
  assert.ok(validate(s, { ...ok, remedy: 'lamp' }).length);
  assert.ok(validate(s, { ...ok, emotion: 'joy' }).length);
});
