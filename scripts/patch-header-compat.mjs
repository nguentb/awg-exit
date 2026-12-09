// wg-easy 15.5.0 rejects the protocol's compatibility header values (1..4).
// Preserve the existing custom-header validation and allow only each field's
// own fixed compatibility value. Do not permit overlapping low-value ranges.
import fs from 'node:fs';
import path from 'node:path';
const root = process.argv[2];
if (!root) throw new Error('Usage: node patch-header-compat.mjs UPSTREAM_DIRECTORY');
const file = path.join(root, 'src/server/database/repositories/interface/types.ts');
let source = fs.readFileSync(file, 'utf8');
for (let n = 1; n <= 4; n++) {
  const original = `h${n}: HSchema,`;
  const replacement = `h${n}: HSchema.or(z.literal('${n}')),`;
  if (source.includes(replacement)) continue;
  if (!source.includes(original)) throw new Error(`Unexpected upstream schema for H${n}`);
  source = source.replace(original, replacement);
}
fs.writeFileSync(file, source);
console.log('Header validation: compatibility H1=1, H2=2, H3=3, H4=4 enabled');
