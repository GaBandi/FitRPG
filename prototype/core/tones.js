// Berechnet alle Klänge als reine Zahlenreihen, ohne Browser. Weich, warm und kurz, weil sie sich bei jeder
// Wiederholung wiederholen. Nichts liegt tiefer als 196 Hz, sonst hört man es am Handylautsprecher nicht.
export const RATE = 44100;
export const SETS = { trommel: 'Trommel', harfe: 'Harfe', schale: 'Klangschale' };

/** Je Klangfarbe: Obertöne als [Vielfaches, Stärke, Abklingzeit in s], Einschwingen und Länge in s. */
const VOICES = {
  // Handtrommel: der Ton sackt kurz ab, dazu ein leiser Anschlag
  trommel: { parts: [[1, 1, 0.11], [1.59, 0.45, 0.06], [2.14, 0.25, 0.04]], attack: 0.003, length: 0.45, drop: 0.35, noise: 0.12 },
  harfe: { parts: [[1, 1, 0.26], [2, 0.42, 0.16], [3, 0.2, 0.1], [4, 0.09, 0.06]], attack: 0.005, length: 0.9 },
  schale: { parts: [[1, 1, 0.26], [1.004, 0.3, 0.26], [2.71, 0.14, 0.12]], attack: 0.02, length: 1 },
};
/** Klänge als [Hertz, Beginn in s, Lautstärke]. Fallend heißt runter, steigend hoch. */
const CUES = {
  soon: [[330, 0, 0.4]],
  down: [[440, 0, 0.75], [262, 0.13, 1]],
  up: [[262, 0, 0.75], [440, 0.13, 1]],
  hit: [[330, 0, 0.8]],
  good: [[262, 0, 0.7], [330, 0.09, 0.8]],
  strong: [[220, 0, 0.7], [330, 0.09, 0.7], [440, 0.18, 0.8]],
  perfect: [[220, 0, 0.7], [330, 0.09, 0.7], [440, 0.18, 0.7], [523, 0.27, 0.8]],
  shallow: [[208, 0, 0.9], [196, 0.2, 0.9]],
  ready: [[294, 0, 0.7], [440, 0.16, 0.8]],
  paused: [[330, 0, 0.7], [247, 0.18, 0.8]],
  // Nur im Kampf
  tick: [[330, 0, 0.7]],
  go: [[294, 0, 0.8], [440, 0.1, 0.8], [587, 0.2, 0.9]],
  bottom: [[523, 0, 0.45]],
  blocked: [[392, 0, 0.7], [330, 0.07, 0.8]],
  hurt: [[233, 0, 1], [196, 0.12, 1]],
  bounced: [[440, 0, 0.6], [392, 0.06, 0.6]],
  phaseBroken: [[220, 0, 0.8], [330, 0.12, 0.8], [440, 0.24, 0.8], [587, 0.36, 0.9]],
  nowBrisk: [[392, 0.55, 0.7], [392, 0.69, 0.7], [392, 0.83, 0.7]],
  nowSlow: [[262, 0.55, 0.8]],
  win: [[220, 0, 0.8], [330, 0.16, 0.8], [440, 0.32, 0.8], [659, 0.5, 0.9]],
  lose: [[330, 0, 0.8], [262, 0.25, 0.8], [220, 0.5, 0.9]],
};
export const CUE_NAMES = Object.keys(CUES);

/** @returns {Float32Array} einkanalig, RATE Werte je Sekunde, höchstens 0,6 laut */
export function renderCue(set, cue) {
  const voice = VOICES[set], notes = CUES[cue], tail = cue === 'soon' ? 0.4 : 1; // die Vorwarnung bleibt kurz
  const out = new Float32Array(Math.ceil((Math.max(...notes.map(n => n[1])) + voice.length) * RATE));
  const total = voice.parts.reduce((a, p) => a + p[1], 0);
  let seed = 7; const random = () => (seed = (seed * 16807) % 2147483647) / 1073741823.5 - 1;
  for (const [hz, at, vol] of notes) {
    const first = Math.round(at * RATE), count = Math.round(voice.length * RATE);
    let phase = 0, soft = 0;
    for (let i = 0; i < count; i++) {
      const t = i / RATE, fade = Math.min(1, t / voice.attack) * Math.min(1, (voice.length - t) / 0.03);
      phase += 2 * Math.PI * hz * (1 + (voice.drop ?? 0) * Math.exp(-t / 0.02)) / RATE;
      let v = 0;
      for (const [k, amp, decay] of voice.parts) v += amp * Math.sin(k * phase) * Math.exp(-t / (decay * tail));
      if (voice.noise) { soft += 0.12 * (random() - soft); v += voice.noise * 6 * soft * Math.exp(-t / 0.012); }
      out[first + i] += v / total * vol * fade;
    }
  }
  const peak = out.reduce((a, v) => Math.max(a, Math.abs(v)), 0), want = 0.6 * Math.max(...notes.map(n => n[2]));
  return out.map(v => v / peak * want);
}

/** Dieselben Werte als WAV-Datei, 16 Bit, für die App. */
export function wav(samples) {
  const data = new DataView(new ArrayBuffer(44 + samples.length * 2)), text = (at, s) => [...s].forEach((ch, i) => data.setUint8(at + i, ch.charCodeAt(0)));
  text(0, 'RIFF'); data.setUint32(4, 36 + samples.length * 2, true); text(8, 'WAVEfmt ');
  data.setUint32(16, 16, true); data.setUint16(20, 1, true); data.setUint16(22, 1, true);
  data.setUint32(24, RATE, true); data.setUint32(28, RATE * 2, true); data.setUint16(32, 2, true); data.setUint16(34, 16, true);
  text(36, 'data'); data.setUint32(40, samples.length * 2, true);
  samples.forEach((v, i) => data.setInt16(44 + i * 2, Math.round(Math.max(-1, Math.min(1, v)) * 32767), true));
  return new Uint8Array(data.buffer);
}
