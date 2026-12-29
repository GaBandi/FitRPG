// Alles, was auf Canvas gezeichnet wird: Skelett, Zielkurve, Menüfiguren.
import { J } from './core/geometry.js';
import { bodyAt } from './core/demo.js';

export const TIER_COLOR = { Perfekt: '#ffc145', Stark: '#ff8a4c', Gut: '#f3d9c0', Treffer: '#c98f86' };
const INK = '#ffeed6';
export const GUIDE = 5000; // Millisekunden je Wiederholung in der Zielkurve

/** Passt die Auflösung an und liefert den Kontext in CSS-Pixeln. */
export function fit(canvas) {
  const dpr = Math.min(2, window.devicePixelRatio || 1), w = canvas.clientWidth, h = canvas.clientHeight;
  if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) { canvas.width = Math.round(w * dpr); canvas.height = Math.round(h * dpr); }
  const c = canvas.getContext('2d');
  c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, w, h);
  return { c, w, h };
}

const BONES = [[J.shL, J.shR], [J.hipL, J.hipR], [J.shL, J.hipL], [J.shR, J.hipR], [J.shL, J.elL], [J.elL, J.wrL], [J.shR, J.elR], [J.elR, J.wrR], [J.hipL, J.knL], [J.knL, J.anL], [J.hipR, J.knR], [J.knR, J.anR]];
const WORK = { squat: new Set([J.hipL, J.hipR, J.knL, J.knR, J.anL, J.anR]), pushup: new Set([J.shL, J.shR, J.elL, J.elR, J.wrL, J.wrR]) };

/** size: Breite und Höhe des Bilds, zu dem die Körperpunkte gehören */
export function skeleton(canvas, size, lm, { exercise, p, mirror }) {
  const { c, w, h } = fit(canvas);
  if (!lm || !size.width) return;
  const s = Math.min(w / size.width, h / size.height), vw = size.width * s, vh = size.height * s;
  const pt = i => { const x = mirror ? 1 - lm[i].x : lm[i].x; return [(w - vw) / 2 + x * vw, (h - vh) / 2 + lm[i].y * vh]; };
  const thick = Math.max(4, Math.min(w, h) * 0.014), glow = p >= 1 ? '#ffc145' : '#ff8a4c';
  c.lineCap = 'round';
  for (const [a, b] of BONES) {
    const seen = Math.min(lm[a].visibility ?? 1, lm[b].visibility ?? 1), work = WORK[exercise].has(a) && WORK[exercise].has(b);
    c.globalAlpha = seen > 0.5 ? 1 : 0.35;
    for (const [col, lw] of [['#2b0710', thick * 1.9], [work ? glow : INK, thick]]) { c.strokeStyle = col; c.lineWidth = lw; c.beginPath(); c.moveTo(...pt(a)); c.lineTo(...pt(b)); c.stroke(); }
  }
  for (const i of new Set(BONES.flat())) {
    c.globalAlpha = (lm[i].visibility ?? 1) > 0.5 ? 1 : 0.35;
    c.fillStyle = '#2b0710'; c.beginPath(); c.arc(...pt(i), thick * 1.35, 0, 7); c.fill();
    c.fillStyle = INK; c.beginPath(); c.arc(...pt(i), thick * 0.8, 0, 7); c.fill();
  }
  c.globalAlpha = 1;
}

export const ideal = (dt, period = GUIDE) => (dt < 0 || dt > period ? 0 : (1 - Math.cos(2 * Math.PI * dt / period)) / 2);

/** Laufende Spur: unten ist tief. Die helle Bahn ist das Ziel, die Linie bist du. */
export function track(canvas, { now, trace, repStart, hits, minDepth, full }) {
  const { c, w, h } = fit(canvas);
  const px = w / (w < 320 ? 5500 : 8000), nowX = w * 0.55, X = t => nowX + (t - now) * px;
  const top = 26, bot = h - 22 - (parseFloat(getComputedStyle(canvas).getPropertyValue('--b')) || 0), Y = p => top + Math.max(-0.08, Math.min(1.12, p)) * (bot - top);
  c.fillStyle = '#ffc1451f'; c.fillRect(0, Y(minDepth), w, Y(1) - Y(minDepth));
  c.font = '700 14px "Alegreya Sans",sans-serif'; c.fillStyle = '#e5b9a0'; c.textBaseline = 'middle';
  c.fillText('Treffer ab hier', 12, Y(minDepth) + 11);
  c.strokeStyle = '#ffc145'; c.lineWidth = 2; c.setLineDash([6, 6]); c.beginPath(); c.moveTo(0, Y(1)); c.lineTo(w, Y(1)); c.stroke(); c.setLineDash([]);
  c.fillText('Volle Tiefe', 12, Y(1) + 11);

  // Zielbahn: hängt an deinem Start, wartet sonst direkt rechts von der Jetzt-Linie.
  const from = repStart ?? now + 250;
  c.strokeStyle = '#ffeed6'; c.globalAlpha = 0.32; c.lineWidth = 20; c.lineCap = c.lineJoin = 'round'; c.beginPath();
  for (let dt = 0; dt <= GUIDE; dt += 60) { const x = X(from + dt), y = Y(ideal(dt)); dt ? c.lineTo(x, y) : c.moveTo(x, y); }
  c.stroke(); c.globalAlpha = 1;

  c.strokeStyle = '#ff8a4c'; c.lineWidth = 6; c.beginPath();
  let pen = false;
  for (const q of trace) { if (q.p === null) { pen = false; continue; } const x = X(q.t); if (x < -20) continue; pen ? c.lineTo(x, Y(q.p)) : c.moveTo(x, Y(q.p)); pen = true; }
  c.stroke();
  for (const q of hits) {
    const x = X(q.t); if (x < -40) continue;
    c.fillStyle = TIER_COLOR[q.tier] ?? '#c98f86'; c.font = '800 20px "Alegreya Sans",sans-serif'; c.textAlign = 'center'; c.fillText(q.label, x, 14); c.textAlign = 'start';
  }
  c.fillStyle = INK; c.fillRect(nowX - 1.5, 0, 3, h);
  const last = trace.at(-1);
  if (last && last.p !== null && now - last.t < 500) { c.beginPath(); c.arc(nowX, Y(last.p), 11, 0, 7); c.fill(); }
}

/** Kräftige Figur für das Menü. */
export function figure(canvas, exercise, depth, dark) {
  const { c, w, h } = fit(canvas);
  if (!w) return;
  const squat = exercise === 'squat', bend = squat ? 172 - depth * 87 : 165 - depth * 88, b = bodyAt(exercise, bend);
  const s = squat ? Math.min(h / 1.95, w / 1.15) : Math.min(w / 1.95, h / 1.1), ox = squat ? w * 0.52 : w / 2 + 0.56 * s, oy = squat ? h * 0.93 : h * 0.8;
  const P = p => [ox + p[0] * s, oy + p[1] * s];
  const body = dark ? '#4a0f1c' : '#e5b9a0', work = dark ? '#d9480f' : '#ff8a4c';
  c.lineCap = c.lineJoin = 'round';
  const limb = (pts, col, lw) => { c.strokeStyle = col; c.lineWidth = lw * s; c.beginPath(); pts.forEach((p, i) => (i ? c.lineTo(...P(p)) : c.moveTo(...P(p)))); c.stroke(); };
  c.fillStyle = dark ? '#e5b9a0' : '#7a2232'; c.fillRect(0, oy + (squat ? 0.06 : 0.05) * s, w, 0.05 * s);
  const foot = squat ? [b.an[0] + 0.2, b.an[1]] : [b.an[0] - 0.02, b.an[1] + 0.09];
  limb([b.hip, b.kn, b.an, foot], squat ? work : body, 0.13);
  limb([b.sh, b.hip], body, 0.23);
  limb([b.sh, b.el, b.wr], squat ? (dark ? '#2b0710' : '#ffeed6') : work, 0.095);
  c.fillStyle = body; c.beginPath(); c.arc(...P(b.nose), 0.13 * s, 0, 7); c.fill();
  for (const j of squat ? [b.hip, b.kn, b.an] : [b.sh, b.el, b.wr]) { c.fillStyle = dark ? '#fff6e8' : '#2b0710'; c.beginPath(); c.arc(...P(j), 0.035 * s, 0, 7); c.fill(); }
}
