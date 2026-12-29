import test from 'node:test';
import assert from 'node:assert/strict';
import { HoldTracker, breath } from '../core/hold.js';
import { stretchPose, poseAt } from '../core/demo.js';

/** Spielt Abschnitte ab: [Sekunden, Tiefe am Ende, Seite, Zusatz]. */
function play(id, plan, { fps = 30, noise = 0 } = {}) {
  const tr = new HoldTracker(id), events = [], log = [];
  let t = 0, depth = 0, seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647 - 0.5) * 2 * noise;
  for (const [secs, to, side = 'links', { sway = 0, gone = false } = {}] of plan) {
    const from = depth, n = Math.round(secs * fps);
    for (let i = 1; i <= n; i++) {
      depth = from + (to - from) * i / n;
      const r = tr.update(t, gone ? null : stretchPose(id, depth + sway * Math.sin(i / fps * 7), side, { noise: rnd }), 9 / 16);
      events.push(...r.events); log.push(r); t += 1000 / fps;
    }
  }
  return { tr, events, log };
}
const both = [[1, 0], [1.5, 0.8], [22, 0.8], [1.5, 0], [1, 0, 'rechts'], [1.5, 0.8, 'rechts'], [22, 0.8, 'rechts']];

for (const id of ['sidebend', 'lunge']) {
  test(`${id}: beide Seiten werden erkannt, auch mit Zittern und wenig Bildern`, () => {
    for (const fps of [8, 15, 30, 60]) {
      const { tr } = play(id, both, { fps, noise: 0.004 });
      assert.equal(tr.state, 'done', `${fps} Bilder/s: ${tr.sides.length} Seiten, ${tr.held}`);
      assert.deepEqual(tr.sides.map(s => s.side), ['links', 'rechts']);
      assert.ok(tr.sides.every(s => s.calm > 0.9));
    }
  });
  test(`${id}: Aufrechtstehen füllt den Kreis nicht`, () => {
    assert.equal(play(id, [[30, 0]], { noise: 0.004 }).tr.held, 0);
  });
  test(`${id}: beim Wackeln wartet der Kreis und springt nicht zurück`, () => {
    const { tr, log } = play(id, [[1.5, 0.7], [8, 0.7], [5, 0.7, 'links', { sway: 0.35 }], [3, 0.7]]);
    const at = s => log[Math.round(s * 30)].held;
    assert.ok(at(9) > 6000); assert.ok(at(14) - at(9.6) < 1500, `${at(14) - at(9.6)}`);
    assert.ok(tr.held > at(14)); assert.ok(tr.current().calm < 0.85);
    assert.ok(log.every((r, i) => !i || r.held >= log[i - 1].held));
  });
  test(`${id}: verlassene Position und fehlende Sicht halten die Zeit nur an`, () => {
    const { tr, events } = play(id, [[1.5, 0.8], [6, 0.8], [1, 0], [3, 0], [3, 0, 'links', { gone: true }], [1, 0.8], [6, 0.8]]);
    assert.equal(tr.sides.length, 0); assert.ok(tr.held > 9500 && tr.held < 12500, String(tr.held));
    assert.equal(events.filter(e => e.type === 'hold').length, 2);
  });
  test(`${id}: mehr Tiefe bringt nicht mehr Zeit`, () => {
    const held = d => play(id, [[1, d], [10, d]]).tr.held;
    assert.ok(Math.abs(held(0.7) - held(1)) < 300);
  });
}
test('Seitbeuge: dieselbe Seite zählt nicht zweimal', () => {
  const { tr, log } = play('sidebend', [[1, 0.8], [22, 0.8], [1, 0], [1, 0.8], [25, 0.8]]);
  assert.equal(tr.sides.length, 1); assert.equal(log.at(-1).problem, 'sameSide');
});
test('Hüftbeuger: Weiterhalten zählt nicht als zweite Seite', () => {
  assert.equal(play('lunge', [[1, 0.8], [50, 0.8]]).tr.sides.length, 1);
});
test('Hüftbeuger: vertauschte Beine in einzelnen Bildern stören nicht', () => {
  const tr = new HoldTracker('lunge');
  for (let i = 0; i < 300; i++) tr.update(i * 33, stretchPose('lunge', 0.8, i % 7 ? 'links' : 'rechts'), 9 / 16);
  assert.ok(tr.held > 8500, String(tr.held));
});
test('Dehnen: Kniebeugen und die falsche Übung füllen den Kreis nicht', () => {
  for (const id of ['sidebend', 'lunge']) {
    const tr = new HoldTracker(id), other = id === 'lunge' ? 'sidebend' : 'lunge';
    for (let i = 0; i < 300; i++) tr.update(i * 33, poseAt('squat', 90), 9 / 16);
    for (let i = 300; i < 600; i++) tr.update(i * 33, stretchPose(other, 0.8, 'links'), 9 / 16);
    assert.equal(tr.held, 0, id);
  }
});
test('Atem: 4 Sekunden ein, 6 Sekunden aus', () => {
  assert.ok(breath(3900).inhale); assert.ok(!breath(4100).inhale); assert.ok(breath(4000).full > 0.99); assert.ok(breath(9999).full < 0.01);
});
