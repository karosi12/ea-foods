import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, it } from 'node:test';

import { createApp } from '../src/app.js';
import { createLogger } from '../src/logger.js';

describe('notify-svc', () => {
  let server;
  let baseUrl;
  let lines;

  before(async () => {
    const logger = createLogger({ write: (line) => lines.push(JSON.parse(line)) });
    server = createApp({ logger }).listen(0);
    await new Promise((resolve) => server.once('listening', resolve));
    baseUrl = `http://127.0.0.1:${server.address().port}`;
  });

  beforeEach(() => {
    lines = [];
  });

  after(() => new Promise((resolve) => server.close(resolve)));

  // The request log line is written on 'finish', which can land just after the client has
  // the response.
  const waitForLogs = () => new Promise((resolve) => setImmediate(resolve));

  it('GET /health returns ok and logs the request', async () => {
    const res = await fetch(`${baseUrl}/health`);

    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { status: 'ok' });

    await waitForLogs();
    const requestLogs = lines.filter((l) => l.msg === 'request');
    assert.equal(requestLogs.length, 1);
    assert.equal(requestLogs[0].path, '/health');
    assert.equal(requestLogs[0].status, 200);
  });

  it('GET /notify logs a notification', async () => {
    const res = await fetch(`${baseUrl}/notify`);

    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { message: 'notification logged' });
    await waitForLogs();
    assert.ok(lines.some((l) => l.msg === 'notification received'));
  });

  it('GET /notify/anything is routed to the notify handler', async () => {
    const res = await fetch(`${baseUrl}/notify/order-shipped`);
    assert.equal(res.status, 200);
  });

  it('unknown paths return a JSON 404', async () => {
    const res = await fetch(`${baseUrl}/nope`);

    assert.equal(res.status, 404);
    assert.deepEqual(await res.json(), { error: 'not found' });
  });
});
