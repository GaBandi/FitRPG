import test from 'node:test';
import assert from 'node:assert/strict';
import { RepTracker } from '../core/tracker.js';
import { scoreRep } from '../core/scoring.js';
import { poseAt } from '../core/demo.js';

const TOP = { squat: 172, pushup: 162 };

/** Spielt Wiederholungen ab. dip: tiefster Winkel, secs: Dauer einer Wiederholung. */
function play(ex, plan, { fps = 30, noise = 0, before = 1, opt = {}, drop = () => false } = {}) {
  const tr = new RepTracker(ex), events = [];
  let t = 0, seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647 - 0.5) * 2;
  const step = (bend, o) => {
    const pose = drop(t) ? null : poseAt(ex, bend + rnd() * noise, { ...opt, ...o });
    events.push(...tr.update(t, pose, 9 / 16).events);
    t += 1000 / fps;
  };
  const wait = s => { for (let i = 0; i < s * fps; i++) step(TOP[ex]); };
  wait(before);
  for (const { dip, secs, hold = 0, rest = 0.6, top = TOP[ex], ...o } of plan) {
    const n = secs * fps;
    for (let i = 0; i <= n / 2; i++) step(top - (top - dip) * (1 - Math.cos(Math.PI * i / (n / 2))) / 2, o);
    for (let i = 0; i < hold * fps; i++) step(dip, o);
    for (let i = 0; i <= n / 2; i++) step(dip + (top - dip) * (1 - Math.cos(Math.PI * i / (n / 2))) / 2, o);
    wait(rest);
  }
  return { tr, events };
}
const times = (n, r) => Array.from({ length: n }, () => ({ ...r }));

for (const ex of ['squat', 'pushup']) {
  test(`${ex}: zählt 10 Wiederholungen trotz Zittern, auch mit wenig Bildern`, () => {
    for (const fps of [10, 15, 30, 60]) {
      const { tr } = play(ex, times(10, { dip: 80, secs: 3 }), { fps, noise: 4 });
      assert.equal(tr.reps.length, 10, `${fps} Bilder/s`);
      assert.equal(tr.shallow, 0);
    }
  });
  test(`${ex}: langsam und sauber schlägt schnell deutlich`, () => {
    const slow = play(ex, times(3, { dip: 80, secs: 6 })).tr.reps[0];
    const fast = play(ex, times(3, { dip: 80, secs: 1.2 })).tr.reps[0];
    assert.ok(slow.note >= 90, `langsam ${slow.note}`);
    assert.ok(slow.note - fast.note >= 25, `${slow.note} gegen ${fast.note}`);
    assert.ok(slow.damage > 5 * fast.damage, `${slow.damage} gegen ${fast.damage}`);
  });
  test(`${ex}: gemessene Dauer stimmt auf 15 %`, () => {
    for (const secs of [2, 4, 6]) {
      const r = play(ex, [{ dip: 80, secs }]).tr.reps[0], d = r.down + r.hold + r.up;
      assert.ok(Math.abs(d - secs) < secs * 0.15 + 0.1, `${secs} s, gemessen ${d}`);
    }
  });
  test(`${ex}: zu flach ist kein Treffer und bricht die Kombo`, () => {
    const { tr, events } = play(ex, [...times(2, { dip: 80, secs: 5 }), { dip: 130, secs: 3 }]);
    assert.equal(tr.reps.length, 2); assert.equal(tr.shallow, 1); assert.equal(tr.combo, 0);
    assert.ok(events.some(e => e.type === 'shallow'));
  });
  test(`${ex}: Stillstehen und Zittern zählen nicht`, () => {
    const { tr } = play(ex, [], { before: 30, noise: 6 });
    assert.equal(tr.reps.length + tr.shallow, 0);
  });
  test(`${ex}: kurzer Aussetzer schadet nicht, langer wird nicht gewertet`, () => {
    const short = play(ex, [{ dip: 80, secs: 5 }], { drop: t => t > 2500 && t < 2900 }).tr;
    assert.equal(short.reps.length, 1);
    const long = play(ex, [{ dip: 80, secs: 5 }], { drop: t => t > 3000 && t < 4500 }).tr;
    assert.equal(long.reps.length, 0); assert.equal(long.aborted, 1); assert.equal(long.shallow, 0);
  });
}

test('Liegestütz: ohne volle Streckung wird gezählt, kostet aber Umfang', () => {
  const { tr } = play('pushup', [{ dip: 75, secs: 2, rest: 0 }, ...times(4, { dip: 75, secs: 2, top: 130, rest: 0 }), { dip: 75, secs: 2 }]);
  assert.ok(tr.reps.length >= 5, String(tr.reps.length));
});
test('Liegestütz: durchhängende Hüfte senkt die Haltung', () => {
  const clean = play('pushup', [{ dip: 80, secs: 4 }]).tr.reps[0];
  const bad = play('pushup', [{ dip: 80, secs: 4 }], { opt: { hipBend: -30 } }).tr.reps[0];
  assert.ok(clean.posture > 0.9); assert.ok(bad.posture < 0.5, String(bad.posture));
});
test('Kniebeuge: starkes Vorbeugen senkt die Haltung', () => {
  const bad = play('squat', [{ dip: 80, secs: 4, lean: 70 }]).tr.reps[0];
  assert.ok(bad.posture < 0.5, String(bad.posture));
});
test('Kniebeuge: zählt und misst auch ohne Füße im Bild', () => {
  const run = hideFeet => {
    const tr = new RepTracker('squat');
    for (let i = 0; i < 700; i++) {
      const phase = Math.max(0, i - 30) % 160, bend = 172 - 90 * (1 - Math.cos(2 * Math.PI * Math.min(phase, 130) / 130)) / 2;
      const pose = poseAt('squat', bend);
      if (hideFeet) for (const k of [27, 28]) pose.lm[k] = { x: 0.1, y: 1.2, z: 0, visibility: 0.1 };
      tr.update(i * 33, pose, 9 / 16);
    }
    return tr.reps;
  };
  const whole = run(false), close = run(true);
  assert.equal(whole.length, 4); assert.equal(close.length, 4);
  assert.ok(Math.abs(whole[1].note - close[1].note) <= 8, `${whole[1].note} gegen ${close[1].note}`);
});
test('Kniebeuge zählt nicht im Liegestütz und umgekehrt', () => {
  const tr = new RepTracker('pushup');
  for (let i = 0; i < 300; i++) tr.update(i * 33, poseAt('squat', 172 - 90 * Math.abs(Math.sin(i / 30))), 9 / 16);
  assert.equal(tr.reps.length, 0);
});
test('Note folgt dem Rechenbeispiel im Konzept', () => {
  const ex = (secs, depth, post) => scoreRep({ depth, down: secs / 2, up: secs / 2, hold: 0, posture: { score: post, hint: '' } });
  const slow = ex(6, 1, 0.9), mid = ex(3, 0.9, 0.9), fast = ex(1.2, 0.7, 0.7);
  assert.equal(slow.note, 98); assert.equal(mid.note, 76); assert.equal(fast.note, 47);
  assert.ok(Math.abs(slow.damage - 23.4) < 0.2); assert.ok(Math.abs(mid.damage - 9.1) < 0.1); assert.ok(Math.abs(fast.damage - 2.3) < 0.1);
});
test('Unten liegen bleiben bringt nichts', () => {
  const r = scoreRep({ depth: 1, down: 0.5, up: 0.5, hold: 20, posture: null });
  assert.equal(r.seconds, 2);
});
test('Frontale Kamera: Haltung fehlt, Note wird nicht bestraft', () => {
  assert.equal(scoreRep({ depth: 1, down: 3, up: 3, hold: 0, posture: null }).note, 100);
});
const pushups = (change, { aspect = 9 / 16, n = 700 } = {}) => {
  const tr = new RepTracker('pushup');
  for (let i = 0; i < n; i++) {
    const phase = Math.max(0, i - 30) % 160, bend = 165 - 85 * (1 - Math.cos(2 * Math.PI * Math.min(phase, 130) / 130)) / 2;
    const pose = poseAt('pushup', bend, { aspect });
    change?.(pose, i); tr.update(i * 33, pose, aspect);
  }
  return tr;
};
test('Liegestütz: zählt ohne Hüfte und Beine im Bild, dann ohne Haltung', () => {
  const tr = pushups(p => { for (const k of [23, 24, 25, 26, 27, 28]) { p.lm[k].x = -0.3; p.lm[k].visibility = 0.2; } });
  assert.equal(tr.reps.length, 4); assert.equal(tr.reps[1].posture, null);
});
test('Liegestütz: Hände knapp außerhalb des Bilds stören nicht, weit außerhalb schon', () => {
  const shift = to => p => { const d = to - p.lm[15].x; for (const l of p.lm) l.x += d; };
  assert.equal(pushups(shift(1.1)).reps.length, 4);
  const far = pushups(shift(1.4)); assert.equal(far.reps.length, 0); assert.equal(far.shallow, 0);
});
test('Liegestütz frontal: springende Ellbogen unten ergeben keine zusätzliche Zählung', () => {
  const front = (p, i) => {
    const low = p.world[15].y - p.world[11].y < 0.42;
    for (const [l, r] of [[11, 12], [13, 14], [15, 16], [23, 24], [25, 26], [27, 28]]) {
      const a = p.world, { x, y } = a[l], w = { 11: 0.18, 13: 0.3, 15: 0.25, 23: 0.12, 25: 0.1, 27: 0.1 }[l];
      const jump = l === 13 && low ? (i % 12 < 6 ? 0.1 : 0) : 0;
      a[l] = { x: w + jump, y, z: -x }; a[r] = { x: -w - jump, y, z: -x };
    }
  };
  const tr = pushups(front); assert.equal(tr.reps.length, 4); assert.equal(tr.shallow, 0);
});
