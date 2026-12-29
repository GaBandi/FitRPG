// Große Bilder: die Landkarte des Tals und das Gym.
import { readFileSync } from 'node:fs';
import { kit, INK } from './sprites.mjs';
const { p, f, l, c, dot, e, g, glow, flame, skull } = kit;

const area = JSON.parse(readFileSync(new URL('../../../content/data/area_eschental.json', import.meta.url)));
export const W = 1000, H = 1250;
// Gleiche Rechnung wie mapPoint und routePath in lib/features/world/map_painter.dart.
const at = Object.fromEntries(area.places.map(q => [q.id, [W * (.06 + .86 * q.map[0] / 100), H * (.04 + .84 * q.map[1] / 100)]]));
const roads = area.routes.flatMap(r => {
  const a = at[r.from], b = at[r.to], d = [b[0] - a[0], b[1] - a[1]], s = [-d[1] * .16, d[0] * .16];
  const q = [a, [a[0] + d[0] / 3 + s[0], a[1] + d[1] / 3 + s[1]], [a[0] + d[0] * 2 / 3 - s[0], a[1] + d[1] * 2 / 3 - s[1]], b];
  return Array.from({ length: 25 }, (_, i) => { const t = i / 24, u = 1 - t; return [0, 1].map(k => u ** 3 * q[0][k] + 3 * u * u * t * q[1][k] + 3 * u * t * t * q[2][k] + t ** 3 * q[3][k]); });
});
let seed = 7;
const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
const river = 'M596 330C560 400 640 420 610 480C580 530 690 560 700 640C706 720 610 760 640 850C664 920 780 900 860 960C930 1010 960 1060 1040 1080';
const riverPts = [[596, 330], [590, 400], [615, 450], [600, 510], [650, 560], [695, 620], [690, 700], [645, 770], [635, 850], [690, 900], [780, 920], [860, 960], [940, 1030], [1000, 1070]];
const near = (x, y, pts, r) => pts.some(q => Math.hypot(q[0] - x, q[1] - y) < r);
const free = (x, y) => !near(x, y, roads, 34) && !near(x, y, riverPts, 52) && !Object.values(at).some(q => Math.abs(q[0] - x) < 112 && y > q[1] - 95 && y < q[1] + 95);

const fir = (x, y, s, k) => {
  const a = ['#273f35', '#2f4a3c', '#213632'][k];
  return `<g transform="translate(${x} ${y}) scale(${s})" stroke-width="5">` + l('M0 0V14', INK, 10)
    + ['M-24 2L0 -34L24 2Z', 'M-19 -18L0 -50L19 -18Z', 'M-13 -38L0 -66L13 -38Z'].map(d => p(d, a) + f(d.replace(/M(\S+) (\S+)L0/, 'M4 $2L0'), INK, .25)).join('') + '</g>';
};
const dead = (x, y, s) => g(`translate(${x} ${y}) scale(${s})`, l('M0 10V-22L-16 -50M0 -12L20 -36L18 -56M0 -22L6 -60', INK, 11) + l('M0 8V-22L-16 -50M0 -12L20 -36L18 -56M0 -22L6 -60', '#535559', 4));
const peak = (x, y, s, k) => g(`translate(${x} ${y}) scale(${s})`, f('M-92 60L-40 -34L-20 -14L10 -90L44 -22L58 -34L100 60Q4 84 -92 60Z', ['#4f535b', '#5b5f68', '#44474f'][k]) + p('M-92 60L-40 -34L-20 -14L10 -90L44 -22L58 -34L100 60')
  + f('M10 -90L44 -22L58 -34L100 60Q70 70 36 72L22 0Z', INK, .3) + p('M10 -90L34 -42L20 -50L8 -34L-6 -50Z', '#d3d5da') + l('M-50 26L-34 4M56 28L48 10', INK, 5));
const rock = (x, y, s) => g(`translate(${x} ${y}) scale(${s})`, p('M-24 12L-16 -12L4 -20L22 -4L26 12Z', '#63666c') + f('M4 -20L22 -4L26 12H8Z', INK, .3));
const grave = (x, y) => g(`translate(${x} ${y})`, p('M-11 14V-8a11 11 0 0 1 22 0V14Z', '#797c83') + l('M0 -8V6M-5 -3H5', INK, 4));

export function map() {
  let s = `<defs><linearGradient id="land" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d2026"/><stop offset=".36" stop-color="#2b2f36"/><stop offset=".5" stop-color="#38443b"/><stop offset="1" stop-color="#29332d"/></linearGradient>
  <radialGradient id="blood"><stop stop-color="#ff5a24" stop-opacity=".62"/><stop offset="1" stop-color="#ff5a24" stop-opacity="0"/></radialGradient><radialGradient id="dark" r=".78"><stop offset=".55" stop-color="#0b0c0e" stop-opacity="0"/><stop offset="1" stop-color="#0b0c0e" stop-opacity=".62"/></radialGradient></defs>
  <rect width="${W}" height="${H}" fill="url(#land)"/>`;
  // Fahles Gras, Äcker am Dorf, Sumpf
  for (let i = 0; i < 34; i++) { const x = rnd() * W, y = 480 + rnd() * 760; s += `<ellipse cx="${x}" cy="${y}" rx="${50 + rnd() * 90}" ry="${14 + rnd() * 22}" fill="${rnd() > .5 ? '#445640' : '#212b1f'}" opacity=".38"/>`; }
  s += g('translate(60 706) rotate(-12)', ['#6a5a35', '#4f4a2c', '#75633a'].map((q, i) => p(`M${i * 34} 0h34v62h-34Z`, q) + l(`M${i * 34 + 11} 8v46M${i * 34 + 23} 8v46`, INK, 2.5)).join(''));
  s += p('M330 1010C330 930 420 920 480 926C580 930 640 980 610 1040C580 1096 380 1100 330 1010Z', '#1d4340') + f('M380 1040C440 1066 530 1066 570 1030C530 1052 440 1052 380 1040Z', '#548779', .6) + f('M362 984C390 958 420 952 450 952C420 962 390 974 362 984Z', '#548779', .45);
  for (const [x, y] of [[352, 1052], [372, 1066], [596, 1012], [580, 1064], [346, 968], [556, 948]]) s += l(`M${x} ${y}v-30M${x + 10} ${y + 2}v-22`, INK, 5) + l(`M${x} ${y - 20}v-12`, INK, 13) + l(`M${x} ${y - 20}v-12`, '#8a5a36', 6);
  // Berge von hinten nach vorn
  for (const [x, y, z, k] of [[70, 116, 1, 2], [230, 122, 1.15, 0], [420, 126, 1.2, 2], [600, 114, 1.1, 0], [960, 120, 1.1, 2], [150, 200, 1.25, 1], [340, 210, 1.35, 0], [545, 200, 1.15, 1], [680, 190, .8, 2], [60, 330, 1, 0], [230, 350, 1.05, 1], [400, 330, .85, 2], [640, 290, .75, 1], [940, 330, 1.1, 0], [900, 470, .8, 1], [380, 460, .6, 0]]) s += peak(x, y, z, k);
  // Fluss aus den Bergen
  s += l(river, INK, 46) + l(river, '#253c4f', 34) + l(river, '#365a75', 20) + l('M604 440C592 500 640 530 672 570M690 690C670 760 634 780 640 830M740 910C790 920 830 936 860 962', '#8fb4c9', 4);
  // Schlucht, Felsen, Gräber an der Kapelle
  for (const [x, y, z] of [[396, 700, 1.5], [420, 660, 1.1], [588, 690, 1.3], [570, 800, 1.2], [400, 790, 1.2], [440, 420, 1.1], [618, 404, .8], [860, 420, 1.2], [690, 420, 1], [930, 240, 1.1], [735, 220, 1]]) s += rock(x, y, z);
  for (const [x, y] of [[902, 800], [930, 830], [896, 850], [716, 836]]) s += grave(x, y);
  // Wald: außen dicht, an Orten, Wegen und Fluss frei
  const trees = [];
  for (let i = 0; i < 2600 && trees.length < 150; i++) {
    const x = 10 + rnd() * 980, y = 470 + rnd() * 770, edge = Math.min(x, W - x, H - y) < 130;
    if (!free(x, y) || near(x, y, trees, edge ? 32 : 44) || (x > 300 && x < 650 && y > 890 && y < 1130) || (x < 190 && y > 660 && y < 800)) continue;
    if (!edge && rnd() > .55) continue;
    trees.push([x, y, .72 + rnd() * .42, Math.floor(rnd() * 3), rnd() < .13]);
  }
  for (const [x, y, z, k, d] of trees.sort((a, b) => a[1] - b[1])) s += d ? dead(x, y, z) : fir(x, y, z, k);
  // Glutschein über der Festung, Nebel, dunkler Rand
  s += `<ellipse cx="834" cy="150" rx="170" ry="140" fill="url(#blood)"/>` + `<g filter="url(#fog)">` + [[180, 430, 300, 26], [760, 520, 260, 24], [470, 1090, 340, 30], [860, 860, 240, 30], [120, 1130, 260, 34], [420, 300, 300, 22]].map(([x, y, a, b]) => `<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="#cbced6" opacity=".3"/>`).join('') + '</g>';
  return s + `<rect width="${W}" height="${H}" fill="url(#dark)"/>`;
}

/** Schmiede und Kraftraum in einem, 1000 × 400. */
export function gym() {
  let s = `<defs><linearGradient id="wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#131417"/><stop offset="1" stop-color="#2a2d34"/></linearGradient><radialGradient id="heat"><stop stop-color="#ff7a3c" stop-opacity=".5"/><stop offset="1" stop-color="#ff7a3c" stop-opacity="0"/></radialGradient>
  <linearGradient id="fire" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5a1c0c"/><stop offset=".55" stop-color="#f0602a"/><stop offset="1" stop-color="#ffc94a"/></linearGradient></defs><rect width="1000" height="400" fill="url(#wall)"/>`;
  for (let r = 0; r < 7; r++) for (let i = -1; i < 9; i++) if (rnd() > .45) s += `<rect x="${i * 130 + (r % 2) * 65 + 5}" y="${r * 46 + 5}" width="120" height="36" rx="8" fill="${rnd() > .5 ? '#3a3e47' : '#1c1e23'}" opacity=".5"/>`;
  s += `<ellipse cx="500" cy="230" rx="430" ry="230" fill="url(#heat)"/><rect y="300" width="1000" height="100" fill="#17181c"/>` + l('M0 300H1000', INK, 7);
  // Schmiedefeuer im Torbogen, davor das Fallgitter
  s += p('M396 302V122a104 104 0 0 1 208 0V302Z', '#454954') + p('M420 302V124a80 80 0 0 1 160 0V302Z', 'url(#fire)') + [['#f98a34', 0, 1], ['#ffc94a', 22, .7], ['#fff0c0', 40, .36]].map(([col, y, z]) => f(`M430 302C424 262 452 256 448 214C470 232 474 244 476 258C486 238 480 196 504 168C508 204 532 220 528 256C538 246 538 230 536 218C566 240 576 270 570 302Z`, col).replace('<path', `<path transform="translate(${500 * (1 - z)} ${302 * (1 - z)}) scale(${z})"`)).join('')
    + l('M460 58V120M500 46V128M540 58V120M424 96H576', INK, 13) + l('M460 58V120M500 46V128M540 58V120M424 96H576', '#6d7380', 6);
  // Schilde an der Wand, einer mit Hantel
  const shield = (x, y, z) => g(`translate(${x} ${y}) scale(${z})`, p('M-44 -50H44V4C44 36 20 52 0 62C-20 52 -44 36 -44 4Z', '#5b606c') + p('M-32 -38H32V4C32 28 14 40 0 48C-14 40 -32 28 -32 4Z', '#2a2d34') + l('M-18 0H18', '#ff7a3c', 6) + l('M-18 -12V12M18 -12V12', '#ff7a3c', 9));
  s += shield(180, 84, .95) + shield(690, 96, .8);
  // Hantelständer mit Langhantel
  const plate = (x, h, col) => p(`M${x} ${190 - h}h20v${2 * h}h-20Z`, col);
  s += p('M96 180H114V340H96ZM246 180H264V340H246Z', '#5b606c') + p('M80 336H280V352H80Z', '#3a3e47') + l('M20 190H340', INK, 17) + l('M20 190H340', '#c9ced8', 8) + plate(44, 58, '#e8602c') + plate(68, 42, '#454954') + plate(272, 42, '#454954') + plate(296, 58, '#e8602c');
  // Kugelhanteln und Sandsack
  const bell = (x, y, z, col) => g(`translate(${x} ${y}) scale(${z})`, l('M-22 -40C-30 -84 30 -84 22 -40', INK, 22) + l('M-22 -40C-30 -84 30 -84 22 -40', '#8d919c', 11) + c(0, 0, 44, col)) + skull(x, y, .6 * z);
  s += bell(400, 336, .8, '#454954') + bell(620, 340, .95, '#5b606c') + l('M840 0V80', INK, 9) + p('M796 84C800 66 880 66 884 84V290C880 316 800 316 796 290Z', '#a8431f') + f('M850 72C876 74 884 80 884 84V290C882 306 862 310 846 310C862 240 862 140 850 72Z', INK, .3) + l('M796 130H884M796 250H884', INK, 7) + skull(836, 190, .9);
  s += c(938, 312, 40, '#454954') + c(938, 312, 26, '#30333b') + c(938, 312, 10, '#8d919c');
  return s + `<rect width="1000" height="400" fill="url(#fade)"/><defs><linearGradient id="fade" x1="0" y1="0" x2="0" y2="1"><stop offset=".7" stop-color="#101114" stop-opacity="0"/><stop offset="1" stop-color="#101114"/></linearGradient></defs>`;
}
