// Minimal, reviewable subpath adaptation of the pinned upstream release.
// Nuxt handles page navigation; absolute API and download URLs need prefixing.
import fs from 'node:fs';
import path from 'node:path';
const root = process.argv[2];
if (!root) throw new Error('Usage: node patch-upstream.mjs UPSTREAM_DIRECTORY');
const edit = (name, fn) => {
  const file = path.join(root, name);
  const before = fs.readFileSync(file, 'utf8');
  const after = fn(before);
  if (before === after) throw new Error(`Patch did not apply: ${name}`);
  fs.writeFileSync(file, after);
};
edit('src/nuxt.config.ts', s => s.replace('export default defineNuxtConfig({',
  "export default defineNuxtConfig({\n  app: { baseURL: '/awg/' },"));
let count = 0;
function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, e.name);
    if (e.isDirectory()) walk(file);
    else if (/\.(ts|vue)$/.test(file)) {
      const before = fs.readFileSync(file, 'utf8');
      const after = before.replace(/(["'`])\/api(?=[/"'`])/g, '$1/awg/api')
        .replaceAll('${document.location.host}/cnf/', '${document.location.host}/awg/cnf/');
      if (after !== before) { fs.writeFileSync(file, after); count++; }
    }
  }
}
walk(path.join(root, 'src/app'));
if (count < 10) throw new Error('Unexpected upstream app structure');
edit('src/server/middleware/setup.ts', s => s
  .replace('const url = getRequestURL(event);', "const url = getRequestURL(event);\n  url.pathname = url.pathname.replace(/^\\/awg(?=\\/|$)/, '') || '/';")
  .replaceAll('`/setup/', '`/awg/setup/').replace("sendRedirect(event, '/login'", "sendRedirect(event, '/awg/login'"));
// Keep secure session cookies scoped to the panel.
edit('src/server/utils/session.ts', s => s.replaceAll('cookie: {', "cookie: {\n      path: '/awg/',"));
// OAuth is not configured by this installer; keep its generated URLs coherent.
for (const file of ['index.get.ts', 'callback.get.ts', 'link.get.ts']) {
  edit(`src/server/api/auth/[provider]/${file}`, s => s
    .replace('${host}/api/', '${host}/awg/api/')
    .replace("sendRedirect(event, '/login/2fa'", "sendRedirect(event, '/awg/login/2fa'")
    .replace("sendRedirect(event, '/me'", "sendRedirect(event, '/awg/me'")
    .replace("sendRedirect(event, '/'", "sendRedirect(event, '/awg/'"));
}
// Original image healthcheck uses wg, whereas this deployment requires awg.
edit('Dockerfile', s => s.replace('/usr/bin/wg show', '/usr/bin/awg show'));
console.log(`Patched ${count} frontend files for /awg/`);
