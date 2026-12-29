// Holt MediaPipe, die Pose-Modelle von Google und die Schriften nach vendor/. Aufruf: npm run setup
// Die Modelle werden als Base64 in JSON verpackt, weil Artifact-Hosting .task-Dateien nicht direkt ausliefert.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync, copyFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const VERSION = '1.4.0', FONTS = '5.3.1';
const MODELS = {
  full: '5134a3aad27a58b93da0088d431f366da362b44e3ccfbe3462b3827a839011b1',
  lite: '59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a',
};
const vendor = new URL('../vendor/', import.meta.url).pathname;
mkdirSync(vendor, { recursive: true });
const tmp = mkdtempSync(join(tmpdir(), 'mp-'));
/** Lädt ein npm-Paket, ohne es auszuführen, und liefert den Ordner mit seinem Inhalt. */
function unpack(name, version) {
  const file = `${name.replace('@', '').replace('/', '-')}-${version}.tgz`, dir = join(tmp, file.replace('.tgz', ''));
  execFileSync('npm', ['pack', `${name}@${version}`, '--silent'], { cwd: tmp });
  mkdirSync(dir);
  execFileSync('tar', ['xzf', join(tmp, file), '-C', dir]);
  return join(dir, 'package');
}
const pkg = unpack('@mediapipe/tasks-vision', VERSION);
copyFileSync(join(pkg, 'LICENSE'), join(vendor, 'LICENSE-mediapipe.txt'));
for (const [font, weights] of [['grenze', [600, 800]], ['alegreya-sans', [500, 700, 800]]]) {
  const dir = unpack(`@fontsource/${font}`, FONTS);
  for (const w of weights) copyFileSync(join(dir, 'files', `${font}-latin-${w}-normal.woff2`), join(vendor, `${font}-${w}.woff2`));
  copyFileSync(join(dir, 'LICENSE'), join(vendor, `LICENSE-${font}.txt`));
}
writeFileSync(join(vendor, 'vision_bundle.js'), readFileSync(join(pkg, 'vision_bundle.mjs'), 'utf8').replace(/^\/\/# sourceMappingURL.*$/m, ''));
for (const f of ['vision_wasm_internal.js', 'vision_wasm_internal.wasm']) copyFileSync(join(pkg, 'wasm', f), join(vendor, f));
for (const [name, sha] of Object.entries(MODELS)) {
  const url = `https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_${name}/float16/1/pose_landmarker_${name}.task`;
  const bytes = process.env.MODEL_DIR ? readFileSync(join(process.env.MODEL_DIR, `${name}.task`)) : Buffer.from(await (await fetch(url)).arrayBuffer());
  const got = createHash('sha256').update(bytes).digest('hex');
  if (got !== sha) throw new Error(`Prüfsumme von ${name} stimmt nicht: ${got}`);
  writeFileSync(join(vendor, `pose_${name}.json`), JSON.stringify({ model: name, base64: bytes.toString('base64') }));
}
console.log('vendor/ ist bereit');
