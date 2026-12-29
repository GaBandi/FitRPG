import 'dart:math';

import '../training/motion/pose.dart';
import '../training/motion/rep_tracker.dart' show Smoother;
import 'stretch.dart';

enum HoldState {
  searching,
  position,
  settling,
  holding,

  /// Eine Seite ist fertig, die Position muss erst verlassen werden.
  change,
  done,
}

enum HoldProblem { nobody, unclear, angle, sameSide }

enum HoldEvent { started, sideDone }

/// Eine gehaltene Seite. [calm] ist der Anteil der ruhigen Zeit.
typedef HeldSide = ({BodySide side, double calm});

/// Atemvorgabe zu einer Haltezeit: 4 Sekunden ein, 6 Sekunden aus. `full`
/// steigt beim Einatmen von 0 auf 1.
({bool inhale, double full}) breath(double heldMs) {
  const inMs = 4000.0, outMs = 6000.0;
  final u = heldMs % (inMs + outMs), inhale = u < inMs;
  final k = inhale ? u / inMs : 1 - (u - inMs) / outMs;
  return (inhale: inhale, full: (1 - cos(pi * k)) / 2);
}

/// Misst ruhiges Halten auf zwei Seiten.
///
/// Übertragen aus `prototype/core/hold.js`. Die Zeit läuft nur, solange die
/// Position stimmt und ruhig bleibt. Sonst wartet sie und springt nie zurück.
class HoldTracker {
  HoldTracker(this.stretch);

  static const holdMs = 20000.0, sideCount = 2;
  static const _minQuality = 0.5;
  static const _gapMs = 700, _leaveMs = 400;
  static const _stillMs = 800, _stillRange = 6.0;
  static const _maxStepMs = 250.0;

  final Stretch stretch;
  final List<HeldSide> sides = [];

  HoldState state = HoldState.searching;
  HoldProblem? problem;

  /// Gehaltene Zeit der laufenden Seite.
  double held = 0;

  double _unrest = 0, _away = 0;
  int _left = 0, _right = 0;
  double? _lastMs, _lastGoodMs;
  bool _inPose = false;
  List<Smoother>? _smooth;
  final List<({double ms, List<double> values})> _window = [];

  bool get inPose => state == HoldState.holding || state == HoldState.settling;

  List<HoldEvent> update(PoseFrame frame) {
    final before = state;
    final sideDone = _advance(frame);
    return [
      if (sideDone) HoldEvent.sideDone,
      if (before != HoldState.holding && state == HoldState.holding)
        HoldEvent.started,
    ];
  }

  /// Liefert `true`, wenn gerade eine Seite fertig geworden ist.
  bool _advance(PoseFrame frame) {
    final t = frame.ms;
    final dt = (t - (_lastMs ?? t)).clamp(0.0, _maxStepMs);
    _lastMs = t;
    problem = null;
    if (state == HoldState.done) return false;

    final pose = frame.pose;
    final m = pose == null ? null : stretch.measure(pose);
    if (m == null ||
        m.quality < _minQuality ||
        !m.still.every((v) => v.isFinite)) {
      problem = pose == null ? HoldProblem.nobody : HoldProblem.unclear;
      // Kurze Aussetzer schaden nicht, die Zeit steht dann nur.
      final good = _lastGoodMs;
      if (good == null || t - good > _gapMs) _lose();
      return false;
    }
    _lastGoodMs = t;
    final smooth = _smooth ??= [for (final _ in m.still) Smoother()];
    final now = [for (final (i, v) in m.still.indexed) smooth[i].next(v, t)];
    _window
      ..add((ms: t, values: now))
      ..removeWhere((w) => t - w.ms > _stillMs);
    _inPose = _inPose ? m.stay : m.enter && m.angleOk;

    if (state == HoldState.change) {
      _away = _inPose ? 0 : _away + dt;
      final turned = stretch.opposite && _inPose && m.side != sides.last.side;
      if (_away < _leaveMs && !turned) return false;
    }
    if (!_inPose) {
      state = HoldState.position;
      if (!m.angleOk) problem = HoldProblem.angle;
      return false;
    }
    if (stretch.opposite && sides.any((s) => s.side == m.side)) {
      state = HoldState.position;
      problem = HoldProblem.sameSide;
      return false;
    }
    if (!_quiet(t)) {
      state = HoldState.settling;
      if (held > 0) _unrest += dt;
      return false;
    }
    state = HoldState.holding;
    held = min(holdMs, held + dt);
    m.side == BodySide.left ? _left++ : _right++;
    if (held < holdMs) return false;

    sides.add((
      side: _left >= _right ? BodySide.left : BodySide.right,
      calm: held / (held + _unrest),
    ));
    held = _unrest = _away = 0;
    _left = _right = 0;
    state = sides.length == sideCount ? HoldState.done : HoldState.change;
    return true;
  }

  bool _quiet(double t) {
    if (t - _window.first.ms < _stillMs * .7) return false;
    for (var i = 0; i < _window.first.values.length; i++) {
      final values = _window.map((w) => w.values[i]);
      if (values.reduce(max) - values.reduce(min) > _stillRange) return false;
    }
    return true;
  }

  void _lose() {
    state = HoldState.searching;
    _smooth = null;
    _window.clear();
    _lastGoodMs = null;
    _inPose = false;
  }
}
