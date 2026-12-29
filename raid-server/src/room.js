// Regeln eines Raids ohne Netz und Uhr, damit sie sich einzeln testen lassen. Alle Zeiten sind Millisekunden.

export const MAX_PLAYERS = 5, MIN_PLAYERS = 2;
/** Leben des Bosses je Sternzahl, berechnet mit der Balancing-Simulation für 2, 3 und 5 Leute. */
export const LIFE = { 1: 650, 3: 1100, 5: 1800 };
/** Vorlauf zum Aufstellen, danach drei Runden zu 45 s mit je 60 s Pause. Gleich in raid_clock.dart. */
export const LEAD = 20_000, FIGHT = (3 * 45 + 2 * 60) * 1000;
/** Angefangene Wiederholungen und schlechtes Netz dürfen so lange nachkommen. */
export const GRACE = 10_000;
/** So lange bleibt ein Raid offen. */
export const OPEN = 24 * 3600 * 1000;

// Mehr schafft auch die beste Wiederholung nicht: 6 s, Note 100, schwächste Einstufung, volle Kombo.
const MAX_DAMAGE = 80, MAX_HITS = 150;

const cleanName = name => (String(name ?? '').replace(/[\p{C}\s]+/gu, ' ').trim().slice(0, 16) || 'Gast');

export class Room {
  constructor(data) { this.data = data; }

  static create(code, stars, now) {
    const life = LIFE[stars] ?? LIFE[1];
    return new Room({
      code, stars: LIFE[stars] ? stars : 1, life, max: life,
      phase: 'lobby', startAt: null, closesAt: now + OPEN, players: [],
    });
  }

  player(id) { return this.data.players.find(p => p.id === id); }
  get online() { return this.data.players.filter(p => p.online); }

  /** Liefert `null` oder den Grund, warum es nicht geht. */
  join(id, name) {
    const d = this.data, old = this.player(id);
    if (old) { old.online = true; old.name = cleanName(name); return null; }
    if (d.players.length >= MAX_PLAYERS) {
      // Wer in der Lobby verschwunden ist, macht Platz.
      const gone = d.phase === 'lobby' ? d.players.findIndex(p => !p.online) : -1;
      if (gone < 0) return 'full';
      d.players.splice(gone, 1);
    }
    let nr = 1;
    while (d.players.some(p => p.nr === nr)) nr++;
    d.players.push({ id, nr, name: cleanName(name), online: true, ready: false, damage: 0, reps: 0, grades: 0, last: 0 });
    return null;
  }

  leave(id, now) {
    const p = this.player(id);
    if (!p) return;
    p.online = false;
    p.ready = false;
    this.#maybeStart(now);
  }

  ready(id, on, now) {
    const p = this.player(id);
    if (!p || this.data.phase !== 'lobby') return;
    p.ready = on === true;
    this.#maybeStart(now);
  }

  #maybeStart(now) {
    const d = this.data, here = this.online;
    if (d.phase !== 'lobby' || here.length < MIN_PLAYERS || !here.every(p => p.ready)) return;
    d.phase = 'fight';
    d.startAt = now + LEAD;
  }

  /** Eine Wiederholung. Nach einem Abbruch kommen Treffer doppelt an, [n] zählt sie. */
  hit(id, { n, damage, grade }, now) {
    const d = this.data, p = this.player(id);
    if (!p || d.phase !== 'fight' || now < d.startAt) return 0;
    if (!Number.isInteger(n) || n <= p.last || p.reps >= MAX_HITS) return 0;
    if (!Number.isFinite(damage) || damage < 0) return 0;
    p.last = n;
    const dealt = Math.min(damage, MAX_DAMAGE, d.life);
    p.reps++;
    p.damage += dealt;
    p.grades += Math.max(0, Math.min(100, Number(grade) || 0));
    d.life -= dealt;
    if (d.life < 0.5) { d.life = 0; d.phase = 'won'; }
    return dealt;
  }

  /** Beendet den Kampf nach Ablauf der Zeit. */
  tick(now) {
    const d = this.data;
    if (d.phase === 'fight' && now >= d.startAt + FIGHT + GRACE) d.phase = 'lost';
  }

  /** Zurück in die Lobby, der Boss ist wieder frisch. */
  again() {
    const d = this.data;
    if (d.phase !== 'won' && d.phase !== 'lost') return;
    d.phase = 'lobby';
    d.startAt = null;
    d.life = d.max;
    d.players = d.players.filter(p => p.online);
    for (const p of d.players) Object.assign(p, { ready: false, damage: 0, reps: 0, grades: 0, last: 0 });
  }

  /** Nächster Zeitpunkt, an dem von selbst etwas passiert. */
  get wakeAt() {
    const d = this.data;
    return d.phase === 'fight' ? d.startAt + FIGHT + GRACE : d.closesAt;
  }

  /** Stand für einen Spieler. Die geheime Kennung der anderen ist nicht dabei. */
  view(id, now, hit) {
    const d = this.data, me = this.player(id);
    return {
      t: 'state', code: d.code, stars: d.stars, phase: d.phase, life: d.life, max: d.max,
      clock: d.phase === 'fight' ? now - d.startAt : null,
      you: me?.nr ?? null, ack: me?.last ?? 0,
      players: d.players.map(p => ({
        nr: p.nr, name: p.name, online: p.online, ready: p.ready, damage: p.damage, reps: p.reps,
        grade: p.reps ? Math.round(p.grades / p.reps) : 0,
      })),
      ...(hit && { hit }),
    };
  }
}
