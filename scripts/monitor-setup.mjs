// Runs only as a short-lived helper on the private Docker network.
import fs from 'node:fs';
import { randomBytes } from 'node:crypto';
const dir = '/run/setup';
const base = 'http://beszel:8090';
const mode = process.argv[2] ?? 'provision';
const auth = JSON.parse(fs.readFileSync(`${dir}/auth.json`, 'utf8'));
let token;
async function api(route, body, method = body ? 'POST' : 'GET') {
  const res = await fetch(base + route, {
    method, signal: AbortSignal.timeout(15000),
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: token } : {}) },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  if (!res.ok) throw new Error(`Beszel API ${method} ${route.split('?')[0]}: HTTP ${res.status}`);
  return res.status === 204 ? null : res.json();
}
const login = await api('/api/collections/users/auth-with-password', {
  identity: auth.email, password: auth.password,
});
token = login.token;
if (!token || !login.record?.id) throw new Error('Beszel authentication did not return a user');
const host = '/beszel_socket/beszel.sock';
const query = '/api/collections/systems/records?filter=' + encodeURIComponent(`host="${host}"`);
if (mode === 'hub') {
  fs.writeFileSync(`${dir}/initialized.json`, JSON.stringify({ version: 1, hubOnly: true }) + '\n', { mode: 0o600 });
  console.log('Beszel: authenticated hub initialized without a local agent.');
} else if (mode === 'provision') {
  const info = await api('/api/beszel/info');
  if (!/^ssh-ed25519 /.test(info.key)) throw new Error('Unexpected hub public key');
  fs.writeFileSync(`${dir}/hub-key.pub`, info.key + '\n', { mode: 0o644 });
  const found = await api(query);
  const system = found.items[0] ?? await api('/api/collections/systems/records', {
    name: process.env.DOMAIN, host, port: '45876', users: [login.record.id],
  });
  const fps = await api('/api/collections/fingerprints/records?filter=' + encodeURIComponent(`system="${system.id}"`));
  const fp = fps.items[0] ?? await api('/api/collections/fingerprints/records', {
    system: system.id, token: randomBytes(24).toString('hex'),
  });
  if (!fp.token) throw new Error('Missing local agent token');
  fs.writeFileSync(`${dir}/agent-token`, fp.token + '\n', { mode: 0o600 });
  console.log('Beszel: local system and agent credentials provisioned.');
} else if (mode === 'verify') {
  let online = false;
  for (let n = 0; n < 60; n++) {
    const data = await api(query);
    if (data.items.some(s => s.status === 'up')) { online = true; break; }
    await new Promise(resolve => setTimeout(resolve, 2000));
  }
  if (!online) throw new Error('Local Beszel system did not become online within 120 seconds');
  fs.writeFileSync(`${dir}/initialized.json`, JSON.stringify({ version: 1, host }) + '\n', { mode: 0o600 });
  console.log('Beszel: authenticated hub API verified; local agent is online.');
} else throw new Error('Unknown setup mode');
