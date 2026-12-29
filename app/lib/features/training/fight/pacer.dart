import 'dart:math';

import '../audio/coach_audio.dart';

/// Dauer einer idealen Wiederholung.
const targetRepMs = 5000.0;

/// Zieltiefe [ms] nach Beginn der Wiederholung.
double targetDepth(double ms, [double length = targetRepMs]) =>
    ms < 0 || ms > length ? 0 : (1 - cos(2 * pi * ms / length)) / 2;

/// `down` ist immer der Weg ins Ziel, `up` der Weg zurück. Beim Sit-up geht es
/// dabei in Wirklichkeit erst hoch und dann runter.
enum Pace { ready, soonDown, down, soonUp, up }

/// Gibt den Takt vor: Wann das nächste Runter und das nächste Hoch anfangen,
/// steht immer schon vorher fest und wird angekündigt.
///
/// Wer früher oder später losgeht, nimmt die Vorgabe mit. Bewertet wird
/// allein die eigene Bewegung, nie der Abstand zum Takt.
class Pacer {
  static const _leadMs = 2000.0;

  /// Erkannt wird der Beginn erst mitten im Absenken. Kleinere Abweichungen
  /// verschieben den Takt nicht.
  static const _slackMs = 500.0;

  double _now = 0, _goal = 0, _shown = 0, _deepest = 0;
  bool _running = false, _moving = false, _turned = false;
  int _cued = 0;

  /// Verlangtes Tempo der Bossphase, `null` heißt frei.
  bool? _brisk;

  double get length => _brisk == true ? 2400 : targetRepMs;

  /// Verschnaufen zwischen zwei Wiederholungen. Bei wechselndem Tempo länger,
  /// damit dessen Ansage vorher ausklingt.
  double get _gap => _brisk == null ? 1600 : 2400;

  bool get running => _running;

  /// Beginn der laufenden oder nächsten Zielkurve. Gleitet bei Korrekturen,
  /// statt zu springen.
  double get startMs => _shown;

  /// Beginn der Zielkurve danach, `null` solange ihr Tempo noch offen ist.
  double? get nextMs =>
      _brisk == null ? max(_shown + length, _now) + _gap : null;

  double get _soonMs => min(1000, length / 5);
  double get _turn => _goal + length / 2;

  Pace? get pace {
    if (!_running) return null;
    if (!_moving && _now < _goal) {
      return _goal - _now > _soonMs ? Pace.ready : Pace.soonDown;
    }
    if (_turned || _moving && _now >= _turn) return Pace.up;
    return _moving && _turn - _now <= _soonMs ? Pace.soonUp : Pace.down;
  }

  /// So viel ist bis zum nächsten Wechsel noch übrig, von 1 bis 0.
  double get left => switch (pace) {
    null => 0,
    Pace.ready || Pace.soonDown => ((_goal - _now) / _gap).clamp(0, 1),
    Pace.down || Pace.soonUp => ((_turn - _now) / (length / 2)).clamp(0, 1),
    Pace.up => ((_goal + length - _now) / (length / 2)).clamp(0, 1),
  };

  /// Verarbeitet ein Bild und liefert die Klänge, die jetzt fällig sind.
  List<Cue> update(
    double ms, {
    required bool running,
    required double? repStartMs,
    required double depth,
    bool? brisk,
    bool upFirst = false,
  }) {
    final dt = max(0.0, ms - _now);
    _now = ms;
    if (!running) {
      _running = _moving = false;
      return const [];
    }
    if (!_running) {
      _running = true;
      _brisk = brisk;
      _wait(ms + _leadMs);
      _shown = _goal;
    }

    if (repStartMs != null && !_moving) {
      _moving = true;
      _turned = false;
      _deepest = 0;
      if ((repStartMs - _goal).abs() > _slackMs) _goal = repStartMs;
      _cued = max(_cued, 2);
    } else if (repStartMs == null && _moving) {
      _moving = false;
      // Die Wiederholung zählt schon kurz vor dem Ende der Kurve als fertig.
      final end = (_goal + length).clamp(ms, ms + 600);
      final shown = nextMs;
      _brisk = brisk;
      _wait(end + _gap);
      _shown = shown ?? _goal;
    }

    if (_moving) {
      _deepest = max(_deepest, depth);
      if (!_turned && depth < _deepest - .15) {
        _turned = true;
        if (ms < _turn) _goal = ms - length / 2;
        _cued = 4;
      }
    } else if (ms > _goal + max(length / 2, 1800)) {
      // Niemand ist mitgegangen: noch einmal mit Vorlauf.
      _wait(ms + _leadMs);
      _shown = _goal;
    }
    _shown += (_goal - _shown) * min(1, dt / 150);
    return [for (final cue in _cues()) upFirst ? cue.mirrored : cue];
  }

  void _wait(double start) {
    _goal = start;
    _turned = false;
    _cued = 0;
  }

  /// Vor jedem Wechsel ein leiser Schlag, dann der Klang der Richtung. Nach einer Lücke im Bild zählt nur der letzte.
  List<Cue> _cues() {
    final soon = _soonMs;
    final due = <(double, Cue)>[
      (_goal - soon / 2, Cue.soon),
      (_goal, Cue.down),
      if (_moving) ...[(_turn - soon / 2, Cue.soon), (_turn, Cue.up)],
    ];
    final passed = due.where((d) => d.$1 <= _now).length;
    if (passed <= _cued) return const [];
    _cued = passed;
    return [due[passed - 1].$2];
  }
}
