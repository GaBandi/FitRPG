// Klänge im Training. Drei Klangfarben zur Auswahl, siehe core/tones.js.
import { RATE, SETS, renderCue } from './core/tones.js';
let ctx, osc, gain, muted = false, set = 'trommel';
const buffers = new Map();

/** Muss aus einem Tippen heraus aufgerufen werden, sonst bleibt Safari stumm. */
export function unlock() {
  try {
    if (navigator.audioSession) navigator.audioSession.type = 'playback'; // iPhone: auch im Lautlos-Modus hörbar
    ctx ??= new (window.AudioContext || window.webkitAudioContext)();
    ctx.resume();
    if (!osc) {
      osc = ctx.createOscillator(); gain = ctx.createGain();
      osc.type = 'sine'; gain.gain.value = 0;
      osc.connect(gain).connect(ctx.destination); osc.start();
    }
  } catch (e) { console.warn('Kein Ton', e); }
}
export function setMuted(v) { muted = v; if (v) follow(0, false); }
export function setSet(id) { if (SETS[id]) set = id; }
/** Atemton beim Dehnen: steigt beim Einatmen, fällt beim Ausatmen. */
export function follow(p, active) {
  if (!osc) return;
  const now = ctx.currentTime;
  osc.frequency.setTargetAtTime(560 - 340 * Math.max(0, Math.min(1.1, p)), now, 0.03);
  gain.gain.setTargetAtTime(active && !muted ? 0.06 : 0, now, 0.15);
}
function cue(name, delay = 0) {
  if (!ctx || muted) return;
  const key = set + name;
  if (!buffers.has(key)) {
    const samples = renderCue(set, name), b = ctx.createBuffer(1, samples.length, RATE);
    b.getChannelData(0).set(samples); buffers.set(key, b);
  }
  const src = ctx.createBufferSource();
  src.buffer = buffers.get(key); src.connect(ctx.destination); src.start(ctx.currentTime + delay);
  return src;
}
export const play = {
  soon: () => cue('soon'), down: () => cue('down'), up: () => cue('up'),
  ready: () => cue('ready'), shallow: () => cue('shallow'), paused: () => cue('paused'),
  hit: note => cue(note >= 90 ? 'perfect' : note >= 75 ? 'strong' : note >= 70 ? 'good' : 'hit'),
};
/** Eine Wiederholung im Zeitraffer: runter, hoch, Treffer. */
let playing = [];
export function preview() {
  playing.forEach(s => s?.stop()); // beim schnellen Umschalten nicht übereinander
  playing = [['soon', 0], ['down', 0.5], ['soon', 1.4], ['up', 1.9], ['perfect', 2.9]].map(([n, at]) => cue(n, at));
}
