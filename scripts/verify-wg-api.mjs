import assert from 'node:assert/strict';
const base = 'http://127.0.0.1:51821';
const session = await fetch(base + '/api/session');
assert.deepEqual(await session.json(), { requiresPassword: true, authenticated: false });
const denied = await fetch(base + '/api/wireguard/client');
assert.equal(denied.status, 401, 'Client list must require authentication');
const login = await fetch(base + '/api/session', {
  method: 'POST', headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ password: process.env.WG_PASSWORD }),
});
assert.equal(login.status, 200, 'Panel login failed');
const cookie = login.headers.get('set-cookie')?.split(';')[0];
assert.ok(cookie, 'Missing session cookie');
const clients = await fetch(base + '/api/wireguard/client', { headers: { cookie } });
assert.equal(clients.status, 200, 'Authenticated client API failed');
assert.ok(Array.isArray(await clients.json()));
console.log('wg-easy v14: password authentication and client API verified.');
