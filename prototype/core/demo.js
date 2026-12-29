// Künstlicher Körper in Seitenansicht. Dient als Vorführfigur im Menü und als Testdaten.
import { J } from './geometry.js';
const R = Math.PI / 180;
const at = (o, deg, l) => [o[0] + Math.cos(deg * R) * l, o[1] + Math.sin(deg * R) * l]; // y zeigt nach unten

/** Gelenke für einen Kniewinkel (Kniebeuge) oder Ellbogenwinkel (Liegestütz), in Metern. */
export function bodyAt(exercise, bend, { hipBend = 0, lean } = {}) {
  if (exercise === 'squat') {
    const fold = 180 - bend, shin = fold * 0.35;       // Schienbein kippt nach vorn
    const an = [0, 0], kn = at(an, -90 + shin, 0.43), hip = at(kn, -90 - (fold - shin), 0.43);
    const trunk = lean ?? 5 + fold * 0.38, sh = at(hip, -90 + trunk, 0.5);
    const el = at(sh, 60, 0.28), wr = at(el, -35, 0.25), nose = at(sh, -75 + trunk * 0.6, 0.24);
    return { an, kn, hip, sh, el, wr, nose };
  }
  const wr = [0, 0], a = 0.28, b = 0.26;               // Oberarm, Unterarm
  const reach = Math.sqrt(a * a + b * b - 2 * a * b * Math.cos(bend * R));
  const sh = [0.02, -reach];
  const inner = Math.acos((b * b + reach * reach - a * a) / (2 * b * reach)) / R;
  const el = at(wr, -90 - inner, b);
  const an = [sh[0] - 1.28, -0.08], down = Math.atan2(an[1] - sh[1], an[0] - sh[0]) / R;
  const hip = at(sh, down + hipBend * 0.6, 0.5), rest = Math.atan2(an[1] - hip[1], an[0] - hip[0]) / R;
  const kn = at(hip, rest, 0.4), nose = at(sh, -20, 0.24);
  return { an, kn, hip, sh, el, wr, nose };
}

/** Dieselbe Figur im Format der Pose-Erkennung. */
export function poseAt(exercise, bend, { aspect = 9 / 16, visibility = 0.95, ...opt } = {}) {
  const b = bodyAt(exercise, bend, opt), lm = [], world = [];
  const cx = exercise === 'squat' ? 0 : -0.6, scale = exercise === 'squat' ? 0.45 : 0.6 * aspect / 0.9;
  for (let i = 0; i < 33; i++) { lm.push({ x: 0.5, y: 0.5, z: 0, visibility: 0 }); world.push({ x: 0, y: 0, z: 0 }); }
  const put = (i, p, z) => {
    lm[i] = { x: 0.5 + (p[0] - cx) * scale / aspect, y: 0.9 + p[1] * scale, z, visibility };
    world[i] = { x: p[0] - b.hip[0], y: p[1] - b.hip[1], z };
  };
  for (const [k, l, r] of [['sh', J.shL, J.shR], ['el', J.elL, J.elR], ['wr', J.wrL, J.wrR], ['hip', J.hipL, J.hipR], ['kn', J.knL, J.knR], ['an', J.anL, J.anR]]) {
    put(l, b[k], 0.15); put(r, b[k], -0.15);
  }
  put(J.nose, b.nose, 0);
  return { lm, world };
}
