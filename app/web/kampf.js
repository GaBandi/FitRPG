// Kamera, Erkennung, Ton und Stimme für den Kampf im Browser. Das Dart-Gegenstück ist lib/web/browser_bridge.dart.
// Die Pose-Erkennung kommt vom Kamera-Prototyp, neben dem diese Seite veröffentlicht wird.
import { createPose } from '../pose.js';

const video = Object.assign(document.createElement('video'), { muted: true, playsInline: true });
video.setAttribute('playsinline', '');
video.style.cssText = 'width:100%;height:100%;object-fit:fill;pointer-events:none';

let engine = null, stream = null, run = 0;

const stopStream = () => { stream?.getTracks().forEach(t => t.stop()); stream = null; };

async function openStream(kind) {
  const size = { width: { ideal: 1280 }, height: { ideal: 720 }, frameRate: { ideal: 30 } };
  const open = v => navigator.mediaDevices.getUserMedia({ audio: false, video: { ...size, ...v } });
  const first = await open({ facingMode: kind === 'front' ? 'user' : 'environment' });
  if (kind !== 'wide') return first;
  // Namen der Kameras gibt es erst nach der Freigabe, deshalb öffnen, suchen und wechseln.
  const wide = (await navigator.mediaDevices.enumerateDevices()).find(d => d.kind === 'videoinput' && /ultra/i.test(d.label));
  if (!wide || first.getVideoTracks()[0].getSettings().deviceId === wide.deviceId) return first;
  first.getTracks().forEach(t => t.stop());
  return open({ deviceId: { exact: wide.deviceId } }).catch(() => open({ facingMode: 'environment' }));
}

/** 33 Bildpunkte mit x, y, z, Sichtbarkeit, danach 33 Raumpunkte mit x, y, z. */
function pack({ lm, world }, mirror) {
  const out = new Float64Array(33 * 7);
  for (let i = 0; i < 33; i++) {
    out.set([mirror ? 1 - lm[i].x : lm[i].x, lm[i].y, lm[i].z, lm[i].visibility ?? 1], i * 4);
    out.set([mirror ? -world[i].x : world[i].x, world[i].y, world[i].z], 132 + i * 3);
  }
  return out;
}

async function open(kind, onFrame, onError) {
  const me = ++run;
  stopStream();
  if (!navigator.mediaDevices?.getUserMedia) throw new Error('NotAllowedError');
  let opened;
  try { opened = await openStream(kind); } catch (e) { throw new Error(e.name); }
  if (me !== run) { opened.getTracks().forEach(t => t.stop()); return; }
  stream = opened;
  const mirror = kind === 'front';
  video.style.transform = mirror ? 'scaleX(-1)' : '';
  video.srcObject = stream;
  await video.play();
  engine ??= await createPose({});
  if (me !== run) return;
  let last = -1;
  const step = () => {
    if (me !== run) return;
    try {
      const now = performance.now();
      if (video.readyState >= 2 && video.videoWidth && now > last) {
        last = now;
        const pose = engine.detect(video, now);
        onFrame(now, video.videoWidth / video.videoHeight, pose ? pack(pose, mirror) : null);
      }
    } catch (e) { console.error(e); close(); onError(); return; }
    next();
  };
  const next = () => (video.requestVideoFrameCallback ? video.requestVideoFrameCallback(step) : requestAnimationFrame(step));
  next();
}
function close() { run++; stopStream(); video.srcObject = null; }

// ---------- Ton ----------
let ctx, tone, toneGain, wake = null, active = false;

// Safari gibt Ton und Stimme nur direkt aus einem Tippen heraus frei.
function unlock() {
  try {
    if (navigator.audioSession) navigator.audioSession.type = 'playback'; // iPhone: auch im Lautlos-Modus hörbar
    ctx ??= new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state !== 'running') ctx.resume();
    if (!tone) {
      tone = ctx.createOscillator(); toneGain = ctx.createGain();
      tone.type = 'triangle'; toneGain.gain.value = 0;
      tone.connect(toneGain).connect(ctx.destination); tone.start();
      window.speechSynthesis?.speak(new SpeechSynthesisUtterance(''));
    }
  } catch (e) { console.warn('Kein Ton', e); }
}
for (const type of ['touchend', 'click']) window.addEventListener(type, unlock, { capture: true, passive: true });

function follow(depth, on) {
  if (!tone) return;
  if (on) tone.frequency.setTargetAtTime(560 - 340 * Math.max(0, Math.min(1.1, depth)), ctx.currentTime, 0.03);
  toneGain.gain.setTargetAtTime(on ? 0.09 : 0, ctx.currentTime, 0.05);
}
/** Flache Liste aus Tonhöhe, Beginn und Dauer je Ton. */
function play(notes) {
  if (!ctx) return;
  for (let i = 0; i < notes.length; i += 3) {
    const [f, at, dur] = notes.slice(i, i + 3), o = ctx.createOscillator(), g = ctx.createGain(), t = ctx.currentTime + at;
    o.frequency.value = f;
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.25, t + 0.015); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(ctx.destination); o.start(t); o.stop(t + dur + 0.05);
  }
}
function say(text) {
  const synth = window.speechSynthesis;
  if (!synth) return;
  synth.cancel();
  synth.speak(Object.assign(new SpeechSynthesisUtterance(text), { lang: 'de-DE' }));
}
async function keepAwake() { try { wake = await navigator.wakeLock?.request('screen'); } catch { /* dann eben nicht */ } }
function begin() { active = true; keepAwake(); }
function end() { active = false; follow(0, false); window.speechSynthesis?.cancel(); wake?.release?.(); wake = null; }
document.addEventListener('visibilitychange', () => {
  if (!document.hidden && active) { keepAwake(); if (stream) video.play().catch(() => {}); }
});

window.kampf = { video, open, close, begin, end, follow, play, say };
