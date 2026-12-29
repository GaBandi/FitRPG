// Gibt den Takt vor: Wann das nächste Runter und das nächste Hoch anfangen, steht immer vorher fest und wird
// angekündigt. Gleiche Regeln wie im Kampf (app/lib/features/training/fight/pacer.dart).
// Bewertet wird nur die eigene Bewegung, nie der Abstand zum Takt.
import { clamp } from './geometry.js';

export const REP_MS = 5000, GAP_MS = 1600;
const LEAD_MS = 2000, SOON_MS = 1000, HALF = REP_MS / 2;
const SLACK_MS = 500; // der Beginn wird erst mitten im Absenken erkannt, kleine Abweichungen verschieben nichts

/** Zieltiefe (0 bis 1), ms nach Beginn der Wiederholung. */
export const targetDepth = ms => (ms < 0 || ms > REP_MS ? 0 : (1 - Math.cos(2 * Math.PI * ms / REP_MS)) / 2);

export class Pacer {
  running = false;
  /** Beginn der laufenden oder nächsten Zielkurve. Gleitet bei Korrekturen, statt zu springen. */
  start = 0;
  #now = 0; #goal = 0; #deepest = 0; #moving = false; #turned = false; #cued = 0;

  /** Beginn der Zielkurve danach. */
  get next() { return Math.max(this.start + REP_MS, this.#now) + GAP_MS; }
  get #turn() { return this.#goal + HALF; }

  /** @returns {'ready'|'soonDown'|'down'|'soonUp'|'up'|null} */
  get pace() {
    if (!this.running) return null;
    if (!this.#moving && this.#now < this.#goal) return this.#goal - this.#now > SOON_MS ? 'ready' : 'soonDown';
    if (this.#turned || (this.#moving && this.#now >= this.#turn)) return 'up';
    return this.#moving && this.#turn - this.#now <= SOON_MS ? 'soonUp' : 'down';
  }
  /** So viel ist bis zum nächsten Wechsel übrig, von 1 bis 0. */
  get left() {
    const pace = this.pace;
    if (!pace) return 0;
    if (pace === 'ready' || pace === 'soonDown') return clamp((this.#goal - this.#now) / GAP_MS);
    return clamp(((pace === 'up' ? this.#goal + REP_MS : this.#turn) - this.#now) / HALF);
  }

  /** Verarbeitet ein Bild und liefert den jetzt fälligen Klang: 'soon', 'down', 'up' oder null. */
  update(t, { running, repStart, depth }) {
    const dt = Math.max(0, t - this.#now);
    this.#now = t;
    if (!running) { this.running = this.#moving = false; return null; }
    if (!this.running) { this.running = true; this.#wait(t + LEAD_MS); this.start = this.#goal; }

    if (repStart !== null && !this.#moving) {
      this.#moving = true; this.#turned = false; this.#deepest = 0;
      if (Math.abs(repStart - this.#goal) > SLACK_MS) this.#goal = repStart;
      this.#cued = Math.max(this.#cued, 3);
    } else if (repStart === null && this.#moving) {
      this.#moving = false;
      // Die Wiederholung zählt schon kurz vor dem Ende der Kurve als fertig.
      const end = clamp(this.#goal + REP_MS, t, t + 600), shown = this.next;
      this.#wait(end + GAP_MS); this.start = shown;
    }

    if (this.#moving) {
      this.#deepest = Math.max(this.#deepest, depth);
      if (!this.#turned && depth < this.#deepest - 0.15) {
        this.#turned = true;
        if (t < this.#turn) this.#goal = t - HALF;
        this.#cued = 6;
      }
    } else if (t > this.#goal + HALF) { this.#wait(t + LEAD_MS); this.start = this.#goal; } // niemand ist mitgegangen
    this.start += (this.#goal - this.start) * Math.min(1, dt / 150);
    return this.#cue();
  }

  #wait(start) { this.#goal = start; this.#turned = false; this.#cued = 0; }

  /** Vor jedem Wechsel zwei Klicks, dann der Klang der Richtung. Nach einer Bildlücke zählt nur der letzte. */
  #cue() {
    const due = [[this.#goal - SOON_MS, 'soon'], [this.#goal - SOON_MS / 2, 'soon'], [this.#goal, 'down']];
    if (this.#moving) due.push([this.#turn - SOON_MS, 'soon'], [this.#turn - SOON_MS / 2, 'soon'], [this.#turn, 'up']);
    const passed = due.filter(d => d[0] <= this.#now).length;
    if (passed <= this.#cued) return null;
    this.#cued = passed;
    return due[passed - 1][1];
  }
}
