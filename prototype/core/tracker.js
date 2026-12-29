// Zählt Wiederholungen aus einem Strom von Körperpunkten. Zeit kommt immer von außen, dadurch
// läuft derselbe Code live, auf Videos und in Tests.
import { makeBody, clamp } from './geometry.js';
import { EXERCISES } from './exercises.js';
import { scoreRep } from './scoring.js';

const MIN_QUALITY = 0.5;  // darunter gilt ein Bild als unsicher
const ARM_MS = 200;       // so lange muss die Startposition gehalten werden
const GAP_MS = 700;       // längere Aussetzer brechen eine Wiederholung ab, ohne sie zu bestrafen
const START_P = 0.2, REST_P = 0.08, END_P = 0.1;
const MIN_REP_MS = 500;

/** Mittelwertfilter, der sich bei schneller Bewegung selbst abschaltet (One-Euro-Filter). */
export class Smoother {
  constructor(minCut = 1.5, beta = 0.05) { this.minCut = minCut; this.beta = beta; this.x = null; }
  next(v, t) {
    if (this.x === null || t - this.t > 500) { this.x = v; this.dx = 0; this.t = t; return v; }
    const dt = Math.max(1, t - this.t) / 1000, a = c => 1 / (1 + 1 / (2 * Math.PI * c * dt));
    this.dx += a(1) * ((v - this.x) / dt - this.dx);
    this.x += a(this.minCut + this.beta * Math.abs(this.dx)) * (v - this.x);
    this.t = t;
    return this.x;
  }
}

/**
 * Anfang und Ende einer Bewegung gehen im Messrauschen unter. Bei einer sanften Kurve fehlt dadurch
 * ein bekannter Anteil der Zeit, den dieser Faktor ausgleicht.
 */
function unseen(p, max) {
  if (p > 0.12) return 1; // Umkehrpunkt ohne volle Streckung: Zeit ist schon vollständig
  return 1 / (1 - Math.acos(1 - 2 * clamp(p / max, 0, 0.1)) / Math.PI);
}

export class RepTracker {
  /** @param {'squat'|'pushup'} exerciseId */
  constructor(exerciseId) {
    this.ex = EXERCISES[exerciseId];
    this.reps = []; this.shallow = 0; this.aborted = 0; this.combo = 0;
    this.top = this.ex.top.init;
    this.reset();
  }
  reset() {
    this.state = 'searching'; // searching → ready → moving → ready …
    this.p = 0; this.armSince = null; this.lastGood = null; this.rest = null;
    this.smooth = new Smoother(); this.history = []; this.rep = null;
  }

  /**
   * @param {number} t Zeit in Millisekunden
   * @param {{lm: Array, world: Array}|null} pose
   * @param {number} aspect Breite durch Höhe des Kamerabilds
   * @returns {{state: string, p: number, problem: string|null, events: Array}}
   */
  update(t, pose, aspect) {
    const events = [];
    const m = pose ? this.ex.measure(makeBody({ ...pose, aspect })) : null;
    if (!m || m.quality < MIN_QUALITY || !Number.isFinite(m.bend)) {
      if (this.lastGood === null || t - this.lastGood > GAP_MS) this.#lose(events, 'lost');
      return this.#out(events, pose ? 'unclear' : 'nobody');
    }
    this.lastGood = t;
    const raw = this.smooth.next(m.bend, t);

    if (this.state === 'searching') {
      if (!m.startPose || raw < this.ex.top.min) { this.armSince = null; return this.#out(events, 'position'); }
      this.armSince ??= t;
      if (t - this.armSince >= ARM_MS) {
        this.top = clamp(raw, this.ex.top.min, this.ex.top.max);
        this.state = 'ready'; this.rest = t;
        events.push({ type: 'ready' });
      }
      return this.#out(events, null);
    }
    if (m.lostPose) {
      this.badSince ??= t;
      if (t - this.badSince > (this.state === 'moving' ? 800 : 300)) { this.#lose(events, 'position'); return this.#out(events, 'position'); }
    } else this.badSince = null;

    // 0 = Startposition, 1 = volle Tiefe
    const p = this.p = clamp((this.top - raw) / (this.top - this.ex.full), -0.2, 2);
    if (this.state === 'ready') {
      // Die persönliche Streckung langsam nachführen: nicht jeder streckt Knie oder Arme gleich weit.
      const k = raw > this.top ? 0.2 : p < 0.15 ? 0.03 : 0;
      this.top = clamp(this.top + k * (raw - this.top), this.ex.top.min, this.ex.top.max);
      this.history.push({ t, p, m });
      if (p <= REST_P) { this.rest = t; this.history = [{ t, p, m }]; }
      else if (this.history.length > 1 && p < this.history[0].p) { this.rest = t; this.history = [{ t, p, m }]; }
      if (p > START_P) {
        this.state = 'moving';
        this.rep = { start: this.rest ?? t, frames: this.history, max: p };
        this.history = [];
        events.push({ type: 'start', t: this.rep.start });
      }
    } else {
      const r = this.rep; r.frames.push({ t, p, m });
      if (p > r.max) { r.max = p; r.low = null; }
      // Rückkehr nach oben. Dreht die Bewegung vorher um, endet die Wiederholung am Umkehrpunkt.
      if (p < 0.6 && p < r.max - 0.15 && (!r.low || p < r.low.p)) r.low = { t, p };
      if (r.low) {
        const { p: low, t: lowT } = r.low, back = p - low;
        if (p <= END_P) this.#finish(t, p, events);
        else if (low < 0.35 ? back > 0.06 || t - lowT > 350 : low < r.max * 0.45 && back > 0.15) this.#finish(lowT, low, events);
      }
    }
    return this.#out(events, null);
  }

  #finish(end, endP, events) {
    const { start, frames, max } = this.rep;
    this.rep = null; this.state = 'ready'; this.rest = end;
    this.history = frames.filter(f => f.t >= end);
    const used = frames.filter(f => f.t <= end);
    if (end - start < MIN_REP_MS || max < 0.35) return; // Zappeln, keine Wiederholung
    if (max < this.ex.minDepth) {
      this.shallow++; this.combo = 0;
      events.push({ type: 'shallow', depth: max });
      return;
    }
    const near = used.filter(f => f.p >= max * 0.94);
    const down = (near[0].t - start) / 1000 * unseen(used[0].p, max);
    const up = (end - near.at(-1).t) / 1000 * unseen(endP, max);
    const hold = (near.at(-1).t - near[0].t) / 1000;
    // Wer oben nicht ausstreckt, verliert den fehlenden Weg beim Umfang.
    const depth = clamp(max) - Math.max(0, endP - 0.2);
    const rep = scoreRep({ depth, down, hold, up, posture: this.ex.posture(used), combo: this.combo });
    rep.n = this.reps.length + 1; rep.start = start; rep.end = end;
    this.combo = rep.combo;
    this.reps.push(rep);
    events.push({ type: 'rep', rep });
  }
  #lose(events, reason) {
    if (this.state === 'moving' && this.rep.max >= 0.35) { this.aborted++; events.push({ type: 'aborted', reason }); }
    if (this.state !== 'searching') events.push({ type: 'paused' });
    const top = this.top; this.reset(); this.top = top;
  }
  #out(events, problem) {
    return { state: this.state, p: this.p, problem, events };
  }
}
