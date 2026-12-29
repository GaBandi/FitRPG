// Holt MediaPipe und die Pose-Modelle von Google nach vendor/. Aufruf: npm run setup
// Die Modelle werden als Base64 in JSON verpackt, weil Artifact-Hosting .task-Dateien nicht direkt ausliefert.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync, copyFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const VERSION = '1.4.0';
const MODELS = {
  full: '5134a3aad27a58b93da0088d431f366da362b44e3ccfbe3462b3827a839011b1',
  lite: '59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a',
};
const vendor = new URL('../vendor/', import.meta.url).pathname;
mkdirSync(vendor, { recursive: true });
const tmp = mkdtempSync(join(tmpdir(), 'mp-'));
execFileSync('npm', ['pack', `@mediapipe/tasks-vision@${VERSION}`, '--silent'], { cwd: tmp });
execFileSync('tar', ['xzf', `mediapipe-tasks-vision-${VERSION}.tgz`], { cwd: tmp });
const pkg = join(tmp, 'package');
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
