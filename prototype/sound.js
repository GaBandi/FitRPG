// Tonführung: fällt beim Absenken, steigt beim Hochdrücken. So geht es auch ohne Blick aufs Handy.
let ctx, osc, gain, muted = false;

/** Muss aus einem Tippen heraus aufgerufen werden, sonst bleibt Safari stumm. */
export function unlock() {
  try {
    if (navigator.audioSession) navigator.audioSession.type = 'playback'; // iPhone: auch im Lautlos-Modus hörbar
    ctx ??= new (window.AudioContext || window.webkitAudioContext)();
    ctx.resume();
    if (!osc) {
      osc = ctx.createOscillator(); gain = ctx.createGain();
      osc.type = 'triangle'; gain.gain.value = 0;
      osc.connect(gain).connect(ctx.destination); osc.start();
    }
  } catch (e) { console.warn('Kein Ton', e); }
}
export function setMuted(v) { muted = v; if (v) follow(0, false); }
export function follow(p, active) {
  if (!osc) return;
  const now = ctx.currentTime;
  osc.frequency.setTargetAtTime(560 - 340 * Math.max(0, Math.min(1.1, p)), now, 0.03);
  gain.gain.setTargetAtTime(active && !muted ? 0.09 : 0, now, 0.05);
}
function notes(list, type = 'sine', vol = 0.25) {
  if (!ctx || muted) return;
  list.forEach(([f, at, dur]) => {
    const o = ctx.createOscillator(), g = ctx.createGain(), t = ctx.currentTime + at;
    o.type = type; o.frequency.value = f;
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.015); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(ctx.destination); o.start(t); o.stop(t + dur + 0.05);
  });
}
export const play = {
  // Takt wie im Kampf: Klick vor dem Wechsel, fallend für runter, steigend für hoch
  soon: () => notes([[1047, 0, 0.06]]),
  down: () => notes([[880, 0, 0.1], [587, 0.09, 0.1], [392, 0.18, 0.25]]),
  up: () => notes([[392, 0, 0.1], [587, 0.09, 0.1], [880, 0.18, 0.25]]),
  ready: () => notes([[523, 0, 0.18], [784, 0.14, 0.3]]),
  hit: note => notes((note >= 90 ? [659, 831, 988, 1319] : note >= 75 ? [659, 831, 988] : note >= 70 ? [659, 831] : [659]).map((f, i) => [f, i * 0.07, 0.45])),
  shallow: () => notes([[165, 0, 0.3], [139, 0.16, 0.4]], 'sawtooth', 0.12),
  paused: () => notes([[392, 0, 0.18], [294, 0.16, 0.3]]),
};
