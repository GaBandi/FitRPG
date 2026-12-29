import { RepTracker } from './core/tracker.js';
import { EXERCISES } from './core/exercises.js';
import { createPose } from './pose.js';
import { Recorder } from './recorder.js';
import { figure, skeleton, track, gauge, TIER_COLOR } from './draw.js';
import { imageTurn, drawUpright, missingTurn, correctedTurn } from './view.js';
import * as sound from './sound.js';

const $ = id => document.getElementById(id);
const num = (v, d = 1) => v.toLocaleString('de-DE', { minimumFractionDigits: d, maximumFractionDigits: d });
const store = {
  get(k, d) { try { return localStorage.getItem('kt-' + k) ?? d; } catch { return d; } },
  set(k, v) { try { localStorage.setItem('kt-' + k, v); } catch { /* ohne Speicher geht es auch */ } },
};

let exercise = store.get('exercise', 'squat'), muted = store.get('muted') === '1';
const inClaude = !!window.claude?.use; // sonst läuft die Seite als normale Webseite
const SAVE = inClaude ? 'Testdaten speichern' : 'Testdaten als Datei teilen';
let engine = null, engineKey = '', run = null, wake = null;

// ---------- Menü ----------
const cards = [...document.querySelectorAll('.choices button')];
function choose(id) {
  exercise = EXERCISES[id] ? id : 'squat'; store.set('exercise', exercise);
  cards.forEach(b => { const on = b.dataset.ex === exercise; b.setAttribute('aria-checked', on); b.tabIndex = on ? 0 : -1; });
  $('setup').textContent = exercise === 'squat'
    ? 'Stell das Handy hochkant auf Hüfthöhe. Es reicht, wenn Schultern bis Knie im Bild sind, die Füße dürfen fehlen. Am genauesten klappt es von der Seite.'
    : 'Stell das Handy quer auf den Boden, vor dich oder neben dich. Schultern und Hände müssen ins Bild. Von der Seite mit Beinen bewertet die App auch deine Haltung.';
  $('format').value = store.get('format-' + exercise, exercise === 'pushup' ? 'quer' : 'hoch');
}
cards.forEach((b, i) => {
  b.onclick = () => choose(b.dataset.ex);
  b.onkeydown = e => { if (/^Arrow/.test(e.key)) { e.preventDefault(); const n = cards[(i + 1) % cards.length]; choose(n.dataset.ex); n.focus(); } };
});
choose(exercise);
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
(function animate(t) {
  if (!$('menu').hidden) {
    // Unten kurz halten, oben kurz stehen: so soll es aussehen.
    const u = (t / 5200) % 1, d = still ? 0.75 : Math.min(1, Math.max(0, (1 - Math.cos(2 * Math.PI * u)) / 2 * 1.12 - 0.06));
    cards.forEach(b => figure(b.firstElementChild, b.dataset.ex, d, b.getAttribute('aria-checked') === 'true'));
  }
  requestAnimationFrame(animate);
})(0);
for (const id of ['model', 'delegate', 'camera']) { $(id).value = store.get(id, $(id).value); if (!$(id).value) $(id).selectedIndex = 0; $(id).onchange = () => store.set(id, $(id).value); }

$('format').onchange = () => store.set('format-' + exercise, $('format').value);

function show(id) { for (const s of document.querySelectorAll('.screen')) s.hidden = s.id !== id; scrollTo(0, 0); }
function notice(text) { $('notice').textContent = text; $('notice').hidden = !text; }

// ---------- Start ----------
async function loadEngine() {
  const key = $('model').value + $('delegate').value;
  if (engine && engineKey === key) return;
  engine?.close(); engine = null;
  $('loading').hidden = false;
  engine = await createPose({ model: $('model').value, delegate: $('delegate').value, onProgress: v => { $('loading').querySelector('i').style.width = v * 100 + '%'; } });
  engineKey = key;
}
const cameraErrors = {
  NotAllowedError: !inClaude ? 'Die Kamera ist nicht freigegeben. Erlaub sie in den Einstellungen des Browsers für diese Seite und tippe noch einmal auf „Kamera starten“.' : 'Die Kamera ist nicht freigegeben. Falls die Seite nach dem Erlauben neu geladen hat, tippe noch einmal auf „Kamera starten“. In der Claude-App geht die Kamera nicht: Öffne diesen Link dort in Safari.',
  NotFoundError: 'An diesem Gerät wurde keine Kamera gefunden. Du kannst stattdessen ein Video auswerten.',
  NotReadableError: 'Eine andere App benutzt gerade die Kamera. Schließ sie und versuch es noch einmal.',
};
let noWide = false;
async function openCamera(deviceId) {
  if (!navigator.mediaDevices?.getUserMedia) throw Object.assign(new Error(), { name: 'NotAllowedError' });
  // 4:3 nutzt den ganzen Sensor. 16:9 schneidet an der kurzen Seite ab, hochkant also links und rechts.
  const size = { width: { ideal: 640 }, height: { ideal: 480 }, frameRate: { ideal: 30 } };
  const open = video => navigator.mediaDevices.getUserMedia({ audio: false, video: { ...size, ...video } });
  if (deviceId) return open({ deviceId: { exact: deviceId } });
  const want = $('camera').value, stream = await open({ facingMode: want === 'user' ? 'user' : 'environment' });
  if (want !== 'wide') return stream;
  // Namen der Kameras gibt es erst nach der Freigabe, deshalb öffnen, suchen und wechseln.
  const wide = (await navigator.mediaDevices.enumerateDevices()).find(d => d.kind === 'videoinput' && /ultra/i.test(d.label));
  noWide = !wide;
  if (!wide || stream.getVideoTracks()[0].getSettings().deviceId === wide.deviceId) return stream;
  stream.getTracks().forEach(t => t.stop());
  try { return await open({ deviceId: { exact: wide.deviceId } }); } catch { return open({ facingMode: 'environment' }); }
}
$('start').onclick = () => { sound.unlock(); begin({ camera: true }); };
$('file').onchange = e => { const f = e.target.files[0]; e.target.value = ''; if (f) { sound.unlock(); begin({ file: f }); } };

async function begin({ camera, file }) {
  notice(''); $('start').disabled = true;
  let stream = null;
  try {
    if (camera) stream = await openCamera();
  } catch (e) {
    console.warn(e); $('start').disabled = false;
    return notice(cameraErrors[e.name] ?? 'Die Kamera lässt sich nicht öffnen. Du kannst stattdessen ein Video auswerten.');
  }
  const video = $('video');
  try {
    show('stage'); $('hint').textContent = '';
    if (stream) { video.srcObject = stream; }
    else { video.srcObject = null; video.src = URL.createObjectURL(file); }
    video.muted = true;
    const loaded = new Promise((ok, no) => { video.onloadeddata = ok; video.onerror = () => no(new Error('video')); });
    if (stream) video.play().catch(() => {});
    else video.load();
    await Promise.all([loadEngine(), loaded]);
    $('loading').hidden = true;
    startRun({ stream, live: !!stream });
    if (stream && noWide) flash('Kein Weitwinkel', 'Die normale Rückkamera läuft.', '#f3d9c0');
    noWide = false;
    await video.play();
  } catch (e) {
    console.error(e); stream?.getTracks().forEach(t => t.stop()); run = null; sound.follow(0, false); show('menu');
    notice(e.message === 'video' ? 'Dieses Video kann der Browser nicht abspielen.' : 'Die Erkennung ließ sich nicht starten. Lade die Seite neu oder stell unter „Technik“ auf Prozessor um.');
  } finally { $('start').disabled = false; }
}

// ---------- Training ----------
function startRun({ stream, live }) {
  const mirror = live && isFront(stream);
  run = { stream, live, mirror, tracker: new RepTracker(exercise), rec: new Recorder(), trace: [], hits: [], repStart: null, times: [], last: -1, searchingSince: null, best: 0, ui: 0, autoTurn: exercise === 'pushup', wrong: null };
  $('stage').classList.toggle('mirror', mirror);
  $('count').lastElementChild.textContent = EXERCISES[exercise].plural;
  updateCount(); $('hint').textContent = EXERCISES[exercise].setupHint;
  $('switch').hidden = !live;
  run.want = live && $('format').value === 'quer' ? +store.get('turn', '90') || 90 : 0;
  layout();
  if (live) keepAwake();
  const me = run;
  $('video').onended = () => { if (run === me && !live) finish(); };
  const tick = () => { if (run !== me) return; step(); next(); };
  const next = () => ($('video').requestVideoFrameCallback ? $('video').requestVideoFrameCallback(tick) : requestAnimationFrame(tick));
  next();
}
function isFront(stream) {
  const t = stream.getVideoTracks()[0], f = t.getSettings().facingMode;
  return f ? f === 'user' : !/back|rück|rear|environment/i.test(t.label);
}

// ---------- Bildlage ----------
/** Selbst drehen ist nur nötig, wenn Bildschirm und Kamerabild hochkant sind. Sonst hat es der Browser schon getan. */
function canTurn() { const v = $('video'); return !!run?.live && innerHeight > innerWidth && v.videoHeight > v.videoWidth; }
function layout() {
  if (!run) return;
  const s = $('stage'), ui = canTurn() ? run.want : 0;
  if (ui !== run.ui) {
    run.ui = ui; run.wrong = null; run.tracker.reset(); run.repStart = null; run.trace = [];
    if (!run.tracker.reps.length) run.rec = new Recorder(); // Punkte aus der falschen Lage sind wertlos
  }
  s.classList.toggle('turned', !!ui); s.classList.toggle('turn90', ui === 90); s.classList.toggle('turn270', ui === 270);
  s.classList.toggle('wide', !!ui || innerWidth > innerHeight);
  s.style.cssText = ui ? `width:${innerHeight}px;height:${innerWidth}px;transform:${ui === 90 ? `translateX(${innerWidth}px)` : `translateY(${innerHeight}px)`} rotate(${ui}deg)` : '';
  $('view').hidden = !ui; $('turn').hidden = !canTurn();
}
addEventListener('resize', layout);
$('video').addEventListener('resize', layout);
function setTurn(ui) { run.want = ui; if (ui) store.set('turn', ui); layout(); }
$('turn').onclick = () => { run.autoTurn = false; setTurn({ 0: 90, 90: 270, 270: 0 }[run.ui]); };
/** Liegt das Bild falsch herum, verraten es die gestreckten Arme in der Stützposition. */
function checkTurn(t, pose, aspect) {
  const missing = pose && canTurn() ? missingTurn(pose.lm, aspect) : null;
  if (missing === 0) run.wrong = null;
  if (!missing) return;
  // Zeit sammeln statt am Stück verlangen: gestreckt sind die Arme oft nur kurz.
  if (run.wrong?.missing !== missing || t - run.wrong.last > 3000) run.wrong = { missing, sum: 0, last: t };
  run.wrong.sum += Math.min(250, t - run.wrong.last); run.wrong.last = t;
  if (run.wrong.sum < 900) return;
  const next = correctedTurn(run.ui, run.mirror, missing);
  run.wrong = null;
  if (next !== null) setTurn(next);
}

function step() {
  const video = $('video');
  if (video.readyState < 2) return;
  const t = run.live ? performance.now() : video.currentTime * 1000;
  if (t <= run.last) return;
  run.last = t;
  const t0 = performance.now();
  if (run.ui) drawUpright($('view'), video, imageTurn(run.ui, run.mirror));
  const image = run.ui ? $('view') : video, size = run.ui ? { width: image.width, height: image.height } : { width: video.videoWidth, height: video.videoHeight };
  const aspect = size.width / size.height;
  // MediaPipe braucht über mehrere Sätze hinweg steigende Zeitstempel, deshalb hier immer die Uhr.
  const pose = engine.detect(image, performance.now());
  const cost = performance.now() - t0;
  const { state, p, problem, events } = run.tracker.update(t, pose, aspect);
  run.rec.add(t, pose, aspect);

  const visible = state !== 'searching' && !problem;
  run.trace.push({ t, p: visible ? p : null });
  while (run.trace.length && t - run.trace[0].t > 5000) run.trace.shift();
  for (const e of events) react(e, t);
  if (state === 'searching') run.repStart = null;

  skeleton($('overlay'), size, pose?.lm, { exercise, p, mirror: run.mirror });
  ($('stage').classList.contains('wide') ? gauge : track)($('track'), { now: t, trace: run.trace, repStart: run.repStart, hits: run.hits, minDepth: EXERCISES[exercise].minDepth });
  sound.follow(p, state === 'moving' && visible);
  $('hint').textContent = hintFor(state, problem);

  run.times.push(t0); while (run.times[0] < t0 - 1000) run.times.shift();
  $('debug').textContent = `${run.times.length} Bilder/s, ${Math.round(cost)} ms, ${engine.delegate}, ${size.width}×${size.height}`;

  // Wer nach dem Satz zum Handy geht, muss nichts mehr drücken.
  if (state === 'searching') { run.searchingSince ??= t; if (run.live && run.tracker.reps.length && t - run.searchingSince > 6000) finish(); }
  else run.searchingSince = null;
  if (run && run.autoTurn && state === 'searching') checkTurn(t, pose, aspect);
}
function hintFor(state, problem) {
  const ex = EXERCISES[exercise];
  if (problem === 'nobody') return run.ui ? 'Dreh das Handy quer, bis du das hier lesen kannst.' : ex.setupHint;
  if (problem === 'unclear') return exercise === 'pushup' ? 'Schultern und Hände ins Bild. Geh etwas zurück.' : 'Nicht alles im Bild. Geh etwas zurück.';
  if (state === 'searching') return ex.startHint;
  if (state === 'ready' && !run.tracker.reps.length && !run.tracker.shallow) return 'Los! Langsam runter, langsam hoch.';
  return '';
}
function react(e, t) {
  if (e.type === 'ready') sound.play.ready();
  if (e.type === 'start') run.repStart = e.t;
  if (e.type === 'paused') { run.repStart = null; sound.play.paused(); }
  if (e.type === 'shallow') { run.repStart = null; run.hits.push({ t, label: 'zu flach' }); sound.play.shallow(); flash('Zu flach', 'Geh tiefer', '#c98f86'); }
  if (e.type === 'rep') {
    const r = e.rep; run.repStart = null; run.best = Math.max(run.best, r.combo);
    run.hits.push({ t: r.end, label: String(r.note), tier: r.tier });
    sound.play.hit(r.note); flash(r.tier, r.hint ? `${r.note} Punkte. ${r.hint}.` : `${r.note} Punkte`, TIER_COLOR[r.tier]);
  }
  if (run.hits.length > 8) run.hits.shift();
  updateCount();
}
function updateCount() {
  $('count').firstElementChild.textContent = run.tracker.reps.length;
  const c = run.tracker.combo; $('combo').hidden = c < 2; $('combo').textContent = `Kombo ${c}`;
}
function flash(big, small, color) {
  const f = $('flash'), b = document.createElement('b'), s = document.createElement('span');
  b.textContent = big; b.style.color = color; s.textContent = small;
  f.replaceChildren(b, s); f.classList.remove('go'); void f.offsetWidth; f.classList.add('go');
}
async function keepAwake() { try { wake = await navigator.wakeLock?.request('screen'); } catch { /* dann eben nicht */ } }
document.addEventListener('visibilitychange', () => { if (!document.hidden && run?.live) { keepAwake(); $('video').play().catch(() => {}); } });

function showMute() { $('mute').textContent = muted ? 'Ton an' : 'Ton aus'; sound.setMuted(muted); }
$('mute').onclick = () => { muted = !muted; store.set('muted', muted ? '1' : '0'); showMute(); };
showMute();
$('stop').onclick = () => finish();
$('switch').onclick = async () => {
  const me = run; $('switch').disabled = true;
  try {
    const cams = (await navigator.mediaDevices.enumerateDevices()).filter(d => d.kind === 'videoinput' && d.deviceId);
    const now = me.stream.getVideoTracks()[0].getSettings().deviceId, i = cams.findIndex(d => d.deviceId === now), next = cams[(i + 1) % cams.length];
    if (cams.length < 2) { flash('Nur eine Kamera', '', '#f3d9c0'); return; }
    me.stream.getTracks().forEach(t => t.stop());
    const s = await openCamera(next.deviceId);
    if (run !== me) { s.getTracks().forEach(t => t.stop()); return; }
    me.stream = s; me.mirror = isFront(s); me.tracker.reset();
    $('stage').classList.toggle('mirror', me.mirror); $('video').srcObject = s; await $('video').play(); layout();
    flash('', next.label, '#f3d9c0');
  } catch (e) { console.warn(e); if (run === me) { finish(); show('menu'); notice('Diese Kamera ließ sich nicht öffnen. Tippe noch einmal auf „Kamera starten“.'); } }
  finally { $('switch').disabled = false; }
};

// ---------- Ergebnis ----------
let done = null;
function finish() {
  if (!run) return;
  const r = run; run = null;
  r.stream?.getTracks().forEach(t => t.stop());
  const v = $('video'); v.pause(); if (v.src) { URL.revokeObjectURL(v.src); v.removeAttribute('src'); } v.srcObject = null;
  sound.follow(0, false); wake?.release?.().catch?.(() => {}); wake = null;
  const tr = r.tracker, reps = tr.reps, n = reps.length, ex = EXERCISES[exercise];
  done = { rec: r.rec, reps, shallow: tr.shallow, aborted: tr.aborted, exercise, live: r.live, turn: r.ui, engine: engine.model + ' ' + engine.delegate };
  $('r-title').textContent = n ? `${n} ${n === 1 ? ex.name : ex.plural}` : 'Noch kein Treffer';
  const extra = [tr.shallow && `${tr.shallow} zu flach`, tr.aborted && `${tr.aborted} nicht gewertet, weil die Sicht fehlte`].filter(Boolean).join(', ');
  $('r-sub').textContent = extra || (n ? 'Jede Bewegung wurde gewertet.' : exercise === 'pushup' ? 'Prüf, ob Schultern und Hände im Bild waren.' : 'Prüf, ob Schultern bis Knie im Bild waren.');
  const avg = f => reps.reduce((a, x) => a + f(x), 0) / n;
  $('r-stats').hidden = !n;
  if (n) fill($('r-stats'), [['Note', Math.round(avg(x => x.note))], ['Schaden', Math.round(avg(x => x.damage) * n)], ['Sekunden je Wdh.', num(avg(x => x.seconds))], ['Beste Kombo', r.best]].map(([k, v]) => el('div', {}, el('dt', {}, k), el('dd', {}, String(v)))));
  fill($('r-reps'), reps.map(x => {
    const bar = el('i'); bar.style.cssText = `width:${x.note}%;background:${TIER_COLOR[x.tier]}`;
    const pct = v => Math.round(v * 100) + ' %';
    return el('div', { className: 'rep' }, el('span', {}, String(x.n)), el('div', { className: 'bar' }, bar), el('b', {}, String(x.note)),
      el('p', {}, `${num(x.seconds)} s, Umfang ${pct(x.range)}, Tempo ${pct(x.tempo)}, Haltung ${x.posture === null ? 'von vorn nicht messbar' : pct(x.posture)}`));
  }));
  $('real').value = n; $('save').disabled = false; $('save').textContent = SAVE;
  $('check').hidden = !r.rec.frames.length;
  show('result');
}
function el(tag, props = {}, ...kids) { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; }
function fill(node, kids) { node.replaceChildren(...kids); }
$('less').onclick = () => { $('real').value = Math.max(0, +$('real').value - 1); };
$('more').onclick = () => { $('real').value = +$('real').value + 1; };
$('check').onsubmit = async e => {
  e.preventDefault(); $('save').disabled = true; $('save').textContent = 'Speichert …';
  const { rec, ...rest } = done, meta = { ...rest, real: +$('real').value, counted: done.reps.length, angle: $('angle').value };
  try {
    if (!inClaude) {
      const ok = await rec.export(meta);
      $('save').disabled = false; $('save').textContent = SAVE;
      if (ok) $('save-state').textContent = 'Fertig. Schick die Datei an die Person, von der du den Link hast.';
      return;
    }
    await rec.save(meta);
    $('save').textContent = 'Gespeichert'; $('save-state').textContent = 'Danke. Sag Claude im Chat Bescheid, dann wird der Satz ausgewertet.';
  } catch (err) {
    console.warn(err); $('save').disabled = false; $('save').textContent = 'Noch einmal versuchen';
    $('save-state').textContent = inClaude ? 'Das Speichern hat nicht geklappt. Bist du bei Claude angemeldet?' : 'Das hat nicht geklappt.';
  }
};
$('again').onclick = () => { sound.unlock(); if (done.live) begin({ camera: true }); else { show('menu'); $('file').click(); } };
$('home').onclick = () => show('menu');
