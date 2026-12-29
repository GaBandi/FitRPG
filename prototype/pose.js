// Pose-Erkennung: kapselt MediaPipe, damit der Rest der App nur Körperpunkte sieht.
import { PoseLandmarker } from './vendor/vision_bundle.js';

const base = new URL('./vendor/', import.meta.url).href;

async function loadBytes(url, onProgress, from, to) {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url}: HTTP ${res.status}`);
  const total = Number(res.headers.get('content-length')) || 0;
  const reader = res.body.getReader();
  const parts = []; let got = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    parts.push(value); got += value.length;
    // Komprimierte Antworten nennen keine Länge, dann nähert sich der Balken nur an.
    onProgress(from + (to - from) * (total ? Math.min(1, got / total) : 1 - Math.exp(-got / 8e6)));
  }
  const out = new Uint8Array(got); let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
}

/** Erstellt den Erkenner. Fällt von GPU auf CPU zurück, wenn die GPU nicht mitspielt. */
export async function createPose({ model = 'full', delegate = 'GPU', onProgress = () => {} } = {}) {
  const wasm = await loadBytes(base + 'vision_wasm_internal.wasm', onProgress, 0, 0.6);
  const packed = JSON.parse(new TextDecoder().decode(await loadBytes(base + `pose_${model}.json`, onProgress, 0.6, 0.95)));
  const text = atob(packed.base64), modelBytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) modelBytes[i] = text.charCodeAt(i);
  const wasmUrl = URL.createObjectURL(new Blob([wasm], { type: 'application/wasm' }));
  const fileset = { wasmLoaderPath: base + 'vision_wasm_internal.js', wasmBinaryPath: wasmUrl };
  const make = d => PoseLandmarker.createFromOptions(fileset, {
    baseOptions: { modelAssetBuffer: modelBytes.slice(), delegate: d },
    runningMode: 'VIDEO', numPoses: 1,
    minPoseDetectionConfidence: 0.5, minPosePresenceConfidence: 0.5, minTrackingConfidence: 0.5,
  });
  let landmarker, used = delegate;
  try { landmarker = await make(delegate); }
  catch (e) {
    if (delegate === 'CPU') throw e;
    console.warn('GPU nicht nutzbar, wechsle auf CPU', e);
    used = 'CPU'; landmarker = await make('CPU');
  }
  onProgress(1);
  let last = 0;
  return {
    delegate: used, model,
    /** @returns {{lm: Array, world: Array} | null} */
    detect(source, tMs) {
      const t = Math.max(last + 1, Math.round(tMs)); last = t; // MediaPipe verlangt steigende Zeitstempel
      const r = landmarker.detectForVideo(source, t);
      return r.landmarks?.length ? { lm: r.landmarks[0], world: r.worldLandmarks[0] } : null;
    },
    close() { landmarker.close(); URL.revokeObjectURL(wasmUrl); },
  };
}
