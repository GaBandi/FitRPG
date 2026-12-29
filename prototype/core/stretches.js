// Was an jeder Dehnübung gemessen wird. Schwellen sind Startwerte und noch nicht mit echten Personen abgeglichen.
// Tiefe bringt nie Punkte: enter/stay sagen nur, ob die Position eingenommen ist.
import { J, tilt } from './geometry.js';

const DEG = 180 / Math.PI;
const seen = (b, joints) => Math.min(...joints.map(i => (b.inFrame(i) ? b.vis(i) : 0)));
/** Neigung mit Vorzeichen: 0 = b senkrecht unter a, positiv = b liegt weiter rechts im Bild. */
const swing = (a, b) => Math.atan2(b[0] - a[0], b[1] - a[1]) * DEG;
/** Rumpf im Bild: Länge und Hüftposition in Grad-ähnlichen Einheiten, damit auch ein Schritt als Unruhe gilt. */
function trunk(b) {
  const sh = b.mid2(J.shL, J.shR), hip = b.mid2(J.hipL, J.hipR), size = Math.hypot(sh[0] - hip[0], sh[1] - hip[1]) || 1;
  return { sh, hip, place: hip[0] / size * DEG, height: hip[1] / size * DEG };
}

export const STRETCHES = {
  sidebend: {
    id: 'sidebend', name: 'Seitbeuge', opposite: true, // die zweite Seite muss die andere Richtung sein
    measure(b) {
      const { sh, hip, place } = trunk(b);
      const lean = Math.atan2(sh[0] - hip[0], hip[1] - sh[1]) * DEG, bend = Math.abs(lean);
      const facing = Math.sign(b.p2(J.shL)[0] - b.p2(J.shR)[0]) || 1; // mit dem Rücken zur Kamera ist links und rechts vertauscht
      return {
        quality: seen(b, [J.shL, J.shR, J.hipL, J.hipR]), side: lean * facing > 0 ? 'links' : 'rechts',
        angleOk: b.yaw < 50, enter: bend >= 12 && bend < 75, stay: bend >= 8 && bend < 80, still: [lean, place],
      };
    },
    setup: 'Stell das Handy hochkant auf Hüfthöhe und dich mit dem Gesicht davor. Schultern und Hüfte müssen ins Bild. Streck einen Arm über den Kopf und neig dich zur anderen Seite, nur so weit, wie es angenehm zieht.',
    setupHint: 'Stell dich so hin, dass Schultern und Hüfte im Bild sind.',
    angleHint: 'Dreh dich mit dem Gesicht zur Kamera.',
    startHint: 'Arm über den Kopf und langsam zur Seite neigen.',
    switchHint: 'Jetzt zur anderen Seite neigen.',
  },
  lunge: {
    id: 'lunge', name: 'Hüftbeuger', opposite: false, // von der Seite verwechselt die Erkennung leicht linkes und rechtes Bein
    measure(b) {
      const { place, height } = trunk(b), legs = [[J.hipL, J.knL, J.anL, 'links'], [J.hipR, J.knR, J.anR, 'rechts']]
        .map(([h, k, a, side]) => ({ side, thigh: swing(b.p2(h), b.p2(k)), shin: tilt(b.p2(k), b.p2(a)) }));
      const [front, back] = legs[0].shin <= legs[1].shin ? legs : [legs[1], legs[0]]; // vorn steht der Unterschenkel aufrecht
      const dir = Math.sign(front.thigh) || 1, reach = front.thigh * dir, extend = -back.thigh * dir;
      const lean = tilt(b.mid2(J.shL, J.shR), b.mid2(J.hipL, J.hipR));
      return {
        // Der hintere Fuß darf fehlen, sein Unterschenkel liegt oft verdeckt am Boden.
        quality: seen(b, [J.hipL, J.hipR, J.knL, J.knR, front.side === 'links' ? J.anL : J.anR]), side: front.side,
        angleOk: b.yaw > 30, enter: reach >= 35 && extend >= 10 && lean < 35, stay: reach >= 28 && extend >= 5 && lean < 45,
        still: [front.thigh, back.thigh, place, height],
      };
    },
    setup: 'Stell das Handy hochkant auf Kniehöhe und dich seitlich davor, von der Schulter bis zu den Füßen im Bild. Mach einen großen Ausfallschritt, das hintere Knie darf auf den Boden. Schieb die Hüfte nach vorn, bis es angenehm zieht.',
    setupHint: 'Stell dich seitlich hin, Schultern bis Füße ins Bild.',
    angleHint: 'Dreh dich seitlich zur Kamera.',
    startHint: 'Großer Ausfallschritt, Hüfte nach vorn schieben.',
    switchHint: 'Seite wechseln: das andere Bein nach vorn.',
  },
};
