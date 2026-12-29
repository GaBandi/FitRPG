import test from 'node:test';
import assert from 'node:assert/strict';
import { Pacer, targetDepth } from '../core/pacer.js';

/** Spielt in 20-ms-Schritten. Eine Wiederholung ab `start` wird wie in echt erst bei 20 % Tiefe erkannt. */
function player() {
  const pacer = new Pacer(), cues = []; let ms = 0;
  return { pacer, cues, play(until, start = null, length = 5000) {
    for (; ms < until; ms += 20) {
      const depth = start === null ? 0 : targetDepth((ms - start) * 5000 / length);
      const moving = start !== null && ms < start + length && depth > (ms < start + length / 2 ? 0.2 : 0.1);
      const cue = pacer.update(ms, { running: true, repStart: moving ? start : null, depth });
      if (cue) cues.push([ms, cue]);
    }
  } };
}
test('Takt kündigt jeden Wechsel zweimal an, bevor er kommt', () => {
  const { pacer, cues, play } = player();
  for (const [until, start, pace] of [[500, null, 'ready'], [1500, null, 'soonDown'], [2500, 2000, 'down'], [4000, 2000, 'soonUp'], [5000, 2000, 'up'], [7100, 2000, 'ready']]) { play(until, start); assert.equal(pacer.pace, pace); }
  play(9000, 2000);
  assert.deepEqual(cues, [[1000, 'soon'], [1500, 'soon'], [2000, 'down'], [3500, 'soon'], [4000, 'soon'], [4500, 'up'], [7600, 'soon'], [8100, 'soon'], [8600, 'down']]);
});
test('Wer früher oder später losgeht, nimmt den Takt mit', () => {
  const a = player(); a.play(3000, 600); assert.ok(Math.abs(a.pacer.start - 600) < 5); a.play(3200, 600); assert.equal(a.pacer.pace, 'up');
  const b = player(); b.play(5000, 3000); assert.ok(Math.abs(b.pacer.start - 3000) < 5); assert.equal(b.pacer.pace, 'soonUp');
});
test('Wer früher umkehrt, hört keine Ansage mehr zum Hochgehen', () => {
  const a = player(); a.play(4600, 2000, 2500); assert.ok(!a.cues.some(c => c[1] === 'up'));
});
test('Takt wartet auf den, der nicht mitgeht, und verstummt ohne Person', () => {
  const a = player(); a.play(4700); assert.equal(a.pacer.pace, 'ready'); a.play(6600); assert.equal(a.cues.at(-1)[1], 'down');
  a.pacer.update(7000, { running: false, repStart: null, depth: 0 }); assert.equal(a.pacer.pace, null); assert.equal(a.pacer.left, 0);
});
