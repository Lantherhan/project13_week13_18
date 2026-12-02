const test = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('../src/app');

async function withServer(run, poolOverrides = {}) {
  const app = createApp({
    pool: {
      query: async () => [[{ ok: 1 }]],
      execute: async () => [[], []],
      ...poolOverrides,
    },
    env: { JWT_SECRET: 'test-secret-with-at-least-thirty-two-characters' },
  });
  const server = app.listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  const address = server.address();
  try {
    await run(`http://127.0.0.1:${address.port}`);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

test('rejects invalid registration input before accessing MySQL', async () => {
  await withServer(async (baseUrl) => {
    const response = await fetch(`${baseUrl}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: 'A', email: 'not-an-email', password: 'short' }),
    });

    assert.equal(response.status, 400);
    assert.match((await response.json()).error, /valid email/i);
  });
});

test('requires authentication before exposing appointment data', async () => {
  await withServer(async (baseUrl) => {
    const response = await fetch(`${baseUrl}/api/appointments`);
    assert.equal(response.status, 401);
    assert.deepEqual(await response.json(), { error: 'Authentication is required.' });
  });
});

test('requires a valid signing secret at startup', () => {
  assert.throws(
    () => createApp({ pool: {}, env: { JWT_SECRET: 'short' } }),
    /at least 32 characters/,
  );
});

test('reports database unavailability through the health endpoint', async () => {
  await withServer(
    async (baseUrl) => {
      const response = await fetch(`${baseUrl}/api/health`);
      assert.equal(response.status, 503);
      assert.deepEqual(await response.json(), {
        status: 'unavailable',
        database: 'disconnected',
      });
    },
    {
      query: async () => {
        throw Object.assign(new Error('connection refused'), {
          code: 'ECONNREFUSED',
        });
      },
    },
  );
});
