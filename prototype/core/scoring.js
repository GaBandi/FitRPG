// Note und Schaden aus dem Konzept: 40 % Umfang, 35 % Tempo, 25 % Haltung.
import { clamp, ramp } from './geometry.js';

export const WEIGHTS = { range: 0.40, tempo: 0.35, posture: 0.25 };
export const TEMPO = { zero: 1, full: 5, maxHold: 1, damageCap: 6 }; // Sekunden
export const COMBO = { minNote: 70, step: 0.1, max: 0.5 };
export const TIERS = [[90, 'Perfekt'], [75, 'Stark'], [70, 'Gut'], [0, 'Treffer']];

/**
 * @param {{depth: number, down: number, hold: number, up: number,
 *          posture: {score: number, hint: string}|null, combo: number}} r Zeiten in Sekunden
 */
export function scoreRep({ depth, down, hold, up, posture, combo = 0 }) {
  // Pausen unten zählen nur bis zu einer Sekunde, sonst lohnt sich Liegenbleiben.
  const seconds = down + up + Math.min(hold, TEMPO.maxHold);
  const range = clamp(depth);
  const tempo = ramp(seconds, TEMPO.zero, TEMPO.full);
  let sum = WEIGHTS.range * range + WEIGHTS.tempo * tempo, total = WEIGHTS.range + WEIGHTS.tempo;
  if (posture) { sum += WEIGHTS.posture * posture.score; total += WEIGHTS.posture; }
  const note = Math.round(100 * sum / total);
  const good = note >= COMBO.minNote;
  const bonus = Math.min(COMBO.max, combo * COMBO.step);
  return {
    seconds, down, hold, up, note, range, tempo, posture: posture ? posture.score : null,
    tier: TIERS.find(([min]) => note >= min)[1],
    hint: weakest(range, tempo, posture),
    combo: good ? combo + 1 : 0,
    damage: 4 * Math.min(seconds, TEMPO.damageCap) * (note / 100) * (1 + bonus),
  };
}

/** Der eine Hinweis, der am meisten Punkte bringt. */
function weakest(range, tempo, posture) {
  const lost = [
    [WEIGHTS.range * (1 - range), 'Geh tiefer'],
    [WEIGHTS.tempo * (1 - tempo), 'Langsamer und kontrollierter'],
    [posture ? WEIGHTS.posture * (1 - posture.score) : 0, posture?.hint],
  ].sort((a, b) => b[0] - a[0])[0];
  return lost[0] > 0.04 ? lost[1] : null;
}
