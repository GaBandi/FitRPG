import test from 'node:test';
import assert from 'node:assert/strict';
import { RATE, SETS, CUE_NAMES, renderCue, wav } from '../core/tones.js';

/** Grundton in einem Abschnitt, geschätzt durch Vergleich weniger Tonhöhen. */
function pitch(x, from, to, options) {
  const power = hz => { let a = 0, b = 0; for (let i = from * RATE | 0; i < to * RATE; i++) { a += x[i] * Math.cos(2 * Math.PI * hz * i / RATE); b += x[i] * Math.sin(2 * Math.PI * hz * i / RATE); } return a * a + b * b; };
  return options.reduce((best, hz) => (power(hz) > power(best) ? hz : best));
}
test('Klänge sind sauber: kurz, nie übersteuert, ohne Knacken an den Enden', () => {
  for (const set of Object.keys(SETS)) for (const cue of CUE_NAMES) {
    const x = renderCue(set, cue), peak = x.reduce((a, v) => Math.max(a, Math.abs(v)), 0);
    assert.ok(peak > 0.2 && peak <= 0.61, `${set} ${cue} ${peak}`);
    assert.ok(x.length / RATE < 2); assert.ok(Math.abs(x[0]) < 0.01 && Math.abs(x.at(-1)) < 0.01); // Tempoansagen im Kampf beginnen erst nach 0,55 s
  }
});
test('Runter fällt und Hoch steigt in jeder Klangfarbe', () => {
  for (const set of Object.keys(SETS)) for (const [cue, order] of [['down', [440, 262]], ['up', [262, 440]]]) {
    const x = renderCue(set, cue);
    assert.equal(pitch(x, 0.05, 0.12, [262, 440]), order[0], `${set} ${cue}`);
    assert.equal(pitch(x, 0.35, 0.55, [262, 440]), order[1], `${set} ${cue}`);
  }
});
test('WAV-Datei hat Kopf und richtige Länge', () => {
  const x = renderCue('harfe', 'soon'), f = wav(x);
  assert.equal(String.fromCharCode(...f.slice(0, 4)), 'RIFF'); assert.equal(f.length, 44 + x.length * 2);
});
