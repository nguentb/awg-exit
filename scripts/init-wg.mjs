import fs from 'node:fs';
const port = Number(process.env.WG_PORT ?? 51820);
const configPort = Number(process.env.WG_CONFIG_PORT ?? 8443);
const uiPort = Number(process.env.PORT ?? 51821);
const address = process.env.WG_DEFAULT_ADDRESS ?? '10.0.8.x';
const subnet = address.replace(/\.x$/, '.0/24');
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('WG_PORT must be 1..65535');
for (const [name, value] of [['WG_CONFIG_PORT', configPort], ['PORT', uiPort]]) {
  if (!Number.isInteger(value) || value < 1 || value > 65535) throw new Error(`${name} must be 1..65535`);
}
if (!/^\$2[aby]\$(0[4-9]|[12]\d|3[01])\$[./A-Za-z0-9]{53}$/.test(process.env.PASSWORD_HASH ?? '')) throw new Error('Set a valid PASSWORD_HASH in .env, enclosed in single quotes.');
if (!/^[A-Za-z0-9][A-Za-z0-9.-]*$/.test(process.env.WG_HOST ?? '')) throw new Error('Set WG_HOST to a public IP or DNS name.');
const match = subnet.match(/^(\d+)\.(\d+)\.(\d+)\.0\/24$/);
if (!match || match.slice(1).some(n => Number(n) > 255) || !/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(subnet)) {
  throw new Error('WG_DEFAULT_ADDRESS must be a private IPv4 /24 template, e.g. 10.0.8.x');
}
if (subnet === '172.30.66.0/24') throw new Error('WG_DEFAULT_ADDRESS overlaps the Docker backend');
const state = { port, configPort, subnet };
fs.mkdirSync('.runtime', { recursive: true, mode: 0o700 });
if (fs.existsSync('.runtime/wg-state.json')) {
  const before = JSON.parse(fs.readFileSync('.runtime/wg-state.json'));
  if (before.subnet !== subnet) throw new Error('WG_DEFAULT_ADDRESS differs from existing data. Restore its value; changing a populated v14 subnet requires migrating peers.');
}
if (process.argv[2] === 'write') fs.writeFileSync('.runtime/wg-state.json', JSON.stringify(state) + '\n', { mode: 0o600 });
console.log(`WireGuard: VPS UDP/${configPort} -> container UDP/${port}; subnet ${subnet}; panel ${uiPort}`);
