import test from 'node:test';
import assert from 'node:assert/strict';
import { poseAt } from '../core/demo.js';
import { imageTurn, missingTurn, correctedTurn } from '../view.js';

/** Dreht die Körperpunkte so, wie drawUpright das Bild dreht. */
const rotate = (lm, deg) => lm.map(p => ({ ...p, ...{ 0: { x: p.x, y: p.y }, 90: { x: 1 - p.y, y: p.x }, 180: { x: 1 - p.x, y: 1 - p.y }, 270: { x: p.y, y: 1 - p.x } }[deg] }));

test('Arme verraten die Bildlage in jeder Richtung, für Front- und Rückkamera', () => {
  const upright = poseAt('pushup', 165, { aspect: 4 / 3 }).lm;
  assert.equal(missingTurn(upright, 4 / 3), 0);
  for (const mirror of [true, false]) for (const right of [90, 270]) {
    const raw = rotate(upright, (360 - imageTurn(right, mirror)) % 360); // so kommt es bei gesperrter Drehung an
    assert.equal(correctedTurn(0, mirror, missingTurn(raw, 3 / 4)), right);
    const wrong = right === 90 ? 270 : 90, seen = rotate(raw, imageTurn(wrong, mirror));
    assert.equal(correctedTurn(wrong, mirror, missingTurn(seen, 4 / 3)), right);
  }
});
test('Gebeugte oder verdeckte Arme lösen keine Drehung aus', () => {
  assert.equal(missingTurn(poseAt('pushup', 95).lm, 9 / 16), null);
  assert.equal(missingTurn(poseAt('pushup', 165, { visibility: 0.3 }).lm, 9 / 16), null);
});
