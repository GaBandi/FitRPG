import { DurableObject } from 'cloudflare:workers';
import { Room, LIFE } from './room.js';

const CODE = /^\/raid\/([A-HJ-NP-Z2-9]{5})$/, ID = /^[a-z0-9]{16,40}$/;
/** Eigene Schließgründe, der Client versucht es danach nicht noch einmal. */
const UNKNOWN = 4004, FULL = 4003, REPLACED = 4001;

// Fremde Webseiten sollen den Server nicht benutzen. Apps schicken keine Herkunft.
const allowed = origin => !origin || origin === 'https://gabandi.github.io' || /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);

export default {
  async fetch(request, env) {
    const code = CODE.exec(new URL(request.url).pathname)?.[1];
    if (!code) return new Response('FitRPG Raid-Server läuft.');
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('Nur WebSocket', { status: 426 });
    if (!allowed(request.headers.get('Origin'))) return new Response('Nicht erlaubt', { status: 403 });
    return env.RAIDS.get(env.RAIDS.idFromName(code)).fetch(request);
  },
};

/** Ein Raid. Schläft zwischen den Nachrichten, deshalb liegt der Stand im Speicher des Objekts. */
export class Raid extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
    ctx.blockConcurrencyWhile(async () => {
      const data = await ctx.storage.get('room');
      this.room = data ? new Room(data) : null;
    });
  }

  async fetch(request) {
    const url = new URL(request.url), [client, server] = Object.values(new WebSocketPair());
    const id = url.searchParams.get('id') ?? '', stars = Number(url.searchParams.get('neu'));
    this.ctx.acceptWebSocket(server);
    const answer = new Response(null, { status: 101, webSocket: client });
    if (!ID.test(id)) { server.close(1008, 'Kennung fehlt'); return answer; }

    const now = Date.now();
    if (this.room && now >= this.room.data.closesAt) this.room = null;
    if (!this.room && LIFE[stars]) this.room = Room.create(CODE.exec(url.pathname)[1], stars, now);
    if (!this.room) { server.close(UNKNOWN, 'Raid unbekannt'); return answer; }
    if (this.room.join(id, url.searchParams.get('name'))) { server.close(FULL, 'Raid voll'); return answer; }

    for (const ws of this.ctx.getWebSockets()) {
      if (ws !== server && ws.deserializeAttachment()?.id === id) {
        ws.serializeAttachment(null);
        ws.close(REPLACED, 'Woanders geöffnet');
      }
    }
    server.serializeAttachment({ id });
    await this.#changed();
    return answer;
  }

  async webSocketMessage(ws, message) {
    const id = ws.deserializeAttachment()?.id;
    if (!id || !this.room || typeof message !== 'string' || message.length > 300) return;
    let m;
    try { m = JSON.parse(message); } catch { return; }
    const room = this.room, now = Date.now();
    let hit;
    room.tick(now);
    switch (m?.t) {
      case 'ready': room.ready(id, m.on, now); break;
      case 'again': room.again(); break;
      case 'hit': {
        const damage = room.hit(id, m, now);
        if (damage) hit = { nr: room.player(id).nr, damage };
        break;
      }
      default: return;
    }
    await this.#changed(hit);
  }

  async webSocketClose(ws) { await this.#gone(ws); }
  async webSocketError(ws) { await this.#gone(ws); }

  async #gone(ws) {
    const id = ws.deserializeAttachment()?.id;
    ws.serializeAttachment(null);
    if (!id || !this.room) return;
    this.room.leave(id, Date.now());
    await this.#changed();
  }

  async alarm() {
    if (!this.room) return;
    const now = Date.now();
    this.room.tick(now);
    if (this.room.data.phase !== 'fight' && now >= this.room.data.closesAt) {
      this.room = null;
      for (const ws of this.ctx.getWebSockets()) ws.close(UNKNOWN, 'Raid vorbei');
      await this.ctx.storage.deleteAll();
      return;
    }
    await this.#changed();
  }

  /** Speichert den Stand und schickt ihn an alle. */
  async #changed(hit) {
    const room = this.room, now = Date.now();
    this.ctx.storage.put('room', room.data);
    this.ctx.storage.setAlarm(Math.max(room.wakeAt, now + 100));
    for (const ws of this.ctx.getWebSockets()) {
      const id = ws.deserializeAttachment()?.id;
      if (!id) continue;
      try { ws.send(JSON.stringify(room.view(id, now, hit))); } catch { /* schon weg, webSocketClose räumt auf */ }
    }
  }
}
