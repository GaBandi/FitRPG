// Misst ruhiges Halten. Gleiche Regeln wie beim Zählen: kein Browser, die Zeit kommt von außen.
import { makeBody } from './geometry.js';
import { STRETCHES } from './stretches.js';
import { Smoother } from './tracker.js';

export const HOLD_MS = 20000, SIDES = 2;
const MIN_QUALITY = 0.5, GAP_MS = 700, LEAVE_MS = 400;
const STILL_MS = 800, STILL_RANGE = 6; // so wenig (Grad) darf sich die Haltung in dieser Zeit ändern
export const BREATH = { in: 4000, out: 6000 };

/** Atemvorgabe zu einer Haltezeit: full läuft beim Einatmen von 0 auf 1 und beim Ausatmen zurück. */
export function breath(held) {
  const u = held % (BREATH.in + BREATH.out), inhale = u < BREATH.in;
  const k = inhale ? u / BREATH.in : 1 - (u - BREATH.in) / BREATH.out;
  return { inhale, full: (1 - Math.cos(Math.PI * k)) / 2 };
}

export class HoldTracker {
  /** @param {'sidebend'|'lunge'} id */
  constructor(id) { this.ex = STRETCHES[id]; this.sides = []; this.#nextSide(); this.reset(); }

  /** Vergisst die Sicht, etwa nach einem Kamerawechsel. Die gehaltene Zeit bleibt. */
  reset() {
    this.state = 'searching'; // searching → position → settling ⇄ holding, nach einer Seite switch, am Ende done
    this.smooth = null; this.window = []; this.lastGood = null; this.away = 0; this.inPose = false;
  }
  #nextSide() { this.held = 0; this.unrest = 0; this.votes = { links: 0, rechts: 0 }; }
  /** Laufende Seite als Ergebnis. calm: Anteil der ruhigen Zeit seit dem ersten Halten. */
  current() {
    return { n: this.sides.length + 1, side: this.votes.links >= this.votes.rechts ? 'links' : 'rechts', held: this.held / 1000, calm: this.held ? this.held / (this.held + this.unrest) : 0 };
  }

  /** @returns {{state: string, held: number, problem: string|null, events: Array}} held in Millisekunden */
  update(t, pose, aspect) {
    const events = [], dt = Math.min(250, t - (this.last ?? t)), before = this.state;
    this.last = t;
    const out = problem => {
      if (before === 'holding' && this.state !== 'holding') events.push({ type: 'wait' });
      if (before !== 'holding' && this.state === 'holding') events.push({ type: 'hold' });
      return { state: this.state, held: this.held, problem, events };
    };
    if (this.state === 'done') return out(null);
    const m = pose ? this.ex.measure(makeBody({ ...pose, aspect })) : null;
    if (!m || m.quality < MIN_QUALITY || !m.still.every(Number.isFinite)) {
      // Kurze Aussetzer schaden nicht, die Zeit steht dann nur.
      if (this.lastGood === null || t - this.lastGood > GAP_MS) {
        const changing = this.state === 'switch'; this.reset();
        if (changing) this.#leave();
      }
      return out(pose ? 'unclear' : 'nobody');
    }
    this.lastGood = t;
    this.smooth ??= m.still.map(() => new Smoother());
    const now = m.still.map((v, i) => this.smooth[i].next(v, t));
    this.window.push({ t, now });
    while (t - this.window[0].t > STILL_MS) this.window.shift();
    this.inPose = this.inPose ? m.stay : m.enter && m.angleOk;

    if (this.state === 'switch') {
      this.away = this.inPose ? 0 : this.away + dt;
      if (this.away < LEAVE_MS && !(this.ex.opposite && this.inPose && m.side !== this.sides.at(-1).side)) return out(null);
      this.#leave();
    }
    if (!this.inPose) { this.state = 'position'; return out(m.angleOk ? null : 'angle'); }
    if (this.ex.opposite && this.sides.some(s => s.side === m.side)) { this.state = 'position'; return out('sameSide'); }

    const quiet = t - this.window[0].t >= STILL_MS * 0.7
      && now.every((_, i) => { const v = this.window.map(w => w.now[i]); return Math.max(...v) - Math.min(...v) <= STILL_RANGE; });
    if (!quiet) { this.state = 'settling'; if (this.held) this.unrest += dt; return out(null); }
    this.state = 'holding'; this.held = Math.min(HOLD_MS, this.held + dt); this.votes[m.side]++;
    if (this.held >= HOLD_MS) {
      this.sides.push(this.current()); this.#nextSide();
      events.push({ type: 'side', side: this.sides.at(-1) });
      this.state = this.sides.length === SIDES ? 'done' : 'switch'; this.away = 0;
      return { state: this.state, held: HOLD_MS, problem: null, events };
    }
    return out(null);
  }
  #leave() { this.state = 'position'; this.away = 0; this.inPose = false; }
}
