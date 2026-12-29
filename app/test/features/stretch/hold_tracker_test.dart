import 'dart:math';

import 'package:fitness_rpg/features/stretch/hold_tracker.dart';
import 'package:fitness_rpg/features/stretch/stretch.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:flutter_test/flutter_test.dart';

import '../training/demo_body.dart';
import 'stretch_body.dart';

/// Spielt Bewegungen vor und merkt sich die Haltezeit nach jedem Bild.
class _Player {
  _Player(Stretch stretch, {this.fps = 30, this.noise = 0})
    : tracker = HoldTracker(stretch);

  final HoldTracker tracker;
  final double fps, noise;
  final events = <HoldEvent>[];
  final _random = Random(7);
  double ms = 0, depth = 0;

  void show(Pose? pose) {
    events.addAll(tracker.update(PoseFrame(ms, pose)));
    ms += 1000 / fps;
  }

  void move(
    double seconds,
    double to, {
    BodySide side = BodySide.left,
    double sway = 0,
  }) {
    final from = depth, n = (seconds * fps).round();
    for (var i = 1; i <= n; i++) {
      depth = from + (to - from) * i / n;
      show(
        stretchPose(
          tracker.stretch.id,
          depth + sway * sin(i / fps * 7),
          side: side,
          noise: () => (_random.nextDouble() * 2 - 1) * noise,
        ),
      );
    }
  }
}

void main() {
  for (final stretch in stretches) {
    group(stretch.name, () {
      for (final fps in [8.0, 15.0, 30.0, 60.0]) {
        test('beide Seiten zählen trotz Zittern bei $fps Bildern', () {
          final p = _Player(stretch, fps: fps, noise: .004)
            ..move(1, 0)
            ..move(1.5, .8)
            ..move(22, .8)
            ..move(1.5, 0)
            ..move(1.5, .8, side: BodySide.right)
            ..move(22, .8, side: BodySide.right);
          expect(p.tracker.state, HoldState.done);
          expect(p.tracker.sides.map((s) => s.side), BodySide.values);
          expect(p.tracker.sides.every((s) => s.calm > .9), isTrue);
          expect(p.events.where((e) => e == HoldEvent.sideDone).length, 2);
        });
      }

      test('Stehen füllt den Kreis nicht', () {
        final p = _Player(stretch, noise: .004)..move(20, 0);
        expect(p.tracker.held, 0);
      });

      test('beim Wackeln wartet der Kreis', () {
        final p = _Player(stretch)
          ..move(1.5, .7)
          ..move(8, .7);
        final before = p.tracker.held;
        expect(before, greaterThan(6000));
        p.move(5, .7, sway: .35);
        final swayed = p.tracker.held;
        expect(swayed, greaterThanOrEqualTo(before));
        expect(swayed - before, lessThan(1500));
        p.move(3, .7);
        expect(p.tracker.held, greaterThan(swayed));
      });

      test('Verlassen und fehlende Sicht halten die Zeit nur an', () {
        final p = _Player(stretch)
          ..move(1.5, .8)
          ..move(6, .8)
          ..move(1, 0);
        final before = p.tracker.held;
        for (var i = 0; i < 90; i++) {
          p.show(null);
        }
        expect(p.tracker.problem, HoldProblem.nobody);
        expect(p.tracker.held, before);
        p
          ..move(1, .8)
          ..move(3, .8);
        expect(p.tracker.held, greaterThan(before));
      });

      test('Weiterhalten zählt nicht als zweite Seite', () {
        final p = _Player(stretch)
          ..move(1, .8)
          ..move(50, .8);
        expect(p.tracker.sides, hasLength(1));
      });

      test('Kniebeugen füllen den Kreis nicht', () {
        final p = _Player(stretch);
        for (var i = 0; i < 300; i++) {
          p.show(squatPose(90));
        }
        expect(p.tracker.held, 0);
      });
    });
  }

  test('Seitbeuge: dieselbe Seite zählt nicht zweimal', () {
    final p = _Player(const SideBend())
      ..move(1, .8)
      ..move(22, .8)
      ..move(1, 0)
      ..move(1, .8)
      ..move(22, .8);
    expect(p.tracker.sides, hasLength(1));
    expect(p.tracker.problem, HoldProblem.sameSide);
  });

  test('Hüftbeuger: vertauschte Beine in einzelnen Bildern stören nicht', () {
    final p = _Player(const HipFlexor());
    for (var i = 0; i < 300; i++) {
      p.show(
        stretchPose(
          'lunge',
          .8,
          side: i % 7 == 0 ? BodySide.right : BodySide.left,
        ),
      );
    }
    expect(p.tracker.held, greaterThan(8500));
  });
}
