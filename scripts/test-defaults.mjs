// Check actual Compose interpolation, especially bcrypt '$' preservation.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
const cleanEnv = { ...process.env };
for (const [, key] of fs.readFileSync('.env.example', 'utf8').matchAll(/^([A-Z_][A-Z0-9_]*)=/gm)) delete cleanEnv[key];
const config = JSON.parse(execFileSync('docker', ['compose', '--env-file', '.env.example', 'config', '--format', 'json'], { encoding: 'utf8', env: cleanEnv }));
const service = config.services.wg;
const env = service.environment;
// Compose's re-serializable config output escapes '$' as '$$'. Runtime login
// tests additionally verify the actual container receives a usable bcrypt hash.
assert.equal(env.PASSWORD_HASH.replace(/\$\$/g, '$'), '$2a$12$s29helMHxnEwK0Y9FU.Q2eMOFa3bt6ATZJz5gOhfhMHY99LCGBWfq');
assert.equal(env.WG_HOST, '83.141.95.87');
assert.equal(env.WG_DEFAULT_DNS, '9.9.9.9');
assert.equal(env.WG_DEFAULT_ADDRESS, '10.0.8.x');
assert.equal(String(env.WG_PORT), '51820');
assert.equal(String(env.WG_CONFIG_PORT), '8443');
assert.equal(String(env.PORT), '51821');
assert.equal(env.LANG, 'en');
assert.ok(service.ports.some(p => p.target === 51820 && String(p.published) === '8443' && p.protocol === 'udp'));
assert.ok(service.cap_add.includes('NET_ADMIN') && service.cap_add.includes('SYS_MODULE'));
console.log('Requested docker-run defaults and literal bcrypt hash verified in Compose.');
