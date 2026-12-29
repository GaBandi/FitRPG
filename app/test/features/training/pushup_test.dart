import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/phone_turn.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_rpg/features/training/motion/rep_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_body.dart';

List<RepMeasurement> pushups(int n, double seconds, {double hipBend = 0}) {
  final tracker = RepTracker(const Pushup()), reps = <RepMeasurement>[];
  for (var i = 0; i < (1 + n * (seconds + .6)) * 30; i++) {
    final t = i / 30 - 1;
    final bend = t < 0
        ? stretched
        : squatBend(t % (seconds + .6), seconds, dip: 80);
    final pose = pushupPose(bend, hipBend: hipBend);
    for (final e in tracker.update(PoseFrame(i * 1000 / 30, pose))) {
      if (e is RepCompleted) reps.add(e.rep);
    }
  }
  return reps;
}

void main() {
  test('zählt Liegestütze und misst ihre Dauer', () {
    for (final seconds in [2.0, 4.0]) {
      final reps = pushups(5, seconds);
      expect(reps, hasLength(5), reason: '$seconds s');
      expect(reps[1].seconds, closeTo(seconds, seconds * .2 + .1));
      expect(reps[1].depth, greaterThan(.9));
    }
  });

  test('durchhängende Hüfte senkt die Haltung', () {
    expect(pushups(1, 4).single.posture!.score, greaterThan(.9));
    final bad = pushups(1, 4, hipBend: -30).single.posture!;
    expect(bad.score, lessThan(.5));
  });

  test('Stehen ist keine Startposition für Liegestütze', () {
    final tracker = RepTracker(const Pushup());
    for (var i = 0; i < 60; i++) {
      tracker.update(PoseFrame(i * 33, squatPose(standing)));
    }
    expect(tracker.state, TrackerState.searching);
  });

  group('Lage des Handys', () {
    int? find(int ui, int turn, {double bend = 165, double visibility = .95}) {
      final finder = PhoneTurnFinder();
      for (var i = 0; i < 60; i++) {
        final pose = pushupPose(bend, turn: turn, visibility: visibility);
        final next = finder.onFrame(PoseFrame(i * 33, pose), ui);
        if (next != null) return next;
      }
      return null;
    }

    test('wird aus den Armen erkannt', () {
      expect(find(90, 0), isNull);
      // Das Bild steht kopf: Das Handy liegt auf der anderen Seite.
      expect(find(90, 180), 270);
      expect(find(270, 180), 90);
      // Der Körper liegt um 90 Grad gedreht in der Anzeige, die Oberfläche
      // muss dieselbe Drehung mitmachen.
      expect(find(0, 90), 90);
      expect(find(0, 270), 270);
      expect(find(90, 270), 0);
      expect(find(0, 180), isNull);
    });
    test('bleibt bei gebeugten oder verdeckten Armen', () {
      expect(find(90, 180, bend: 95), isNull);
      expect(find(90, 180, visibility: .3), isNull);
    });
  });
}
