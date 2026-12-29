// Bildlage: welche Seite des Kamerabilds oben ist und wie die Oberfläche dazu gedreht wird.
// Ist die Bildschirmdrehung am Handy gesperrt, liefert die Kamera ein liegendes Bild. Dann dreht die App
// Bild und Oberfläche selbst, sonst erkennt sie niemanden.
import { J } from './core/geometry.js';

const norm = a => ((a % 360) + 360) % 360;
/** Drehung des Rohbilds im Uhrzeigersinn, passend zur Oberfläche. Die Frontkamera ist ungespiegelt, also andersherum. */
export const imageTurn = (ui, mirror) => norm(mirror ? ui : -ui);

/** Zeichnet das Kamerabild aufrecht auf eine Leinwand. */
export function drawUpright(canvas, video, turn) {
  const vw = video.videoWidth, vh = video.videoHeight, side = turn % 180 !== 0, w = side ? vh : vw, h = side ? vw : vh;
  if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
  const c = canvas.getContext('2d');
  c.setTransform(1, 0, 0, 1, w / 2, h / 2); c.rotate(turn * Math.PI / 180);
  c.drawImage(video, -vw / 2, -vh / 2);
}

/**
 * In der Stützposition zeigen die Arme immer zum Boden. Liefert, wie weit das Bild noch gedreht werden muss,
 * damit das stimmt (0, 90, 180, 270), oder null, wenn die Arme nichts Klares verraten.
 */
export function missingTurn(lm, aspect) {
  const arms = [[J.shL, J.elL, J.wrL], [J.shR, J.elR, J.wrR]].filter(a => a.every(i => (lm[i].visibility ?? 1) > 0.6));
  if (!arms.length) return null;
  const turns = arms.map(([s, e, w]) => {
    const d = (a, b) => [(lm[b].x - lm[a].x) * aspect, lm[b].y - lm[a].y], v = d(s, w), n = Math.hypot(...v);
    if (n < 0.12 || n < 0.9 * (Math.hypot(...d(s, e)) + Math.hypot(...d(e, w)))) return null; // nur gestreckte Arme
    if (Math.max(Math.abs(v[0]), Math.abs(v[1])) < 0.85 * n) return null;
    return Math.abs(v[1]) > Math.abs(v[0]) ? (v[1] > 0 ? 0 : 180) : v[0] > 0 ? 90 : 270;
  });
  return turns.every(t => t === turns[0]) ? turns[0] : null;
}
/** Neue Lage der Oberfläche nach missingTurn. Kopfüber (180) gibt es bei Handys nicht, dann null. */
export function correctedTurn(ui, mirror, missing) {
  const next = imageTurn(imageTurn(ui, mirror) + missing, mirror);
  return next === 180 ? null : next;
}
