import 'dart:math';

import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/fight/pacer.dart';
import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/phone_turn.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_rpg/features/training/motion/rep_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_body.dart';

({List<RepMeasurement> reps, int shallow}) situps(
  int n,
  double seconds, {
  double peak = 15,
  double noise = 0,
  bool facingRight = false,
}) {
  final tracker = RepTracker(const Situp()), reps = <RepMeasurement>[];
  final random = Random(1);
  var shallow = 0;
  for (var i = 0; i < (1 + n * (seconds + .6)) * 30; i++) {
    final t = i / 30 - 1;
    final lean = t < 0
        ? lying
        : situpLean(t % (seconds + .6), seconds, peak: peak);
    final pose = situpPose(
      lean + noise * (random.nextDouble() * 2 - 1),
      facingRight: facingRight,
    );
    for (final e in tracker.update(PoseFrame(i * 1000 / 30, pose))) {
      if (e is RepCompleted) reps.add(e.rep);
      if (e is RepTooShallow) shallow++;
    }
  }
  return (reps: reps, shallow: shallow);
}

TrackerState after(Pose pose) {
  final tracker = RepTracker(const Situp());
  for (var i = 0; i < 60; i++) {
    tracker.update(PoseFrame(i * 33, pose));
  }
  return tracker.state;
}

void main() {
  test('zählt Sit-ups in beide Richtungen und misst ihre Dauer', () {
    for (final seconds in [2.0, 5.0]) {
      for (final facingRight in [false, true]) {
        final (:reps, :shallow) = situps(
          5,
          seconds,
          noise: 2,
          facingRight: facingRight,
        );
        expect(reps, hasLength(5), reason: '$seconds s');
        expect(shallow, 0);
        expect(reps[1].seconds, closeTo(seconds, seconds * .25 + .1));
        expect(reps[1].depth, greaterThan(.9));
        expect(reps[1].posture, isNull);
      }
    }
  });

  test('nur die Schultern anheben reicht nicht', () {
    final (:reps, :shallow) = situps(3, 3, peak: 58);
    expect(reps, isEmpty);
    expect(shallow, 3);
  });

  test('beginnt nur in Rückenlage von der Seite', () {
    expect(after(situpPose(lying)), TrackerState.ready);
    expect(after(situpPose(20)), TrackerState.searching);
    expect(after(situpPose(lying, yaw: 10)), TrackerState.searching);
    expect(after(squatPose(standing)), TrackerState.searching);
    expect(after(pushupPose(stretched)), TrackerState.searching);
  });

  test('Aufstehen beendet die Zählung', () {
    final tracker = RepTracker(const Situp());
    for (var i = 0; i < 100; i++) {
      final pose = i < 40 ? situpPose(lying) : squatPose(standing);
      tracker.update(PoseFrame(i * 33, pose));
    }
    expect(tracker.state, TrackerState.searching);
  });

  test('die Lage des Handys folgt den Knien, nicht den Armen', () {
    int? missing(Pose pose) => const Situp().missingTurn(pose);
    for (final turn in [0, 90, 180, 270]) {
      for (final facingRight in [false, true]) {
        // Das Bild ist um [turn] gedreht, es fehlt der Rest bis zum Kreis.
        expect(
          missing(
            situpPose(
              lying,
              turn: turn,
              facingRight: facingRight,
              armsUp: true,
            ),
          ),
          (360 - turn) % 360,
        );
      }
    }
    // Zur Decke gestreckte Arme würden sonst das Bild umdrehen.
    expect(PhoneTurnFinder.missingTurn(situpPose(lying, armsUp: true)), 180);
    expect(missing(situpPose(20)), isNull);
    expect(missing(squatPose(standing)), isNull);
  });

  test('der Takt gibt erst hoch und dann runter vor', () {
    final pacer = Pacer(), cues = <Cue>[];
    for (var i = 0; i < 210; i++) {
      final t = i / 30 - 2;
      cues.addAll(
        pacer.update(
          i * 1000 / 30,
          running: true,
          // Erkannt wird der Beginn erst kurz nach dem Losgehen.
          repStartMs: t < .4 ? null : 2000,
          depth: t < 0 ? 0 : targetDepth(t * 1000),
          upFirst: true,
        ),
      );
    }
    expect(cues.where((c) => c == Cue.up || c == Cue.down).take(2), [
      Cue.up,
      Cue.down,
    ]);
  });
}
