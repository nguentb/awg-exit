import assert from 'node:assert/strict';
const base = `http://127.0.0.1:${process.env.PORT ?? 51821}`;
const session = await fetch(base + '/api/session');
assert.deepEqual(await session.json(), { requiresPassword: true, authenticated: false });
const denied = await fetch(base + '/api/wireguard/client');
// Some stock v14 builds return 500 instead of 401 because their middleware
// calls Express-style response methods on a Node response. Verify denial and
// absence of peer data without changing upstream code.
assert.ok([401, 500].includes(denied.status), 'Client list must deny unauthenticated access');
assert.ok(!Array.isArray(await denied.json()), 'Unauthenticated request exposed peer data');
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
