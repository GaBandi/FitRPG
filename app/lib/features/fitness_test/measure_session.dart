import '../training/motion/exercise.dart';
import '../training/motion/pose.dart';
import '../training/motion/rep_tracker.dart';

enum MeasurePhase { setup, countdown, measuring, done }

/// Misst im Einstiegstest, wie lange jemand in kontrollierter Bewegung bleibt.
///
/// Wie im Kampf kommt die Zeit nur aus den Kamerabildern und steht ohne gute
/// Sicht still.
class MeasureSession {
  MeasureSession(this.exercise, {required this.seconds})
    : tracker = RepTracker(exercise),
      left = seconds.toDouble();

  static const _steadySec = 1.0;
  static const _countdownSec = 3.0;
  static const _overtimeSec = 8.0;
  static const _maxStepSec = 0.25;

  final Exercise exercise;
  final int seconds;
  final RepTracker tracker;

  MeasurePhase phase = MeasurePhase.setup;

  /// Restzeit von Countdown oder Messung.
  double left;

  /// Dauer jeder gültigen Wiederholung.
  final List<double> reps = [];
  int misses = 0;
  double? repStartMs;

  double? _lastMs;
  double _steady = 0, _overtime = 0;

  bool get paused =>
      phase == MeasurePhase.measuring &&
      tracker.state == TrackerState.searching;

  /// Verarbeitet ein Bild und liefert, was die Erkennung gemeldet hat.
  List<TrackerEvent> onFrame(PoseFrame frame) {
    final dt = _lastMs == null
        ? 0.0
        : ((frame.ms - _lastMs!) / 1000).clamp(0.0, _maxStepSec);
    _lastMs = frame.ms;
    final events = tracker.update(frame);
    switch (phase) {
      case MeasurePhase.setup:
        _steady = tracker.visible ? _steady + dt : 0;
        if (_steady >= _steadySec) {
          phase = MeasurePhase.countdown;
          left = _countdownSec;
        }
      case MeasurePhase.countdown:
        if (tracker.state == TrackerState.searching) {
          phase = MeasurePhase.setup;
          _steady = 0;
        } else if ((left -= dt) <= 0) {
          phase = MeasurePhase.measuring;
          left = seconds.toDouble();
          return const [];
        }
      case MeasurePhase.measuring:
        _measure(events, dt);
        return events;
      case MeasurePhase.done:
        break;
    }
    return const [];
  }

  void _measure(List<TrackerEvent> events, double dt) {
    for (final event in events) {
      switch (event) {
        case RepStarted(:final ms):
          repStartMs = ms;
        case RepCompleted(:final rep):
          reps.add(rep.seconds);
        case RepTooShallow():
          misses++;
        case TrackerReady() || TrackerLost():
          break;
      }
    }
    if (tracker.state != TrackerState.moving) repStartMs = null;
    if (tracker.visible && left > 0) left -= dt;
    if (left > 0) return;
    // Eine angefangene Wiederholung darf noch fertig werden.
    left = 0;
    _overtime += dt;
    if (tracker.state != TrackerState.moving || _overtime >= _overtimeSec) {
      phase = MeasurePhase.done;
    }
  }

  void stop() => phase = MeasurePhase.done;
}
