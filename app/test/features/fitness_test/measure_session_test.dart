import 'package:fitness_rpg/features/fitness_test/measure_session.dart';
import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:flutter_test/flutter_test.dart';

import '../training/demo_body.dart';

void main() {
  late MeasureSession session;
  late double ms;
  setUp(() {
    session = MeasureSession(const Squat(), seconds: 40);
    ms = 0;
  });

  void frames(double seconds, Pose? Function(double t) pose) {
    for (var i = 0; i < seconds * 30; i++) {
      session.onFrame(PoseFrame(ms += 1000 / 30, pose(i / 30)));
    }
  }

  void squats(double seconds, double each) =>
      frames(seconds, (t) => squatPose(squatBend(t % (each + .3), each)));

  test('misst 40 Sekunden und lässt die letzte Wiederholung zu Ende', () {
    frames(4.5, (_) => squatPose(standing));
    expect(session.phase, MeasurePhase.measuring);
    squats(50, 4);
    expect(session.phase, MeasurePhase.done);
    expect(session.reps.length, inInclusiveRange(9, 10));
    expect(session.reps.first, closeTo(4, .4));
  });

  test('ohne Sicht steht die Uhr', () {
    frames(4.5, (_) => squatPose(standing));
    frames(5, (_) => squatPose(standing));
    final left = session.left;
    frames(20, (_) => null);
    expect(session.paused, isTrue);
    expect(session.left, closeTo(left, .1));
  });
}
