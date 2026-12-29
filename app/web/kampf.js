// Kamera, Erkennung, Ton und Stimme für den Kampf im Browser. Das Dart-Gegenstück ist lib/web/browser_bridge.dart.
// Die Pose-Erkennung kommt vom Kamera-Prototyp, neben dem diese Seite veröffentlicht wird.
import { createPose } from '../pose.js';
import { imageTurn, drawUpright } from '../view.js';

const video = Object.assign(document.createElement('video'), { muted: true, playsInline: true });
video.setAttribute('playsinline', '');
// Liegt das Handy quer und ist die Bildschirmdrehung gesperrt, kommt das Bild liegend an.
// Dann verdeckt eine Leinwand mit dem aufrechten Bild das Video.
const upright = document.createElement('canvas'), view = document.createElement('div');
view.style.cssText = 'position:relative;width:100%;height:100%;pointer-events:none';
for (const e of [video, upright]) e.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;object-fit:fill';
upright.style.display = 'none';
view.append(video, upright);
let uiTurn = 0;

let engine = null, stream = null, run = 0;

const stopStream = () => { stream?.getTracks().forEach(t => t.stop()); stream = null; };

async function openStream(kind) {
  // 4:3 nutzt den ganzen Sensor, 16:9 schneidet an der kurzen Seite ab.
  const size = { width: { ideal: 640 }, height: { ideal: 480 }, frameRate: { ideal: 30 } };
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
  view.style.transform = mirror ? 'scaleX(-1)' : '';
  document.body.classList.add('camera');
  video.srcObject = stream;
  await video.play();
  engine ??= await createPose({});
  if (me !== run) return;
  let last = -1, loop = 0, alive = performance.now(), tries = 0, busy = false;
  const fail = e => { console.error(e); close(); onError(); };
  // Jeder Start bekommt eine Nummer, damit nach einem Neustart nie zwei Schleifen laufen.
  const watch = () => {
    const mine = ++loop;
    const step = () => {
      if (me !== run || mine !== loop) return;
      try {
        const now = performance.now();
        if (video.readyState >= 2 && video.videoWidth && now > last) {
          last = now;
          const turned = uiTurn !== 0 && video.videoHeight > video.videoWidth;
          if (turned) drawUpright(upright, video, imageTurn(uiTurn, mirror));
          upright.style.display = turned ? '' : 'none';
          const pose = engine.detect(turned ? upright : video, now);
          onFrame(now, turned ? upright.width / upright.height : video.videoWidth / video.videoHeight, pose ? pack(pose, mirror) : null);
          alive = performance.now(); tries = 0;
        }
      } catch (e) { fail(e); return; }
      next();
    };
    const next = () => (video.requestVideoFrameCallback ? video.requestVideoFrameCallback(step) : requestAnimationFrame(step));
    next();
  };
  // Safari hält das Kamerabild manchmal an, ohne einen Fehler zu melden, etwa nach einem Anruf.
  // Dann erst weiterspielen und, wenn das nicht reicht, die Kamera neu öffnen.
  const guard = setInterval(async () => {
    if (me !== run) { clearInterval(guard); return; }
    const track = stream?.getVideoTracks()[0], dead = !track || track.muted || track.readyState === 'ended';
    if (busy || document.hidden) { alive = performance.now(); return; }
    if (performance.now() - alive < 1500 && !video.paused && !dead) return;
    if (tries >= 4) { fail(new Error('Kamerabild steht')); return; }
    busy = true;
    console.warn('Kamerabild steht, Versuch', ++tries);
    try {
      if (dead || tries > 1) {
        stopStream();
        const fresh = await openStream(kind);
        if (me !== run) { fresh.getTracks().forEach(t => t.stop()); return; }
        stream = fresh; video.srcObject = fresh;
      }
      video.play().catch(() => {});
      watch();
    } catch (e) { console.warn(e); }
    alive = performance.now(); busy = false;
  }, 500);
  watch();
}
function close() { run++; stopStream(); video.srcObject = null; document.body.classList.remove('camera'); }
/** Um wie viel Grad die Oberfläche im Uhrzeigersinn gedreht ist: 0, 90 oder 270. */
function turn(degrees) { uiTurn = degrees; }

// ---------- Ton ----------
let ctx, tone, toneGain, wake = null, active = false;

// Auf dem iPhone hält jede Ansage die Kamera an und gibt sie nicht wieder frei (Fehler in iOS 27,
// https://bugs.webkit.org/show_bug.cgi?id=218815). Deshalb führen dort nur Klänge und Anzeige durch den Kampf.
const synth = /^Apple/.test(navigator.vendor) ? null : window.speechSynthesis;

// Safari gibt Ton und Stimme nur direkt aus einem Tippen heraus frei.
function unlock() {
  try {
    if (navigator.audioSession) navigator.audioSession.type = 'playback'; // iPhone: auch im Lautlos-Modus hörbar
    ctx ??= new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state !== 'running') ctx.resume().catch(() => {});
    if (!tone) {
      tone = ctx.createOscillator(); toneGain = ctx.createGain();
      tone.type = 'triangle'; toneGain.gain.value = 0;
      tone.connect(toneGain).connect(ctx.destination); tone.start();
      synth?.speak(new SpeechSynthesisUtterance(''));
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
  if (!synth) return;
  synth.cancel();
  synth.speak(Object.assign(new SpeechSynthesisUtterance(text), { lang: 'de-DE' }));
}
async function keepAwake() { try { wake = await navigator.wakeLock?.request('screen'); } catch { /* dann eben nicht */ } }
function begin() { active = true; keepAwake(); }
function end() { active = false; follow(0, false); synth?.cancel(); wake?.release?.(); wake = null; }
document.addEventListener('visibilitychange', () => {
  if (!document.hidden && active) { keepAwake(); if (stream) video.play().catch(() => {}); }
});

window.kampf = { video, view, turn, open, close, begin, end, follow, play, say };
