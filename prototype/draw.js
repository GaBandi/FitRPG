// Alles, was auf Canvas gezeichnet wird: Skelett, Zielkurve, Menüfiguren.
import { J } from './core/geometry.js';
import { bodyAt, stretchBody } from './core/demo.js';
import { breath } from './core/hold.js';
import { REP_MS, targetDepth } from './core/pacer.js';

export const TIER_COLOR = { Perfekt: '#ffc145', Stark: '#ff8a4c', Gut: '#f3d9c0', Treffer: '#c98f86' };
const INK = '#ffeed6';
const NIGHT = '#160308', DOWN = '#5cc8ff', UP = '#ffc94a';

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

const PACE = { ready: ['Bereit', '#e5b9a0'], soonDown: ['Gleich runter', DOWN], down: ['Runter', DOWN], soonUp: ['Gleich hoch', UP], up: ['Hoch!', UP] };

/** Zielkurve: läuft auf die feste Linie zu, Blau heißt runter, Gold heißt hoch. Der Ball bist du. */
export function track(canvas, { now, trace, pacer, hits, minDepth, large }) {
  const { c, w: full, h: all } = fit(canvas), css = getComputedStyle(canvas), safe = k => parseFloat(css.getPropertyValue(k)) || 0;
  const w = full - (large ? safe('--r') : 0), h = all - safe('--b');
  const head = large ? h * 0.24 : 40, ball = large ? w * 0.085 : 12, nowX = w * (large ? 0.27 : 0.3), px = (w - nowX) / (large ? 3600 : 5000);
  const top = head + ball * (large ? 1.3 : 1.8), bot = h - ball * 1.6;
  const X = t => nowX + (t - now) * px, Y = p => top + Math.max(-0.08, Math.min(1.08, p)) * (bot - top);
  const last = trace.at(-1), p = last && now - last.t < 500 ? last.p : null;

  c.fillStyle = INK; c.globalAlpha = p >= 1 ? 0.3 : 0.1; c.fillRect(0, Y(minDepth), full, all);
  c.globalAlpha = 0.6; c.fillRect(0, Y(1) - 1, full, 2); c.globalAlpha = 1;

  c.lineCap = c.lineJoin = 'round';
  const way = (start, from, color) => {
    c.strokeStyle = color; c.lineWidth = ball * 1.7; c.beginPath();
    for (let i = 0; i <= 32; i++) { const ms = from + REP_MS / 2 * i / 32; c.lineTo(X(start + ms), Y(targetDepth(ms))); }
    c.stroke();
  };
  const arrow = (t, depth, dir) => {
    const x = X(t), y = Y(depth), r = ball * 0.55;
    c.fillStyle = NIGHT; c.beginPath(); c.moveTo(x - r, y - r * 0.6 * dir); c.lineTo(x + r, y - r * 0.6 * dir); c.lineTo(x, y + r * 0.8 * dir); c.fill();
  };
  if (pacer.running) for (const start of [pacer.start, pacer.next]) {
    way(start, 0, DOWN); way(start, REP_MS / 2, UP); arrow(start, 0, 1); arrow(start + REP_MS / 2, 1, -1);
  }

  c.strokeStyle = INK; c.lineWidth = ball * 0.4; c.beginPath();
  let pen = false;
  for (const q of trace) { if (q.p === null) { pen = false; continue; } pen ? c.lineTo(X(q.t), Y(q.p)) : c.moveTo(X(q.t), Y(q.p)); pen = true; }
  c.stroke();
  c.fillStyle = INK; c.fillRect(nowX - 2, head, 4, all - head);
  if (p !== null) {
    c.fillStyle = NIGHT; c.beginPath(); c.arc(nowX, Y(p), ball * 1.25, 0, 7); c.fill();
    c.fillStyle = INK; c.beginPath(); c.arc(nowX, Y(p), ball, 0, 7); c.fill();
  }
  c.textAlign = 'center'; c.textBaseline = 'middle';
  for (const q of hits) { c.fillStyle = TIER_COLOR[q.tier] ?? '#c98f86'; c.font = '800 20px "Alegreya Sans",sans-serif'; c.fillText(q.label, X(q.t), head + 14); }

  // Kopf: die Ansage und ein Balken, der bis zum nächsten Wechsel abläuft
  if (pacer.pace) {
    const [word, color] = PACE[pacer.pace], go = pacer.pace === 'down' || pacer.pace === 'up', bar = head * 0.16;
    c.fillStyle = go ? color : NIGHT; c.fillRect(0, 0, full, head);
    c.fillStyle = go ? INK : color; c.fillRect(0, head - bar, w * pacer.left, bar);
    const font = k => `800 ${(head - bar) * 0.86 * k}px "Alegreya Sans",sans-serif`;
    c.font = font(1); c.font = font(Math.min(1, (w - 20) / c.measureText(word).width));
    c.fillStyle = go ? NIGHT : color; c.fillText(word, w / 2, (head - bar) / 2 + 2);
  }
  c.textAlign = 'start';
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
