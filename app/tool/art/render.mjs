// Zeichnet alle Bilder nach assets/art/. Aufruf: node tool/art/render.mjs [Name …]
// Braucht Playwright mit Chromium und Pillow für WebP.
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { sprites } from './sprites.mjs';
import { map, gym, W, H } from './scenes.mjs';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT ?? 'playwright');
const out = fileURLToPath(new URL('../../assets/art/', import.meta.url)), tmp = mkdtempSync(`${tmpdir()}/art-`);
mkdirSync(out, { recursive: true });
const defs = `<defs><filter id="blur" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="14"/></filter><filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="7"/></filter><filter id="fog" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="24"/></filter></defs>`;
const jobs = [['map_eschental', W, H, map(), 1.2], ['scene_gym', 1000, 400, gym(), 1.2], ...Object.entries(sprites).map(([n, s]) => [n, 200, 200, s, 1.28])]
  .filter(j => process.argv.length < 3 || process.argv.includes(j[0]));
const browser = await chromium.launch();
await Promise.all(jobs.map(async ([name, w, h, body, scale]) => {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  // Etwas Luft, damit dicke Konturen nicht abgeschnitten werden.
  const m = w === 200 ? 6 : 0;
  await page.setContent(`<style>body{margin:0}svg{display:block}</style><svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${-m} ${-m} ${w + 2 * m} ${h + 2 * m}">${defs}${body}</svg>`);
  await page.screenshot({ path: `${tmp}/${name}.png`, omitBackground: true });
  await page.close();
}));
await browser.close();
writeFileSync(`${tmp}/webp.py`, 'import sys\nfrom PIL import Image\nfrom pathlib import Path\nfor p in Path(sys.argv[1]).glob("*.png"): Image.open(p).save(Path(sys.argv[2])/(p.stem+".webp"), quality=86, method=6)\n');
execFileSync('python3', [`${tmp}/webp.py`, tmp, out]);
console.log(`${jobs.length} Bilder in ${out}`);
