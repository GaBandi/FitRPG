// Alles, was auf Canvas gezeichnet wird: Skelett, Zielkurve, Menüfiguren.
import { J } from './core/geometry.js';
import { bodyAt, stretchBody } from './core/demo.js';
import { breath } from './core/hold.js';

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
const WORK = { squat: new Set([J.hipL, J.hipR, J.knL, J.knR, J.anL, J.anR]), pushup: new Set([J.shL, J.shR, J.elL, J.elR, J.wrL, J.wrR]),
  sidebend: new Set([J.shL, J.shR, J.hipL, J.hipR]), lunge: new Set([J.hipL, J.hipR, J.knL, J.knR]) };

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
  const px = w / 8000, nowX = w * 0.55, X = t => nowX + (t - now) * px;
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

/** Was gerade zu tun ist: runter, bis die volle Tiefe erreicht ist oder die Zielbewegung umkehrt, dann hoch. */
export function callout({ now, trace, repStart }) {
  const last = trace.at(-1);
  if (!last || last.p === null) return '';
  if (last.p >= 1) return 'Hoch!';
  if (repStart === null) return 'Runter';
  let max = 0;
  for (const q of trace) if (q.t >= repStart && q.p !== null) max = Math.max(max, q.p);
  return max >= 1 || last.p < max - 0.15 || now - repStart > GUIDE / 2 ? 'Hoch!' : 'Runter';
}

/** Große Tiefenanzeige fürs Querformat, lesbar vom Boden aus: Ball bist du, Ring ist das Zieltempo. */
export function gauge(canvas, { now, trace, repStart, minDepth }) {
  const { c, w, h } = fit(canvas), css = getComputedStyle(canvas), safe = k => parseFloat(css.getPropertyValue(k)) || 0;
  const R = Math.max(24, Math.min(32, h * 0.085)), top = safe('--t') + R + 10, bot = h - safe('--b') - R - 10;
  const x = 16, bw = 2 * R + 22, mid = x + bw / 2, right = x + bw + 14, textW = w - safe('--r') - right - 8;
  const Y = p => top + Math.max(-0.1, Math.min(1.1, p)) * (bot - top);
  const last = trace.at(-1), p = last && last.p !== null && now - last.t < 500 ? last.p : null, full = p !== null && p >= 1;
  if (full) { c.fillStyle = '#ffc145'; c.fillRect(0, 0, w, h); }
  const ink = full ? '#2b0710' : INK;

  c.save(); c.beginPath(); c.roundRect(x, top - R - 4, bw, bot - top + 2 * R + 8, bw / 2); c.clip();
  c.fillStyle = full ? '#2b071033' : '#160308'; c.fillRect(x, 0, bw, h);
  c.fillStyle = full ? '#ffeed6' : '#ffc14599'; c.fillRect(x, Y(minDepth), bw, h);
  if (p !== null && !full) { c.fillStyle = '#ff8a4c'; c.fillRect(x, 0, bw, Y(p)); }
  c.restore();
  c.fillStyle = full ? '#2b0710' : '#ffc145'; c.fillRect(x - 8, Y(1) - 4, w - x, 8); // volle Tiefe

  c.textBaseline = 'middle'; c.fillStyle = ink;
  const text = (s, y, size, font) => { c.font = `800 ${size}px ${font}`; const k = Math.min(1, textW / c.measureText(s).width); c.font = `800 ${size * k}px ${font}`; c.fillText(s, right, y); };
  text(callout({ now, trace, repStart }), (Y(0) + Y(minDepth)) / 2, 64, '"Grenze",serif');
  text('Treffer', (Y(minDepth) + Y(1)) / 2, 26, '"Alegreya Sans",sans-serif');

  // Ring für das Zieltempo, Ball für die eigene Tiefe
  if (p !== null) {
    c.strokeStyle = ink; c.lineWidth = 7; c.beginPath(); c.arc(mid, Y(repStart === null ? 0 : ideal(now - repStart)), R + 4, 0, 7); c.stroke();
    c.fillStyle = INK; c.strokeStyle = '#2b0710'; c.lineWidth = 4; c.beginPath(); c.arc(mid, Y(p), R - 4, 0, 7); c.fill(); c.stroke();
  }
}

/** Haltekreis: füllt sich nur beim ruhigen Halten. Die Fläche innen wächst beim Einatmen. */
export function holdRing(canvas, { held, total, active }) {
  const { c, w, h } = fit(canvas), css = getComputedStyle(canvas), safe = k => parseFloat(css.getPropertyValue(k)) || 0;
  const wide = h > w * 1.2, right = wide ? safe('--r') : 0, bottom = safe('--b');
  const lw = 22, r = Math.max(40, Math.min(w - right, h - bottom) / 2 - lw / 2 - 12), x = (w - right) / 2, y = (h - bottom) / 2;
  const { inhale, full } = breath(held), word = active ? (inhale ? 'Einatmen' : 'Ausatmen') : held ? 'Wartet' : '';
  c.lineCap = 'round'; c.lineWidth = lw; c.strokeStyle = '#160308';
  c.beginPath(); c.arc(x, y, r, 0, 7); c.stroke();
  if (active) { c.fillStyle = '#7a2232'; c.beginPath(); c.arc(x, y, (r - lw / 2 - 4) * (0.6 + 0.4 * full), 0, 7); c.fill(); }
  if (held) { c.strokeStyle = active ? '#ffc145' : '#e5b9a0'; c.beginPath(); c.arc(x, y, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, held / total)); c.stroke(); }
  c.fillStyle = INK; c.textAlign = 'center'; c.textBaseline = 'middle';
  c.font = `800 ${r}px "Grenze",serif`; c.fillText(String(Math.ceil((total - held) / 1000)), x, y - r * 0.1);
  c.font = `800 ${r * 0.24}px "Alegreya Sans",sans-serif`; c.fillText(word, x, y + r * 0.5);
  c.textAlign = 'start';
}

/** Dehnfigur für das Menü: Seitbeuge von vorn, Hüftbeuger von der Seite. */
function stretchFigure({ c, w, h }, id, depth, dark) {
  const b = stretchBody(id, depth), side = id === 'lunge', s = side ? Math.min(h / 1.5, w / 1.42) : Math.min(h / 2.3, w / 1.15);
  const ox = w / 2 - (side ? 0.03 * s : 0), oy = h * 0.93, P = p => [ox + p[0] * s, oy + p[1] * s];
  const body = dark ? '#4a0f1c' : '#e5b9a0', work = dark ? '#d9480f' : '#ff8a4c', mid = (p, q) => [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2];
  c.lineCap = c.lineJoin = 'round';
  const limb = (pts, col, lw) => { c.strokeStyle = col; c.lineWidth = lw * s; c.beginPath(); pts.forEach((p, i) => (i ? c.lineTo(...P(p)) : c.moveTo(...P(p)))); c.stroke(); };
  c.fillStyle = dark ? '#e5b9a0' : '#7a2232'; c.fillRect(0, oy + 0.06 * s, w, 0.05 * s);
  if (side) {
    limb([b.hipR, b.knR, b.anR], work, 0.13); limb([b.hipL, b.knL, b.anL, [b.anL[0] + 0.17, b.anL[1]]], body, 0.13);
    limb([b.shL, b.hipL], body, 0.23); limb([b.shL, b.elL, b.wrL], dark ? '#2b0710' : '#ffeed6', 0.095);
  } else {
    for (const k of ['L', 'R']) limb([b['hip' + k], b['kn' + k], b['an' + k]], body, 0.13);
    limb([mid(b.shL, b.shR), mid(b.hipL, b.hipR)], work, 0.3);
    limb([b.shL, b.shR], work, 0.12);
    for (const k of ['L', 'R']) limb([b['sh' + k], b['el' + k], b['wr' + k]], dark ? '#2b0710' : '#ffeed6', 0.095);
  }
  c.fillStyle = body; c.beginPath(); c.arc(...P(b.nose), 0.13 * s, 0, 7); c.fill();
}

/** Kräftige Figur für das Menü. */
export function figure(canvas, exercise, depth, dark) {
  const view = fit(canvas), { c, w, h } = view;
  if (!w) return;
  if (exercise === 'sidebend' || exercise === 'lunge') return stretchFigure(view, exercise, depth, dark);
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
