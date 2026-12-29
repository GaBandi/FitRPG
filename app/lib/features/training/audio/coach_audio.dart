import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../fight/fight_session.dart';
import 'tones.dart';

/// Ton und Stimme im Kampf.
abstract class CoachAudio {
  /// Mit [ToneSet.off] bleibt nur die Stimme.
  Future<void> start(ToneSet set);

  /// Der Atemton beim Dehnen, je größer [depth], desto tiefer.
  void follow(double depth, {required bool active});

  void play(Cue cue);
  void say(String text);
  Future<void> stop();
}

/// Kurze Klänge: weich, warm und nie tiefer als 196 Hertz, sonst hört man sie am
/// Handylautsprecher nicht. Fallend heißt runter, steigend hoch.
enum Cue {
  ready([(294, 0, .7), (440, .16, .8)]),
  tick([(330, 0, .7)]),
  go([(294, 0, .8), (440, .1, .8), (587, .2, .9)]),
  bottom([(523, 0, .45)]),
  soon([(330, 0, .4)]),
  down([(440, 0, .75), (262, .13, 1)]),
  up([(262, 0, .75), (440, .13, 1)]),
  hit([(330, 0, .8)]),
  good([(262, 0, .7), (330, .09, .8)]),
  strong([(220, 0, .7), (330, .09, .7), (440, .18, .8)]),
  perfect([
    (220, 0, .7),
    (330, .09, .7),
    (440, .18, .7),
    (523, .27, .8), //
  ]),
  miss([(208, 0, .9), (196, .2, .9)]),
  paused([(330, 0, .7), (247, .18, .8)]),
  blocked([(392, 0, .7), (330, .07, .8)]),
  hurt([(233, 0, 1), (196, .12, 1)]),
  bounced([(440, 0, .6), (392, .06, .6)]),
  phaseBroken([(220, 0, .8), (330, .12, .8), (440, .24, .8), (587, .36, .9)]),
  // Nach dem Klang der Wiederholung: Tempo der nächsten.
  nowBrisk([(392, .55, .7), (392, .69, .7), (392, .83, .7)]),
  nowSlow([(262, .55, .8)]),
  win([(220, 0, .8), (330, .16, .8), (440, .32, .8), (659, .5, .9)]),
  lose([(330, 0, .8), (262, .25, .8), (220, .5, .9)]);

  const Cue(this.notes);

  final List<Note> notes;

  Float32List render(ToneSet set) =>
      renderNotes(set, notes, tail: this == soon ? .4 : 1);

  /// Derselbe Klang für die andere Richtung.
  Cue get mirrored => switch (this) {
    down => up,
    up => down,
    _ => this,
  };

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
      case RoundStarted(:final number, :final rule, :final exercise):
        audio.play(Cue.go);
        audio.say('Runde $number. ${rule ?? exercise.moveCall}');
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
      case HeroMissed(:final exercise):
        audio.play(Cue.miss);
        audio.say(exercise.furtherCall);
      case EnemyAttacked(:final blocked):
        audio.play(blocked ? Cue.blocked : Cue.hurt);
      case SightLost():
        audio.play(Cue.paused);
      case SightBack():
        audio.play(Cue.ready);
        audio.say('Weiter');
      case FightEnded(:final won, :final timeUp):
        audio.play(won ? Cue.win : Cue.lose);
        audio.say(
          won
              ? 'Sieg! $enemyName ist besiegt.'
              : timeUp
              ? 'Die Zeit ist um.'
              : 'Rückzug.',
        );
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

  final _soloud = SoLoud.instance;
  final _cues = <Cue, AudioSource>{};
  AudioSource? _tone;
  SoundHandle? _toneHandle;
  bool _sounding = false, _stopped = false;

  @override
  Future<void> start(ToneSet set) async {
    if (_stopped) return;
    // Erst die Audiositzung, dann der Klang: So bleibt es auch im
    // Lautlos-Modus hörbar.
    await _native('start');
    if (set == ToneSet.off) return;
    try {
      if (!_soloud.isInitialized) await _soloud.init(bufferSize: 512);
      for (final cue in Cue.values) {
        if (_stopped) return;
        _cues[cue] = await _soloud.loadMem(
          '${set.name}-${cue.name}.wav',
          wav(cue.render(set)),
        );
      }
      final tone = await _soloud.loadWaveform(WaveForm.sin, false, 1, 0);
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
        active ? 0.12 : 0,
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
    _stopped = true;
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
}

final coachAudioProvider = Provider<CoachAudio Function()>(
  (ref) => DeviceCoachAudio.new,
);
