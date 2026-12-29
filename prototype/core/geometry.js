// Reine Geometrie auf den 33 MediaPipe-Körperpunkten. Kein Browser, keine Kamera.
export const J = { nose: 0, shL: 11, shR: 12, elL: 13, elR: 14, wrL: 15, wrR: 16, hipL: 23, hipR: 24, knL: 25, knR: 26, anL: 27, anR: 28 };

export const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
/** 0 bei a, 1 bei b, linear dazwischen (a darf größer als b sein). */
export const ramp = (v, a, b) => clamp((v - a) / (b - a));
const DEG = 180 / Math.PI;

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const len = v => Math.hypot(v[0], v[1], v[2]);
const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2];

/** Winkel ABC am Punkt B in Grad. */
export function angle(a, b, c) {
  const u = sub(a, b), v = sub(c, b), n = len(u) * len(v);
  return n < 1e-9 ? NaN : Math.acos(clamp((u[0] * v[0] + u[1] * v[1] + u[2] * v[2]) / n, -1, 1)) * DEG;
}
/** Neigung der Strecke gegen die Senkrechte: 0 = aufrecht, 90 = waagerecht. */
export function tilt(top, bottom) {
  const v = sub(bottom, top), n = len(v);
  return n < 1e-9 ? NaN : Math.acos(clamp(Math.abs(v[1]) / n)) * DEG;
}

/**
 * Macht aus einem Bild der Pose-Erkennung ein Objekt mit Bildpunkten (p2, Seitenverhältnis korrigiert),
 * Raumpunkten (p3, Meter) und Sichtbarkeit.
 */
export function makeBody({ lm, world, aspect }) {
  const p2 = i => [lm[i].x * aspect, lm[i].y, 0];
  const p3 = i => [world[i].x, world[i].y, world[i].z];
  const vis = i => lm[i].visibility ?? 1;
  /** pad: so weit (Anteil des Bilds) darf ein geschätzter Punkt über den Rand ragen. */
  const inFrame = (i, pad = 0.02) => lm[i].x > -pad && lm[i].x < 1 + pad && lm[i].y > -pad && lm[i].y < 1 + pad;
  const s = sub(p3(J.shR), p3(J.shL)), h = sub(p3(J.hipR), p3(J.hipL));
  const dx = Math.abs(s[0]) + Math.abs(h[0]), dz = Math.abs(s[2]) + Math.abs(h[2]);
  return {
    p2, p3, vis, inFrame,
    /** 0 = frontal zur Kamera, 90 = genau seitlich */
    yaw: Math.atan2(dz, dx) * DEG,
    mid2: (a, b) => mid(p2(a), p2(b)), mid3: (a, b) => mid(p3(a), p3(b)),
  };
}
