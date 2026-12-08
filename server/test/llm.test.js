import { test } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createLlm, extractJson } from '../src/llm.js';

// A stand-in for an OpenAI-compatible endpoint that turns down reasoning_effort.
async function fakeEndpoint() {
  const seen = [];
  const server = http.createServer(async (req, res) => {
    let raw = '';
    for await (const chunk of req) raw += chunk;
    const body = JSON.parse(raw);
    seen.push({ auth: req.headers.authorization, effort: body.reasoning_effort ?? null, format: body.response_format?.type });
    if (body.reasoning_effort) {
      res.writeHead(400, { 'content-type': 'application/json' });
      return res.end(JSON.stringify({ error: { message: 'reasoning_effort is not supported' } }));
    }
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({
      choices: [{ message: { content: '```json\n{"line": "It weighs on you."}\n```' } }],
      usage: { prompt_tokens: 10, completion_tokens: 5 },
    }));
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  return { server, seen, url: `http://127.0.0.1:${server.address().port}/v1` };
}

test('a model that turns down reasoning_effort is asked again without it, and never again with it', async () => {
  const { server, seen, url } = await fakeEndpoint();
  const logs = [];
  const llm = createLlm({ baseUrl: url, apiKey: 'secret-key', model: 'm', reasoningEffort: 'low', timeoutMs: 5000 }, (m) => logs.push(m));
  try {
    const first = await llm.chatJSON({ system: 's', user: 'u' });
    assert.equal(first.ok, true);
    assert.equal(first.data.line, 'It weighs on you.');
    assert.deepEqual(seen.map((s) => s.effort), ['low', null]);
    await llm.chatJSON({ system: 's', user: 'u' });
    assert.deepEqual(seen.map((s) => s.effort), ['low', null, null]);
    assert.ok(seen.every((s) => s.auth === 'Bearer secret-key' && s.format === 'json_object'));
    // The log says what happened, never the key or the address.
    assert.ok(logs.some((l) => l.includes('turned down reasoning_effort')));
    assert.ok(logs.every((l) => !l.includes('secret-key') && !l.includes('127.0.0.1')));
  } finally {
    server.close();
  }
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
