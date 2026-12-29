// Schreibt alle Klänge als WAV-Dateien: npm run tones -- <Ordner>
import fs from 'node:fs';
import path from 'node:path';
import { SETS, CUE_NAMES, renderCue, wav } from '../core/tones.js';
const dir = process.argv[2] ?? 'toene';
for (const set of Object.keys(SETS)) {
  fs.mkdirSync(path.join(dir, set), { recursive: true });
  for (const cue of CUE_NAMES) fs.writeFileSync(path.join(dir, set, cue + '.wav'), wav(renderCue(set, cue)));
}
