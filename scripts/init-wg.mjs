import fs from 'node:fs';
import { randomBytes } from 'node:crypto';
const port = Number(process.env.WG_PORT ?? 8443);
const subnet = process.env.WG_SUBNET ?? '10.6.6.0/24';
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('WG_PORT must be 1..65535');
const match = subnet.match(/^(\d+)\.(\d+)\.(\d+)\.0\/24$/);
if (!match || match.slice(1).some(n => Number(n) > 255) || !/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(subnet)) {
  throw new Error('WG_SUBNET must be a private IPv4 /24 network, e.g. 10.6.6.0/24 (v14 limitation)');
}
if (subnet === '172.30.66.0/24') throw new Error('WG_SUBNET overlaps the Docker backend');
const state = { port, subnet };
fs.mkdirSync('.runtime', { recursive: true, mode: 0o700 });
if (fs.existsSync('.runtime/wg-state.json')) {
  const before = JSON.parse(fs.readFileSync('.runtime/wg-state.json'));
  if (before.port !== port || before.subnet !== subnet) throw new Error('Port/subnet differs from installed WG state; restore .env before proceeding.');
  if (!fs.existsSync('.runtime/wg.env')) throw new Error('Missing .runtime/wg.env; restore it from backup.');
}
if (process.argv[2] === 'write') {
  const hash = fs.readFileSync('.runtime/wg-hash.tmp', 'utf8').trim();
  if (!/^\$2[aby]\$\d\d\$[./A-Za-z0-9]{53}$/.test(hash)) throw new Error('Invalid bcrypt hash');
  const address = subnet.replace('0/24', 'x');
  fs.writeFileSync('.runtime/wg.env', `PASSWORD_HASH='${hash}'\nWG_DEFAULT_ADDRESS=${address}\n`, { mode: 0o600 });
  fs.writeFileSync('.runtime/wg-state.json', JSON.stringify(state) + '\n', { mode: 0o600 });
} else if (!fs.existsSync('.runtime/wg.env') && !fs.existsSync('.runtime/wg-password.tmp')) {
  const password = randomBytes(24).toString('hex');
  fs.writeFileSync('.runtime/wg-password.tmp', password, { mode: 0o600 });
  fs.writeFileSync('.runtime/wg-credentials.txt', `Panel: https://${process.env.DOMAIN}/wg/\nPassword: ${password}\n`, { mode: 0o600 });
}
console.log(`WireGuard config: UDP/${port}, ${subnet}`);
