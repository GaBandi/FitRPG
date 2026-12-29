// Was an jeder Übung gemessen wird. Alle Schwellen stehen hier und sind Startwerte fürs Balancing.
import { J, angle, tilt, ramp, clamp } from './geometry.js';

const LEFT = { sh: J.shL, el: J.elL, wr: J.wrL, hip: J.hipL, kn: J.knL, an: J.anL };
const RIGHT = { sh: J.shR, el: J.elR, wr: J.wrR, hip: J.hipR, kn: J.knR, an: J.anR };

/** Kniewinkel = zero - slope * Oberschenkelneigung, angepasst an Kniebeugen von vier Personen. */
const THIGH = { zero: 176, slope: 1.2 };

/** So weit dürfen Hände, Ellbogen und Schultern beim Liegestütz über den Bildrand ragen. */
const EDGE = 0.15;

/** Mischt Bild- und Raumwinkel: das Bild ist präziser, der Raum verträgt schräge Kameras. */
const blended = (b, i, j, k) => (angle(b.p2(i), b.p2(j), b.p2(k)) + angle(b.p3(i), b.p3(j), b.p3(k))) / 2;

/** Mittel aus linker und rechter Seite, wobei die besser sichtbare Seite deutlich mehr zählt. */
function bothSides(b, fn, joints) {
  const w = [LEFT, RIGHT].map(s => Math.min(...joints.map(k => b.vis(s[k]))) ** 3 + 1e-6);
  return (w[0] * fn(LEFT) + w[1] * fn(RIGHT)) / (w[0] + w[1]);
}
/** Sichtbarkeit der besseren Körperseite, 0 wenn eins ihrer Gelenke aus dem Bild ragt. */
function sideQuality(b, joints, pad) {
  const q = s => Math.min(...joints.map(k => (b.inFrame(s[k], pad) ? b.vis(s[k]) : 0)));
  const l = q(LEFT), r = q(RIGHT);
  return { q: Math.max(l, r), side: l > r ? LEFT : RIGHT };
}

/**
 * Ellbogenwinkel aus der Höhe der Schulter über der Hand. Von vorn zeigen die Ellbogen zur Kamera oder
 * verdecken die Hände, dann springt der gemessene Winkel. Die Höhe bleibt ruhig, weil die Hände am Boden stehen.
 */
const REACH_OFFSET = 15; // angepasst an drei Personen, weil Ellbogen nach außen zeigen
function reach(b, s) {
  const d = (i, j) => Math.hypot(...b.p3(i).map((v, k) => v - b.p3(j)[k]));
  return (b.p3(s.wr)[1] - b.p3(s.sh)[1]) / (d(s.sh, s.el) + d(s.el, s.wr));
}

export const EXERCISES = {
  squat: {
    id: 'squat', name: 'Kniebeuge', plural: 'Kniebeugen',
    top: { init: 168, min: 150, max: 180 }, // Kniewinkel im Stand
    full: 95,      // Kniewinkel, ab dem die Tiefe voll zählt
    minDepth: 0.6, // Anteil des Wegs, ab dem es ein Treffer ist
    measure(b) {
      // Füße sind nicht nötig: fehlen sie, folgt der Kniewinkel aus der Neigung des Oberschenkels.
      // So reicht ein Bild von den Schultern bis zu den Knien, und man kann näher am Handy stehen.
      const { q, side } = sideQuality(b, ['sh', 'hip', 'kn']);
      const feet = ramp(sideQuality(b, ['hip', 'kn', 'an']).q, 0.4, 0.7);
      const knee = feet && bothSides(b, s => blended(b, s.hip, s.kn, s.an), ['hip', 'kn', 'an']);
      const thigh = feet < 1 && bothSides(b, s => (tilt(b.p2(s.hip), b.p2(s.kn)) + tilt(b.p3(s.hip), b.p3(s.kn))) / 2, ['hip', 'kn']);
      const bend = feet * knee + (1 - feet) * (THIGH.zero - THIGH.slope * thigh);
      const lean = tilt(b.mid3(J.shL, J.shR), b.mid3(J.hipL, J.hipR));
      let kneeRatio = null;
      if (b.yaw < 40 && feet > 0.5) {
        const d = (i, j) => Math.abs(b.p2(i)[0] - b.p2(j)[0]);
        const ankles = d(J.anL, J.anR);
        if (ankles > 0.03) kneeRatio = d(J.knL, J.knR) / ankles;
      }
      return { quality: q, bend, lean, kneeRatio, startPose: lean < 40 && tilt(b.p3(side.hip), b.p3(side.kn)) < 45, lostPose: lean > 80 };
    },
    posture(frames) {
      const deep = frames.filter(f => f.p > 0.4);
      if (!deep.length) return null;
      const lean = percentile(deep.map(f => f.m.lean), 0.8);
      const leanScore = ramp(lean, 75, 48);
      const ratios = deep.map(f => f.m.kneeRatio).filter(r => r !== null);
      const kneeScore = ratios.length > deep.length / 2 ? ramp(percentile(ratios, 0.2), 0.55, 0.9) : 1;
      return kneeScore < leanScore
        ? { score: kneeScore, hint: 'Knie nach außen drücken' }
        : { score: leanScore, hint: 'Oberkörper aufrechter halten' };
    },
    setupHint: 'Stell dich so hin, dass Schultern bis Knie im Bild sind.',
    startHint: 'Stell dich aufrecht hin.',
  },
  pushup: {
    id: 'pushup', name: 'Liegestütz', plural: 'Liegestütze',
    top: { init: 155, min: 135, max: 178 }, // Ellbogenwinkel oben
    full: 90, minDepth: 0.6,
    measure(b) {
      // Nur Arme und Schultern sind nötig. Hände dürfen etwas über den Bildrand ragen, Hüfte und Beine fehlen.
      const ARM = ['sh', 'el', 'wr'];
      const { q, side } = sideQuality(b, ARM, EDGE);
      const front = 0.6 * ramp(b.yaw, 60, 30);
      const height = bothSides(b, s => reach(b, s), ARM);
      const bend = (1 - front) * bothSides(b, s => blended(b, s.sh, s.el, s.wr), ARM)
        + front * (2 * Math.asin(clamp(height)) * 180 / Math.PI + REACH_OFFSET);
      const lean = tilt(b.mid3(J.shL, J.shR), b.mid3(J.hipL, J.hipR));
      // Körperlinie nur, wenn die Kamera genug von der Seite schaut. Auf Knien zählt das Knie statt des Knöchels.
      let line = null, sag = 0;
      if (b.yaw > 35 && b.inFrame(side.hip) && b.inFrame(side.kn) && b.vis(side.kn) > 0.4) {
        const onKnees = angle(b.p3(side.hip), b.p3(side.kn), b.p3(side.an)) < 125 || b.vis(side.an) < 0.4 || !b.inFrame(side.an);
        const end = onKnees ? side.kn : side.an;
        line = 180 - angle(b.p2(side.sh), b.p2(side.hip), b.p2(end));
        const [s, h, e] = [b.p2(side.sh), b.p2(side.hip), b.p2(end)];
        const k = Math.abs(e[0] - s[0]) > 1e-3 ? (h[0] - s[0]) / (e[0] - s[0]) : 0.5;
        sag = h[1] - (s[1] + k * (e[1] - s[1])); // positiv: Hüfte hängt unter der Linie
      }
      return { quality: q, bend, lean, line, sag, startPose: lean > 48 && height > 0.6, lostPose: lean < 30 };
    },
    posture(frames) {
      const seen = frames.filter(f => f.m.line !== null);
      if (seen.length < frames.length / 2) return null; // frontal nicht messbar, also nicht bestrafen
      const sag = seen.reduce((a, f) => a + f.m.sag, 0);
      return { score: ramp(percentile(seen.map(f => f.m.line), 0.75), 38, 14), hint: sag > 0 ? 'Hüfte hängt durch, Bauch anspannen' : 'Hüfte tiefer, Körper gerade halten' };
    },
    setupHint: 'Handy quer hinstellen, Schultern und Hände ins Bild.',
    startHint: 'Geh in die Stützposition, Arme gestreckt.',
  },
};

export function percentile(values, q) {
  const s = [...values].sort((a, b) => a - b);
  return s[Math.min(s.length - 1, Math.floor(q * s.length))];
}
