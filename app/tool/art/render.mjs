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
const defs = `<defs><filter id="blur" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="14"/></filter><filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="7"/></filter><filter id="fog" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="24"/></filter>
<filter id="forge" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB"><feComponentTransfer in="SourceAlpha" result="body"><feFuncA type="linear" slope="8" intercept="-6.5"/></feComponentTransfer>
<feOffset in="body" dx="-3.5" dy="-3" result="a"/><feComposite in="body" in2="a" operator="out" result="right"/><feFlood flood-color="#ff7a3c" flood-opacity=".9"/><feComposite in2="right" operator="in" result="ember"/>
<feOffset in="body" dx="3" dy="3" result="b"/><feComposite in="body" in2="b" operator="out" result="left"/><feFlood flood-color="#dfe5f0" flood-opacity=".34"/><feComposite in2="left" operator="in" result="cool"/>
<feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="cool"/><feMergeNode in="ember"/></feMerge></filter></defs>`;

/** Gibt jeder gefüllten Form mit Kontur einen Verlauf: oben Licht, unten Schatten. */
function forge(svg) {
  const used = new Map();
  const mix = (hex, to, k) => '#' + [1, 3, 5].map((i, n) => Math.round(parseInt(hex.slice(i, i + 2), 16) * (1 - k) + to[n] * k).toString(16).padStart(2, '0')).join('');
  const body = svg.replace(/fill="(#[0-9a-f]{6})" stroke=/g, (_, col) => {
    const id = `m${col.slice(1)}`;
    used.set(id, `<linearGradient id="${id}" x1=".2" y1="0" x2=".6" y2="1"><stop stop-color="${mix(col, [255, 255, 255], .2)}"/><stop offset=".5" stop-color="${col}"/><stop offset="1" stop-color="${mix(col, [11, 12, 14], .34)}"/></linearGradient>`);
    return `fill="url(#${id})" stroke=`;
  });
  return `<defs>${[...used.values()].join('')}</defs>${body}`;
}
const jobs = [['map_eschental', W, H, map(), 1.2], ['scene_gym', 1000, 400, gym(), 1.2], ...Object.entries(sprites).map(([n, s]) => [n, 200, 200, n === 'place_unknown' ? s : `<g filter="url(#forge)">${s}</g>`, 1.28])]
  .filter(j => process.argv.length < 3 || process.argv.includes(j[0]));
const browser = await chromium.launch();
await Promise.all(jobs.map(async ([name, w, h, body, scale]) => {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  // Etwas Luft, damit dicke Konturen nicht abgeschnitten werden.
  const m = w === 200 ? 6 : 0;
  await page.setContent(`<style>body{margin:0}svg{display:block}</style><svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${-m} ${-m} ${w + 2 * m} ${h + 2 * m}">${defs}${forge(body)}</svg>`);
  await page.screenshot({ path: `${tmp}/${name}.png`, omitBackground: true });
  await page.close();
}));
await browser.close();
writeFileSync(`${tmp}/webp.py`, 'import sys\nfrom PIL import Image\nfrom pathlib import Path\nfor p in Path(sys.argv[1]).glob("*.png"): Image.open(p).save(Path(sys.argv[2])/(p.stem+".webp"), quality=86, method=6)\n');
execFileSync('python3', [`${tmp}/webp.py`, tmp, out]);
console.log(`${jobs.length} Bilder in ${out}`);
