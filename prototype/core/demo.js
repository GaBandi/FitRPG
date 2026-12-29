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

/** Dehnfigur in Metern, y zeigt nach unten. depth 0 bis 1, side: Neigung zur eigenen linken Seite oder linkes Bein vorn. */
export function stretchBody(id, depth, side = 'links') {
  const own = side === 'links' ? 'L' : 'R', other = side === 'links' ? 'R' : 'L', b = {};
  if (id === 'sidebend') { // von vorn: die eigene linke Seite liegt rechts im Bild
    const s = side === 'links' ? 1 : -1, lean = s * depth * 26, up = -90 + lean, mid = at([0, -0.9], up, 0.5);
    for (const [k, d] of [['L', 1], ['R', -1]]) {
      b['hip' + k] = [d * 0.11, -0.9]; b['kn' + k] = [d * 0.13, -0.45]; b['an' + k] = [d * 0.14, 0];
      b['sh' + k] = at(mid, lean + (d > 0 ? 0 : 180), 0.18);
    }
    const rise = 70 + depth * 95; // der äußere Arm wandert von der Seite über den Kopf
    b['el' + other] = at(b['sh' + other], 90 + s * rise, 0.28); b['wr' + other] = at(b['el' + other], 90 + s * (rise + 22 * depth), 0.25);
    b['el' + own] = at(b['sh' + own], 90 - s * 40, 0.28); b['wr' + own] = at(b['el' + own], 90 + s * 50, 0.22);
    b.nose = at(mid, up, 0.24);
    return b;
  }
  const extend = -5 + depth * 33, high = Math.cos(extend * R) * 0.43 + 0.06, fore = Math.asin((high - 0.43) / 0.43) / R; // hinteres Knie am Boden
  const an = [0.45, 0], kn = [0.47, -0.43], hip = at(kn, 180 + fore, 0.43), back = at(hip, 90 + extend, 0.43), sh = at(hip, -92, 0.5);
  const el = at(sh, 75, 0.28), wr = at(el, 25, 0.25);
  Object.assign(b, { ['an' + own]: an, ['kn' + own]: kn, ['kn' + other]: back, ['an' + other]: at(back, 178, 0.4), nose: at(sh, -80, 0.24) });
  for (const k of ['L', 'R']) Object.assign(b, { ['hip' + k]: hip, ['sh' + k]: sh, ['el' + k]: el, ['wr' + k]: wr });
  return b;
}
export function stretchPose(id, depth, side, { aspect = 9 / 16, visibility = 0.95, noise = () => 0 } = {}) {
  const b = stretchBody(id, depth, side), lm = [], world = [], scale = 0.42, flat = id === 'sidebend';
  for (let i = 0; i < 33; i++) { lm.push({ x: 0.5, y: 0.5, z: 0, visibility: 0 }); world.push({ x: 0, y: 0, z: 0 }); }
  for (const [k, i] of Object.entries(J)) {
    const p = b[k], z = flat || k === 'nose' ? 0 : k.endsWith('L') ? 0.15 : -0.15;
    lm[i] = { x: 0.5 + p[0] * scale / aspect + noise(), y: 0.9 + p[1] * scale + noise(), z, visibility };
    world[i] = { x: p[0], y: p[1], z };
  }
  return { lm, world };
}
