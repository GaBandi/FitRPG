import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/audio/tones.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:fitness_rpg/features/training/fight/enemy_art.dart';
import 'package:fitness_rpg/features/training/fight/fight_painters.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_rpg/features/training/training_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';
import 'demo_body.dart';
import 'fake_camera.dart';

void main() {
  late FakePoseSource source;
  late FakeAudio audio;
  late Database database;

  setUp(() async {
    // Sonst wartet der zweite Test auf Dateien aus der Uhr des ersten.
    rootBundle.clear();
    source = FakePoseSource();
    audio = FakeAudio();
    database = await openTestDatabase();
  });
  tearDown(() => database.close());

  Future<void> openFight(
    WidgetTester tester, {
    String? exercise,
    String? tones,
  }) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          poseSourceProvider.overrideWithValue(() => source),
          coachAudioProvider.overrideWithValue(() => audio),
        ],
        child: const MaterialApp(home: TrainingScreen()),
      ),
    );
    // Spielwelt und Einstellungen kommen über echte Dateizugriffe.
    for (var i = 0; i < 50 && find.text('Moosling').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    if (exercise != null) {
      await tester.tap(find.text(exercise));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
    }
    if (tones != null) {
      await tester.scrollUntilVisible(find.text(tones), 200);
      await tester.ensureVisible(find.text(tones));
      await tester.pump();
      await tester.tap(find.text(tones));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 5));
    }
    await tester.scrollUntilVisible(find.text('Kampf starten'), 200);
    await tester.tap(find.text('Kampf starten'));
    await tester.pumpAndSettle();
  }

  Future<void> stand(WidgetTester tester, double seconds) =>
      source.stand(tester, seconds);
  Future<void> squat(WidgetTester tester, double seconds) =>
      source.squat(tester, seconds);

  testWidgets('ein ganzer Kampf bis zum Sieg', (tester) async {
    await openFight(tester);
    source.show(null);
    await tester.pump();
    expect(find.text('Aufstellen'), findsOneWidget);
    expect(audio.said.last, contains('Schultern bis Knie'));

    await stand(tester, 1.5);
    expect(find.text('Gleich geht es los'), findsOneWidget);
    await stand(tester, 3.5);
    expect(find.text('Runde 1/3'), findsOneWidget);

    for (var i = 0; i < 30; i++) {
      source.show(squatPose(squatBend(i / 30, 5)));
    }
    expect(audio.tone, isNull, reason: 'kein Dauerton beim Üben');
    expect(audio.tones, ToneSet.bowl);
    await stand(tester, 1);

    await squat(tester, 5);
    expect(find.text('Perfekt'), findsOneWidget);
    expect(audio.played, contains(Cue.perfect));
    expect(audio.played, contains(Cue.bottom));
    EnemyArt enemy() => tester.widget(find.byType(EnemyArt));
    expect(enemy().hurt, greaterThan(0));
    expect(enemy().power, 1);

    // Zu flach: kein Treffer, dafür Spott.
    for (var i = 0; i <= 60; i++) {
      final full = squatBend(i / 30, 2);
      source.show(squatPose(standing + (full - standing) * .5));
    }
    await stand(tester, .3);
    expect(find.text('Zu flach'), findsOneWidget);
    expect(enemy().mock, greaterThan(0));

    for (var i = 0; i < 40 && find.text('Sieg!').evaluate().isEmpty; i++) {
      await squat(tester, 5);
    }
    expect(find.text('Sieg!'), findsOneWidget);
    expect(audio.tone, isNull);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Fertig'), 200);
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(source.closed, isTrue);
    expect(audio.stopped, isTrue);
  });

  testWidgets('pausiert sichtbar, wenn niemand im Bild ist', (tester) async {
    await openFight(tester);
    await stand(tester, 5);
    for (var i = 0; i < 40; i++) {
      source.show(null);
    }
    await tester.pump();
    expect(find.text('Pausiert'), findsOneWidget);
    expect(audio.played.last, Cue.paused);
    await stand(tester, 1);
    expect(find.text('Pausiert'), findsNothing);
  });

  testWidgets('spielt die Klangfarbe vor und merkt sie sich', (tester) async {
    await openFight(tester, tones: 'Harfe');
    expect(audio.played.take(5), [
      Cue.soon,
      Cue.down,
      Cue.soon,
      Cue.up,
      Cue.perfect,
    ]);
    expect(audio.tones, ToneSet.harp);
  });

  testWidgets('erklärt eine gesperrte Kamera', (tester) async {
    source.failure = const PoseSourceException('Die Kamera ist gesperrt.');
    await openFight(tester);
    expect(find.text('Die Kamera ist gesperrt.'), findsOneWidget);
    source.failure = null;
    await tester.tap(find.text('Noch einmal versuchen'));
    await tester.pumpAndSettle();
    source.show(null);
    await tester.pump();
    expect(find.text('Aufstellen'), findsOneWidget);
  });

  testWidgets('Liegestütze laufen quer und finden die Lage selbst', (
    tester,
  ) async {
    await openFight(tester, exercise: 'Liegestütze');
    expect(source.degrees, 90);
    source.show(null);
    await tester.pump();
    expect(audio.said.last, contains('quer'));
    final box = tester.renderObject<RenderBox>(find.text('Aufstellen'));
    final along =
        box.localToGlobal(const Offset(10, 0)) - box.localToGlobal(Offset.zero);
    expect(along.dx.abs(), lessThan(.01), reason: 'Text läuft quer');
    expect(along.dy, greaterThan(0));

    // Handy liegt andersherum.
    final upsideDown = Pose(
      image: pushupPose(stretched, turn: 180).image,
      world: [
        for (final p in pushupPose(stretched).world) PosePoint(-p.x, -p.y, p.z),
      ],
      aspect: 4 / 3,
    );
    for (var i = 0; i < 45; i++) {
      source.show(upsideDown);
    }
    await tester.pump();
    expect(source.degrees, 270);

    await source.plank(tester, 5);
    expect(find.text('Runde 1/3'), findsOneWidget);
    String? command() {
      final track = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<TrackPainter>()
          .single;
      expect(track.large, isTrue);
      return TrackPainter.command(track.pacer);
    }

    expect(command(), 'Bereit');
    for (var i = 0; i < 95; i++) {
      source.show(pushupPose(squatBend(i / 30, 5)));
    }
    await tester.pump();
    expect(command(), 'Hoch!');
    expect(
      audio.played.skip(audio.played.lastIndexOf(Cue.go) + 1),
      containsAllInOrder([Cue.soon, Cue.up]),
    );
    await source.plank(tester, .4);
    expect(command(), 'Bereit');
    await source.pushup(tester, 5);
    expect(find.text('Perfekt'), findsOneWidget);
    expect(audio.played, contains(Cue.perfect));
    // Bis in die Pause: Auch dort muss alles in die geringe Höhe passen.
    await source.plank(tester, 30);
    expect(find.text('Pause vor Runde 2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Sit-ups geben erst hoch und dann runter vor', (tester) async {
    await openFight(tester, exercise: 'Sit-ups');
    expect(source.degrees, 90);
    // Andersherum liegendes Handy: Die Knie zeigen im Bild nach unten.
    for (var i = 0; i < 45; i++) {
      source.show(situpPose(lying, turn: 180));
    }
    await tester.pump();
    expect(source.degrees, 270);

    await source.lie(tester, 5);
    expect(audio.said, contains('Runde 1. Langsam hoch, langsam runter.'));
    await source.situp(tester, 3, peak: 58);
    expect(find.text('Komm weiter hoch'), findsOneWidget);
    expect(audio.said, contains('Höher'));
    String? command() {
      final track = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<TrackPainter>()
          .single;
      return TrackPainter.command(track.pacer, upFirst: track.exercise.upFirst);
    }

    for (var i = 0; i < 45; i++) {
      source.show(situpPose(situpLean(i / 30, 5)));
    }
    await tester.pump();
    expect(command(), 'Hoch!');
    for (var i = 45; i < 95; i++) {
      source.show(situpPose(situpLean(i / 30, 5)));
    }
    await tester.pump();
    expect(command(), 'Runter');
    await source.lie(tester, .4);
    await source.situp(tester, 5);
    expect(find.text('Perfekt'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('dreht auf Knopfdruck, außer der Browser liegt schon quer', (
    tester,
  ) async {
    await openFight(tester);
    expect(source.degrees, 0);
    for (final next in [90, 270, 0, 90]) {
      await tester.tap(find.byTooltip('Handy drehen'));
      await tester.pump();
      expect(source.degrees, next);
    }
    tester.view.physicalSize = const Size(844 * 3, 390 * 3);
    await tester.pump();
    expect(source.degrees, 0);
    expect(find.byTooltip('Handy drehen'), findsNothing);
  });

  testWidgets('passt auf kleine Bildschirme mit großer Schrift', (
    tester,
  ) async {
    await openFight(tester);
    tester.view.physicalSize = const Size(375 * 2, 667 * 2);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    source.show(null);
    await tester.pump();
    await tester.tap(find.byTooltip('Handy drehen'));
    source.show(null);
    await tester.pump();
    expect(find.text('Aufstellen'), findsOneWidget);
    await stand(tester, 40);
    expect(find.text('Pause vor Runde 2'), findsOneWidget);
  });
}
