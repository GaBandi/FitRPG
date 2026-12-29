import test from 'node:test';
import assert from 'node:assert/strict';
import { Room, LEAD, FIGHT, GRACE, LIFE, OPEN } from '../src/room.js';

const lobby = (count, stars = 1) => {
  const room = Room.create('ABCDE', stars, 0);
  for (let i = 1; i <= count; i++) assert.equal(room.join(`p${i}`, `Spieler ${i}`), null);
  return room;
};
const fight = (count, stars) => {
  const room = lobby(count, stars);
  for (let i = 1; i <= count; i++) room.ready(`p${i}`, true, 0);
  return room;
};
const hit = (room, id, n, damage, now = LEAD) => room.hit(id, { n, damage, grade: 80 }, now);

test('startet erst, wenn mindestens zwei da und alle bereit sind', () => {
  const room = lobby(1);
  room.ready('p1', true, 0);
  assert.equal(room.data.phase, 'lobby');
  room.join('p2', 'Ben');
  assert.equal(room.data.phase, 'lobby');
  room.ready('p2', true, 500);
  assert.equal(room.data.phase, 'fight');
  assert.equal(room.data.startAt, 500 + LEAD);
});

test('wer die Lobby verlässt, hält die anderen nicht auf', () => {
  const room = lobby(3);
  room.ready('p1', true, 0);
  room.ready('p2', true, 0);
  assert.equal(room.data.phase, 'lobby');
  room.leave('p3', 0);
  assert.equal(room.data.phase, 'fight');
});

test('alle Treffer gehen auf denselben Balken, doppelte zählen einmal', () => {
  const room = fight(2);
  assert.equal(hit(room, 'p1', 1, 20, LEAD - 1), 0, 'vor dem Start zählt nichts');
  assert.equal(hit(room, 'p1', 1, 20), 20);
  assert.equal(hit(room, 'p1', 1, 20), 0);
  assert.equal(hit(room, 'p2', 1, 30), 30);
  assert.equal(room.data.life, LIFE[1] - 50);
  assert.equal(room.view('p1', LEAD).ack, 1);
});

test('unmögliche Werte werden gekappt oder abgelehnt', () => {
  const room = fight(2);
  assert.equal(hit(room, 'p1', 1, 99999), 80);
  for (const bad of [-5, NaN, Infinity, '50', undefined]) assert.equal(hit(room, 'p1', 2, bad), 0);
  assert.equal(room.hit('fremd', { n: 1, damage: 10 }, LEAD), 0);
});

test('Sieg bei null Leben, danach zählt nichts mehr', () => {
  const room = fight(2);
  let n = 0;
  while (room.data.phase === 'fight') hit(room, 'p1', ++n, 60);
  assert.equal(room.data.phase, 'won');
  assert.equal(room.data.life, 0);
  assert.equal(hit(room, 'p2', 1, 10), 0);
  room.again();
  assert.equal(room.data.phase, 'lobby');
  assert.equal(room.data.life, LIFE[1]);
  assert.ok(room.data.players.every(p => p.damage === 0 && !p.ready && p.last === 0));
});

test('nach Ablauf der Zeit ist der Raid verloren', () => {
  const room = fight(2);
  assert.equal(room.wakeAt, LEAD + FIGHT + GRACE);
  room.tick(LEAD + FIGHT + GRACE - 1);
  assert.equal(room.data.phase, 'fight');
  room.tick(LEAD + FIGHT + GRACE);
  assert.equal(room.data.phase, 'lost');
  assert.equal(room.wakeAt, OPEN);
});

test('höchstens fünf, Verschwundene machen in der Lobby Platz', () => {
  const room = lobby(5);
  assert.equal(room.join('p6', 'Zu viel'), 'full');
  room.leave('p2', 0);
  assert.equal(room.join('p6', 'Passt'), null);
  assert.equal(room.player('p6').nr, 2);
});

test('nach einem Abbruch geht es mit demselben Stand weiter', () => {
  const room = fight(2);
  hit(room, 'p1', 1, 40);
  room.leave('p1', LEAD);
  room.join('p1', 'Andi');
  assert.equal(room.player('p1').damage, 40);
  assert.equal(room.data.phase, 'fight');
});

test('Namen sind kurz und niemand sieht fremde Kennungen', () => {
  const room = Room.create('ABCDE', 3, 0);
  room.join('geheim1', '  Ein\nsehr langer Name mit viel Text ');
  room.join('geheim2', '');
  assert.equal(room.data.players[0].name, 'Ein sehr langer ');
  assert.equal(room.data.players[1].name, 'Gast');
  assert.ok(!JSON.stringify(room.view('geheim1', 0)).includes('geheim'));
});
