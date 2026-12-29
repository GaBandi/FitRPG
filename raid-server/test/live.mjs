// Fünf Spieler gegen einen laufenden Server: `npm run dev`, dann `node test/live.mjs [ws://…]`. Dauert gut 25 Sekunden.
import assert from 'node:assert/strict';

const base = process.argv[2] ?? 'ws://127.0.0.1:8787';
const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const code = Array.from({ length: 5 }, () => letters[Math.floor(Math.random() * letters.length)]).join('');
const wait = ms => new Promise(r => setTimeout(r, ms));

function connect(nr, extra = '') {
  const c = { state: null, hits: 0 };
  c.ws = new WebSocket(`${base}/raid/${code}?id=${String(nr).repeat(20)}&name=Bot${nr}${extra}`);
  c.ws.onmessage = e => { if (e.data !== 'pong') { c.state = JSON.parse(e.data); if (c.state.hit) c.hits++; } };
  c.closed = new Promise(r => { c.ws.onclose = e => r(e.code); });
  c.send = m => c.ws.send(JSON.stringify(m));
  return c;
}
async function until(what, ok, ms = 5000) {
  for (const end = Date.now() + ms; Date.now() < end; await wait(20)) if (ok()) return;
  assert.fail(`Zu langsam: ${what}`);
}

assert.equal(await connect(9).closed, 4004, 'unbekannter Code');
const bots = [connect(1, '&neu=5')];
await until('Raid angelegt', () => bots[0].state);
for (const nr of [2, 3, 4, 5]) bots.push(connect(nr));
await until('alle da', () => bots.every(b => b.state?.players.length === 5));
assert.equal(await connect(6).closed, 4003, 'der Sechste kommt nicht rein');
bots.forEach(b => b.send({ t: 'ready', on: true }));
await until('Start', () => bots.every(b => b.state.phase === 'fight'));
const clocks = bots.map(b => b.state.clock);
console.log('Start in', -clocks[0], 'ms, Unterschied', Math.max(...clocks) - Math.min(...clocks), 'ms');
await wait(-Math.min(...clocks) + 200);

// Einer verliert mitten im Kampf die Verbindung und meldet einen Treffer doppelt.
bots[1].send({ t: 'hit', n: 1, damage: 30, grade: 80 });
await until('erster Treffer', () => bots.every(b => b.state.life === 1770));
bots[1].ws.close();
await until('Bot2 weg', () => bots[0].state.players[1].online === false);
bots[1] = connect(2);
await until('Bot2 zurück', () => bots[1].state);
assert.equal(bots[1].state.ack, 1);
bots[1].send({ t: 'hit', n: 1, damage: 30, grade: 80 });

const t0 = performance.now();
bots[0].send({ t: 'hit', n: 1, damage: 50, grade: 90 });
await until('Treffer bei allen', () => bots.every(b => b.state.life === 1720));
console.log('Treffer bei allen nach', Math.round(performance.now() - t0), 'ms');
for (let n = 2; bots[0].state.phase === 'fight' && n < 40; n++) {
  bots.forEach(b => b.send({ t: 'hit', n, damage: 40, grade: 85 }));
  await wait(60);
}
await until('Sieg', () => bots.every(b => b.state.phase === 'won' && b.state.life === 0));
const sum = bots[0].state.players.reduce((s, p) => s + p.damage, 0);
assert.equal(Math.round(sum), 1800);
bots[3].send({ t: 'again' });
await until('neue Lobby', () => bots.every(b => b.state.phase === 'lobby' && b.state.life === 1800));
bots.forEach(b => b.ws.close());
console.log('Alles in Ordnung');
