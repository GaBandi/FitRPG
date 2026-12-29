import test from 'node:test';
import assert from 'node:assert/strict';
import { callout } from '../draw.js';
const at = (now, repStart, ...ps) => callout({ now, repStart, trace: ps.map((p, i) => ({ t: now - (ps.length - 1 - i) * 100, p })) });
test('Ansage: runter bis zur vollen Tiefe, dann hoch', () => {
  assert.equal(at(1000, null, 0), 'Runter');
  assert.equal(at(1000, 500, 0.2, 0.5), 'Runter');
  assert.equal(at(1000, 500, 0.5, 1.02), 'Hoch!');
  assert.equal(at(1000, 500, 1.02, 0.95), 'Hoch!');
  assert.equal(at(1000, 500, 0.7, 0.5), 'Hoch!');
  assert.equal(at(4000, 500, 0.6, 0.62), 'Hoch!');
  assert.equal(at(1000, null, null), '');
});
