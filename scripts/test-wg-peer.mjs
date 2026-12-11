// Linux CI only: exercise real v14 create/export/delete APIs.
import assert from 'node:assert/strict';
const base = `http://127.0.0.1:${process.env.PORT ?? 51821}/api`;
const response = await fetch(base + '/session', {
  method: 'POST', headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ password: process.env.WG_PASSWORD }),
});
assert.equal(response.status, 200);
const cookie = response.headers.get('set-cookie').split(';')[0];
const headers = { cookie, 'Content-Type': 'application/json' };
const list = async () => (await fetch(base + '/wireguard/client', { headers })).json();
assert.equal((await list()).length, 0);
assert.equal((await fetch(base + '/wireguard/client', { method: 'POST', headers, body: JSON.stringify({ name: 'ci-peer' }) })).status, 200);
const [peer] = await list();
try {
  const result = await fetch(`${base}/wireguard/client/${peer.id}/configuration`, { headers });
  assert.equal(result.status, 200);
  const config = await result.text();
  assert.ok(config.includes(`Endpoint = ${process.env.WG_HOST}:${process.env.WG_CONFIG_PORT}`));
  assert.ok(config.includes(`DNS = ${process.env.WG_DEFAULT_DNS}`));
  const prefix = process.env.WG_DEFAULT_ADDRESS.replace('x', '');
  assert.ok(config.includes(`Address = ${prefix}2/24`));
  assert.ok(!/^(H[1-4]|S[1-4]|Jc|I[1-5])\s*=/m.test(config));
  const qr = await fetch(`${base}/wireguard/client/${peer.id}/qrcode.svg`, { headers });
  assert.equal(qr.status, 200);
} finally {
  assert.equal((await fetch(`${base}/wireguard/client/${peer.id}`, { method: 'DELETE', headers })).status, 200);
}
assert.equal((await list()).length, 0);
console.log('WireGuard peer creation, export port/subnet, QR and deletion verified.');
