// Zeichnet Körperpunkte als Zahlen auf (kein Bild) und speichert sie nur nach einem Tippen.
import { J } from './core/geometry.js';
export const JOINTS = Object.values(J);
const STEP = 80, CHUNK = 450; // rund 12 Bilder je Sekunde, Stücke unter der Dokumentgrenze von 256 KiB

export class Recorder {
  constructor() { this.frames = []; this.last = -1e9; }
  add(t, pose, aspect) {
    if (t - this.last < STEP || this.frames.length > 6000) return;
    this.last = t; this.t0 ??= t; this.aspect = aspect;
    const row = [Math.round(t - this.t0)];
    if (pose) for (const i of JOINTS) {
      const a = pose.lm[i], b = pose.world[i];
      row.push(Math.round(a.x * 1000), Math.round(a.y * 1000), Math.round((a.visibility ?? 1) * 100), Math.round(b.x * 1000), Math.round(b.y * 1000), Math.round(b.z * 1000));
    }
    this.frames.push(row);
  }
  async save(meta) {
    const db = await window.claude?.use?.('db');
    if (!db) throw new Error('unavailable');
    const doc = db.collection('saetze').doc(), parts = Math.ceil(this.frames.length / CHUNK);
    for (let i = 0; i < parts; i++) await doc.collection('teile').doc(String(i).padStart(3, '0')).set({ i, frames: JSON.stringify(this.frames.slice(i * CHUNK, (i + 1) * CHUNK)) });
    await doc.set({ ...meta, format: 1, joints: JOINTS, aspect: this.aspect, parts, savedAt: new Date().toISOString() });
  }
}
