// Executed inside the initialized container, before removing INIT_* secrets.
// No password, cookies or keys are printed.
import assert from 'node:assert/strict';
const base = 'http://127.0.0.1:51821/awg';
const call = (url, options) => fetch(base + url, { redirect: 'manual', ...options });
let res = await call('/api/session');
assert.equal(res.status, 401, 'Unauthenticated session API must return 401');
res = await call('/login');
assert.equal(res.status, 200, 'Login page failed');
const html = await res.text();
const asset = html.match(/(?:src|href)="(\/awg\/_nuxt\/[^" ]+\.js)"/);
assert.ok(asset, 'Missing prefixed Nuxt JS asset');
res = await fetch('http://127.0.0.1:51821' + asset[1]);
assert.equal(res.status, 200, 'Panel JS failed');
assert.ok(process.env.INIT_PASSWORD, 'Initial password not present for bootstrap verification');
res = await call('/api/auth/password', {
  method: 'POST', headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ username: process.env.INIT_USERNAME, password: process.env.INIT_PASSWORD, remember: false }),
});
assert.equal(res.status, 200, 'Initial login failed');
assert.equal((await res.json()).status, 'success', 'Initial authentication failed');
const cookies = res.headers.getSetCookie();
assert.ok(cookies.some(c => /path=\/awg\//i.test(c)), 'Session cookie must be scoped to /awg/');
assert.ok(cookies.some(c => /;\s*secure/i.test(c)), 'Session cookie must be secure');
const cookie = cookies.map(c => c.split(';')[0]).join('; ');
res = await call('/api/admin/interface', { headers: { cookie } });
assert.equal(res.status, 200, 'Authenticated admin API failed');
const data = await res.json();
assert.equal(data.port, 443, 'Wrong initial port');
assert.equal(data.ipv4Cidr, '10.6.6.0/24', 'Wrong initial subnet');
assert.equal(data.name, 'awg0', 'Wrong interface');
console.log('Bootstrap verified: login, cookie, /awg/ JS/API, initial UDP port and CIDR.');
