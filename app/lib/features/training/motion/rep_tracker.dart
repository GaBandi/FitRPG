import 'dart:math';

import 'exercise.dart';
import 'pose.dart';

/// Eine vollständige Wiederholung, noch ohne Note. Zeiten in Sekunden.
class RepMeasurement {
  const RepMeasurement({
    required this.startMs,
    required this.endMs,
    required this.depth,
    required this.down,
    required this.hold,
    required this.up,
    required this.posture,
  });

  final double startMs, endMs, depth, down, hold, up;
  final Posture? posture;

  /// Pausen unten zählen höchstens eine Sekunde, sonst lohnt sich
  /// Liegenbleiben.
  double get seconds => down + up + min(hold, 1);
}

sealed class TrackerEvent {
  const TrackerEvent();
}

/// Startposition erkannt, es kann losgehen.
class TrackerReady extends TrackerEvent {
  const TrackerReady();
}

class RepStarted extends TrackerEvent {
  const RepStarted(this.ms);
  final double ms;
}

class RepCompleted extends TrackerEvent {
  const RepCompleted(this.rep);
  final RepMeasurement rep;
}

/// Zu flach für einen Treffer.
class RepTooShallow extends TrackerEvent {
  const RepTooShallow();
}

/// Sicht oder Position verloren. Die laufende Wiederholung wird weder
/// gewertet noch bestraft.
class TrackerLost extends TrackerEvent {
  const TrackerLost();
}

enum TrackerState { searching, ready, moving }

enum SightProblem { nobody, unclear, position }

/// Zählt Wiederholungen aus einem Strom von Körperpunkten.
///
/// Übertragen aus `prototype/core/tracker.js`. Zeit kommt immer von außen,
/// dadurch läuft derselbe Code live und in Tests.
class RepTracker {
  RepTracker(this.exercise) : _top = exercise.top.init;

  static const _minQuality = 0.5;
  static const _armMs = 200;
  static const _gapMs = 700;
  static const _startP = 0.2, _restP = 0.08, _endP = 0.1;
  static const _minRepMs = 500;

  final Exercise exercise;

  TrackerState state = TrackerState.searching;
  SightProblem? problem;

  /// 0 = Startposition, 1 = volle Tiefe.
  double p = 0;

  double _top;
  double? _armSince, _lastGood, _badSince;
  double _rest = 0;
  var _smooth = _Smoother();
  List<RepFrame> _history = [];
  _Rep? _rep;

  bool get visible => state != TrackerState.searching && problem == null;

  List<TrackerEvent> update(PoseFrame frame) {
    final events = <TrackerEvent>[];
    final t = frame.ms;
    final m = switch (frame.pose) {
      final pose? => exercise.measure(pose),
      null => null,
    };
    if (m == null || m.quality < _minQuality || !m.bend.isFinite) {
      if (_lastGood == null || t - _lastGood! > _gapMs) _lose(events);
      problem = m == null ? SightProblem.nobody : SightProblem.unclear;
      return events;
    }
    _lastGood = t;
    problem = null;
    final top = exercise.top;
    final raw = _smooth.next(m.bend, t);

    if (state == TrackerState.searching) {
      if (!m.startPose || raw < top.min) {
        _armSince = null;
        problem = SightProblem.position;
        return events;
      }
      _armSince ??= t;
      if (t - _armSince! >= _armMs) {
        _top = raw.clamp(top.min, top.max);
        state = TrackerState.ready;
        _rest = t;
        events.add(const TrackerReady());
      }
      return events;
    }

    if (m.lostPose) {
      _badSince ??= t;
      if (t - _badSince! > (state == TrackerState.moving ? 800 : 300)) {
        _lose(events);
        problem = SightProblem.position;
        return events;
      }
    } else {
      _badSince = null;
    }

    p = ((_top - raw) / (_top - exercise.full)).clamp(-0.2, 2.0);
    if (state == TrackerState.ready) {
      // Die persönliche Streckung langsam nachführen: Nicht jeder streckt die
      // Knie gleich weit.
      final k = raw > _top
          ? 0.2
          : p < 0.15
          ? 0.03
          : 0.0;
      _top = (_top + k * (raw - _top)).clamp(top.min, top.max);
      if (p <= _restP || (_history.isNotEmpty && p < _history.first.p)) {
        _rest = t;
        _history = [];
      }
      _history.add((ms: t, p: p, m: m));
      if (p > _startP) {
        state = TrackerState.moving;
        _rep = _Rep(_rest, _history, p);
        _history = [];
        events.add(RepStarted(_rest));
      }
      return events;
    }

    final rep = _rep!..frames.add((ms: t, p: p, m: m));
    if (p > rep.max) {
      rep
        ..max = p
        ..low = null;
    }
    // Rückkehr nach oben. Dreht die Bewegung vorher um, endet die Wiederholung
    // am Umkehrpunkt.
    if (p < 0.6 && p < rep.max - 0.15 && (rep.low == null || p < rep.low!.p)) {
      rep.low = (ms: t, p: p);
    }
    if (rep.low case final low?) {
      final back = p - low.p;
      if (p <= _endP) {
        _finish(t, p, events);
      } else if (low.p < 0.35
          ? back > 0.06 || t - low.ms > 350
          : low.p < rep.max * 0.45 && back > 0.15) {
        _finish(low.ms, low.p, events);
      }
    }
    return events;
  }

  void _finish(double end, double endP, List<TrackerEvent> events) {
    final rep = _rep!;
    _rep = null;
    state = TrackerState.ready;
    _rest = end;
    _history = rep.frames.where((f) => f.ms >= end).toList();
    final used = rep.frames.where((f) => f.ms <= end).toList();
    // Zappeln ist keine Wiederholung.
    if (end - rep.start < _minRepMs || rep.max < 0.35) return;
    if (rep.max < exercise.minDepth) {
      events.add(const RepTooShallow());
      return;
    }
    final near = used.where((f) => f.p >= rep.max * 0.94).toList();
    events.add(
      RepCompleted(
        RepMeasurement(
          startMs: rep.start,
          endMs: end,
          // Wer oben nicht ausstreckt, verliert den fehlenden Weg.
          depth: min(rep.max, 1.0) - max(0, endP - 0.2),
          down:
              (near.first.ms - rep.start) /
              1000 *
              _unseen(used.first.p, rep.max),
          hold: (near.last.ms - near.first.ms) / 1000,
          up: (end - near.last.ms) / 1000 * _unseen(endP, rep.max),
          posture: exercise.posture(used),
        ),
      ),
    );
  }

  /// Anfang und Ende gehen im Messrauschen unter. Bei einer sanften Kurve
  /// fehlt dadurch ein bekannter Anteil der Zeit, den dieser Faktor ausgleicht.
  static double _unseen(double p, double max) {
    if (p > 0.12) return 1;
    return 1 / (1 - acos(1 - 2 * (p / max).clamp(0.0, 0.1)) / pi);
  }

  void _lose(List<TrackerEvent> events) {
    if (state != TrackerState.searching) events.add(const TrackerLost());
    state = TrackerState.searching;
    p = 0;
    _armSince = _lastGood = _badSince = null;
    _smooth = _Smoother();
    _history = [];
    _rep = null;
  }
}

class _Rep {
  _Rep(this.start, this.frames, this.max);

  final double start;
  final List<RepFrame> frames;
  double max;
  ({double ms, double p})? low;
}

/// Glättet Zittern und schaltet sich bei schneller Bewegung selbst ab
/// (One-Euro-Filter).
class _Smoother {
  double? _x;
  double _dx = 0, _t = 0;

  double next(double v, double t) {
    final x = _x;
    if (x == null || t - _t > 500) {
      _dx = 0;
      _t = t;
      return _x = v;
    }
    final dt = max(1, t - _t) / 1000;
    double a(double cut) => 1 / (1 + 1 / (2 * pi * cut * dt));
    _dx += a(1) * ((v - x) / dt - _dx);
    _t = t;
    return _x = x + a(1.5 + 0.05 * _dx.abs()) * (v - x);
  }
}
