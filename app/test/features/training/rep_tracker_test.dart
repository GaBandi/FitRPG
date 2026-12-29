import 'dart:math';

import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_rpg/features/training/motion/rep_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_body.dart';

class MotionRun {
  final events = <TrackerEvent>[];
  List<RepMeasurement> get reps => [
    for (final e in events)
      if (e is RepCompleted) e.rep,
  ];
  int count<T>() => events.whereType<T>().length;
}

/// Spielt Kniebeugen ab: eine Sekunde stehen, dann jede mit 0,6 s Abstand.
MotionRun play(
  List<({double dip, double seconds})> plan, {
  int fps = 30,
  double noise = 0,
  double standSeconds = 1,
  double? lean,
  bool feet = true,
  bool Function(double ms)? drop,
}) {
  final tracker = RepTracker(const Squat()), run = MotionRun();
  final random = Random(7);
  var ms = 0.0;
  void step(double bend, {double? lean}) {
    final noisy = bend + (random.nextDouble() * 2 - 1) * noise;
    final hidden = drop?.call(ms) ?? false;
    run.events.addAll(
      tracker.update(
        PoseFrame(ms, hidden ? null : squatPose(noisy, lean: lean, feet: feet)),
      ),
    );
    ms += 1000 / fps;
  }

  void stand(double seconds) {
    for (var i = 0; i < seconds * fps; i++) {
      step(standing);
    }
  }

  stand(standSeconds);
  for (final r in plan) {
    for (var i = 0; i <= r.seconds * fps; i++) {
      step(squatBend(i / fps, r.seconds, dip: r.dip), lean: lean);
    }
    stand(0.6);
  }
  return run;
}

List<({double dip, double seconds})> times(int n, double dip, double seconds) =>
    List.filled(n, (dip: dip, seconds: seconds));

void main() {
  test('zählt 10 Kniebeugen trotz Zittern, auch mit wenig Bildern', () {
    for (final fps in [10, 15, 30, 60]) {
      final run = play(times(10, 80, 3), fps: fps, noise: 4);
      expect(run.reps, hasLength(10), reason: '$fps Bilder/s');
      expect(run.count<RepTooShallow>(), 0);
    }
  });

  test('gemessene Dauer stimmt auf 15 %', () {
    for (final seconds in [2.0, 4.0, 6.0]) {
      final r = play(times(1, 80, seconds)).reps.single;
      expect(
        r.down + r.hold + r.up,
        closeTo(seconds, seconds * 0.15 + 0.1),
        reason: '$seconds s',
      );
    }
  });

  test('zu flach ist kein Treffer', () {
    final run = play([...times(2, 80, 5), ...times(1, 130, 3)]);
    expect(run.reps, hasLength(2));
    expect(run.count<RepTooShallow>(), 1);
  });

  test('Stillstehen und Zittern zählen nicht', () {
    final run = play([], standSeconds: 30, noise: 6);
    expect(run.reps, isEmpty);
    expect(run.count<RepTooShallow>(), 0);
  });

  test('kurzer Aussetzer schadet nicht, langer wird nicht gewertet', () {
    final short = play(times(1, 80, 5), drop: (t) => t > 2500 && t < 2900);
    expect(short.reps, hasLength(1));
    final long = play(times(1, 80, 5), drop: (t) => t > 3000 && t < 4500);
    expect(long.reps, isEmpty);
    expect(long.count<TrackerLost>(), 1);
    expect(long.count<RepTooShallow>(), 0);
  });

  test('zählt und misst auch ohne Füße im Bild', () {
    final whole = play(times(4, 82, 4.3)).reps;
    final close = play(times(4, 82, 4.3), feet: false).reps;
    expect(whole, hasLength(4));
    expect(close, hasLength(4));
    expect(close[1].seconds, closeTo(whole[1].seconds, 0.6));
    expect(close[1].depth, closeTo(whole[1].depth, 0.15));
  });

  test('starkes Vorbeugen senkt die Haltung', () {
    final good = play(times(1, 80, 4)).reps.single;
    final bad = play(times(1, 80, 4), lean: 70).reps.single;
    expect(good.posture!.score, greaterThan(0.9));
    expect(bad.posture!.score, lessThan(0.5));
  });
}
