import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../fight/fight_session.dart';

/// Ton und Stimme im Kampf.
abstract class CoachAudio {
  Future<void> start();

  /// Der Führungston: fällt beim Absenken, steigt beim Hochdrücken.
  /// [depth] ist 0 im Stand und 1 bei voller Tiefe.
  void follow(double depth, {required bool active});

  void play(Cue cue);
  void say(String text);
  Future<void> stop();
}

/// Kurze Klänge als (Tonhöhe in Hertz, Beginn und Dauer in Sekunden).
enum Cue {
  ready([(523, 0, .18), (784, .14, .3)]),
  tick([(660, 0, .12)]),
  go([(880, 0, .4)]),
  bottom([(1175, 0, .1)]),
  // Takt: zwei Klicks als Vorwarnung, dann fällt oder steigt der Klang.
  soon([(1047, 0, .06)]),
  down([(880, 0, .1), (587, .09, .1), (392, .18, .25)]),
  up([(392, 0, .1), (587, .09, .1), (880, .18, .25)]),
  hit([(659, 0, .4)]),
  good([(659, 0, .45), (831, .07, .45)]),
  strong([(659, 0, .45), (831, .07, .45), (988, .14, .45)]),
  perfect([
    (659, 0, .45),
    (831, .07, .45),
    (988, .14, .45),
    (1319, .21, .5), //
  ]),
  miss([(165, 0, .3), (139, .16, .4)]),
  paused([(392, 0, .18), (294, .16, .3)]),
  blocked([(1568, 0, .08), (1175, .05, .2)]),
  hurt([(110, 0, .25), (82, .08, .4)]),
  bounced([(2093, 0, .06), (1480, .04, .14)]),
  phaseBroken([(392, 0, .15), (523, .1, .15), (784, .2, .15), (1047, .3, .6)]),
  // Nach dem Klang der Wiederholung: Tempo der nächsten.
  nowBrisk([(988, .55, .07), (988, .67, .07), (988, .79, .07)]),
  nowSlow([(330, .55, .45)]),
  win([(523, 0, .3), (659, .15, .3), (784, .3, .3), (1047, .45, .8)]),
  lose([(392, 0, .4), (330, .25, .4), (262, .5, .8)]);

  const Cue(this.notes);

  final List<(double, double, double)> notes;

  static Cue forTier(String tier) => switch (tier) {
    'perfect' => perfect,
    'strong' => strong,
    'good' => good,
    _ => hit,
  };
}

/// Übersetzt, was im Kampf passiert, in Klang und Ansage. Wer nicht aufs Handy
/// schaut, soll den ganzen Kampf allein nach Gehör spielen können.
class FightCoach {
  FightCoach(this.audio, this.enemyName);

  final CoachAudio audio;
  final String enemyName;
  String? _lastHint;
  double _lastHintMs = double.negativeInfinity;

  void onEvent(FightEvent event) {
    switch (event) {
      case CountdownTick(:final seconds):
        audio.play(Cue.tick);
        audio.say('$seconds');
      case RoundStarted(:final number, :final rule):
        audio.play(Cue.go);
        audio.say('Runde $number. ${rule ?? 'Langsam runter, langsam hoch.'}');
      case RoundAlmostOver(:final seconds):
        audio.play(Cue.tick);
        audio.say('Noch $seconds Sekunden');
      case RoundEnded(:final restSeconds, :final phaseBroken, :final next):
        audio.play(phaseBroken ? Cue.phaseBroken : Cue.ready);
        audio.say(
          [
            if (phaseBroken) 'Phase geschafft!',
            'Pause. $restSeconds Sekunden durchatmen.',
            if (next != null) 'Danach ${next.plural}. ${next.placeHint}',
          ].join(' '),
        );
      case DepthReached():
        audio.play(Cue.bottom);
      case HeroHit(:final rep):
        audio.play(rep.bounced ? Cue.bounced : Cue.forTier(rep.tier));
        if (rep.nextBrisk case final brisk?) {
          audio.play(brisk ? Cue.nowBrisk : Cue.nowSlow);
        }
      case HeroMissed():
        audio.play(Cue.miss);
        audio.say('Tiefer');
      case EnemyAttacked(:final blocked):
        audio.play(blocked ? Cue.blocked : Cue.hurt);
      case SightLost():
        audio.play(Cue.paused);
      case SightBack():
        audio.play(Cue.ready);
        audio.say('Weiter');
      case FightEnded(:final won):
        audio.play(won ? Cue.win : Cue.lose);
        audio.say(won ? 'Sieg! $enemyName ist besiegt.' : 'Rückzug.');
    }
  }

  /// Sagt an, was beim Aufstellen fehlt, aber nicht bei jedem Bild.
  void onHint(String hint, double ms) {
    final pause = hint == _lastHint ? 8000 : 2500;
    if (ms - _lastHintMs < pause) return;
    _lastHint = hint;
    _lastHintMs = ms;
    audio.say(hint);
  }
}

class DeviceCoachAudio implements CoachAudio {
  static const _channel = MethodChannel('fitness_rpg/coach');
  static const _sampleRate = 44100;

  final _soloud = SoLoud.instance;
  final _cues = <Cue, AudioSource>{};
  AudioSource? _tone;
  SoundHandle? _toneHandle;
  bool _sounding = false;

  @override
  Future<void> start() async {
    // Erst die Audiositzung, dann der Klang: So bleibt es auch im
    // Lautlos-Modus hörbar.
    await _native('start');
    try {
      if (!_soloud.isInitialized) await _soloud.init(bufferSize: 512);
      for (final cue in Cue.values) {
        _cues[cue] = await _soloud.loadMem('${cue.name}.wav', _wav(cue.notes));
      }
      final tone = await _soloud.loadWaveform(WaveForm.triangle, false, 1, 0);
      _soloud.setWaveformFreq(tone, 560);
      _tone = tone;
      _toneHandle = _soloud.play(tone, volume: 0);
    } on Exception catch (e) {
      // Ohne Ton lässt sich trotzdem kämpfen.
      debugPrint('Kein Ton: $e');
    }
  }

  @override
  void follow(double depth, {required bool active}) {
    final (tone, handle) = (_tone, _toneHandle);
    if (tone == null || handle == null) return;
    if (active) {
      _soloud.setWaveformFreq(tone, 560 - 340 * depth.clamp(0.0, 1.1));
    }
    if (active != _sounding) {
      _sounding = active;
      _soloud.fadeVolume(
        handle,
        active ? 0.18 : 0,
        const Duration(milliseconds: 80),
      );
    }
  }

  @override
  void play(Cue cue) {
    if (_cues[cue] case final source?) _soloud.play(source, volume: 0.6);
  }

  @override
  void say(String text) => _native('say', text);

  @override
  Future<void> stop() async {
    _tone = _toneHandle = null;
    _cues.clear();
    if (_soloud.isInitialized) await _soloud.disposeAllSources();
    await _native('stop');
  }

  static Future<void> _native(String method, [Object? argument]) async {
    try {
      await _channel.invokeMethod<void>(method, argument);
    } on MissingPluginException {
      // Nur das iPhone hat die Gegenseite.
    } on PlatformException catch (e) {
      debugPrint('Ansage: $e');
    }
  }

  /// Rechnet die Töne in eine WAV-Datei um, damit keine Klänge mitgeliefert
  /// werden müssen.
  static Uint8List _wav(List<(double, double, double)> notes) {
    final seconds = notes.map((n) => n.$2 + n.$3).reduce(max);
    final samples = Float64List((seconds * _sampleRate).ceil());
    for (final (frequency, start, duration) in notes) {
      final first = (start * _sampleRate).round();
      final length = (duration * _sampleRate).round();
      for (var i = 0; i < length && first + i < samples.length; i++) {
        final t = i / _sampleRate;
        final envelope = min(1, t / 0.01) * pow(1 - i / length, 2);
        samples[first + i] += sin(2 * pi * frequency * t) * envelope * 0.35;
      }
    }
    final data = ByteData(44 + samples.length * 2);
    void text(int at, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    data.setUint32(4, 36 + samples.length * 2, Endian.little);
    text(8, 'WAVEfmt ');
    data
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, _sampleRate, Endian.little)
      ..setUint32(28, _sampleRate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    text(36, 'data');
    data.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      data.setInt16(
        44 + i * 2,
        (samples[i].clamp(-1.0, 1.0) * 32767).round(),
        Endian.little,
      );
    }
    return data.buffer.asUint8List();
  }
}

final coachAudioProvider = Provider<CoachAudio Function()>(
  (ref) => DeviceCoachAudio.new,
);
