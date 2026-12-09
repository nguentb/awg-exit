import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../site');
const missing = new Set();
for (const name of ['index.html', 'assets/script.js', 'assets/style.css']) {
  if (!fs.existsSync(path.join(root, name))) missing.add(name);
}
function scan(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, e.name);
    if (e.isDirectory()) scan(file);
    else if (/\.(html|js|css)$/.test(file)) {
      const s = fs.readFileSync(file, 'utf8');
      for (const m of s.matchAll(/(?:["'`(])((?:\/assets\/|\/(?:favicon[^/"'` )]*|apple-touch-icon\.png|site\.webmanifest))[^"'` )]*)/g)) {
        const resource = m[1].split(/[?#]/)[0].slice(1);
        if (!fs.existsSync(path.join(root, resource))) missing.add(resource);
      }
    }
  }
}
scan(root);
if (missing.size) {
  console.error('Website export is incomplete. Add the original files under site/:\n' + [...missing].sort().join('\n'));
  process.exit(1);
}
console.log('Website local asset references OK');
