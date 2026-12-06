// Checks the pages before they go live (run by deploy/deploy.sh and on every push by GitHub Actions):
//  - every inline script parses
//  - nothing is loaded from anywhere else (no script src, stylesheets, or other remote URLs)
//  - the Content-Security-Policy that keeps it that way is still in place
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
let failed = false;
const fail = (file, msg) => { console.error(`✗ ${file}: ${msg}`); failed = true; };

for (const file of ['index.html', 'paint.html', 'stickers.html', 'icecream.html', 'shop.html']) {
  const html = readFileSync(root + file, 'utf8');
  if (!html.includes('http-equiv="Content-Security-Policy"')) fail(file, 'Content-Security-Policy meta tag is missing');
  if (/<script[^>]+src=/i.test(html)) fail(file, 'loads a script from a file or another site');
  if (/<link[^>]+rel=["']?stylesheet/i.test(html)) fail(file, 'loads a stylesheet');
  const remote = [...html.matchAll(/https?:\/\/[^\s"'`)]+/g)].map(m => m[0]).filter(u => !u.startsWith('http://www.w3.org/'));
  if (remote.length) fail(file, 'mentions other sites: ' + [...new Set(remote)].join(', '));
  const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
  if (!scripts.length) fail(file, 'no inline script found');
  scripts.forEach((code, i) => { try { new Function(code); } catch (e) { fail(file, `script ${i + 1} doesn't parse: ${e.message}`); } });
  if (!failed) console.log(`✓ ${file}`);
}
process.exit(failed ? 1 : 0);
