import 'dart:async';

import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_rpg/features/training/training_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';
import 'demo_body.dart';

class FakePoseSource implements PoseSource {
  PoseSourceException? failure;
  bool closed = false;
  double ms = 0;
  final _frames = StreamController<PoseFrame>.broadcast(sync: true);

  void show(Pose? pose) {
    ms += 1000 / 30;
    _frames.add(PoseFrame(ms, pose));
  }

  @override
  double get aspect => 9 / 16;
  @override
  String? cameraId = 'front';
  @override
  List<PoseCamera> get cameras => [
    (id: 'front', label: 'Frontkamera'),
    (id: 'wide', label: 'Weitwinkel hinten'),
  ];
  @override
  Stream<PoseFrame> get frames => _frames.stream;
  @override
  Widget buildPreview() => const ColoredBox(color: Color(0xFF50605A));
  @override
  Future<void> open({String? cameraId}) async {
    if (failure case final failure?) throw failure;
    this.cameraId = cameraId ?? this.cameraId;
  }

  @override
  Future<void> close() async => closed = true;
}

class FakeAudio implements CoachAudio {
  final said = <String>[];
  final played = <Cue>[];
  double? tone;
  bool stopped = false;

  @override
  Future<void> start() async {}
  @override
  void follow(double depth, {required bool active}) =>
      tone = active ? depth : null;
  @override
  void play(Cue cue) => played.add(cue);
  @override
  void say(String text) => said.add(text);
  @override
  Future<void> stop() async => stopped = true;
}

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

  Future<void> openFight(WidgetTester tester) async {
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
    await tester.scrollUntilVisible(find.text('Kampf starten'), 200);
    await tester.tap(find.text('Kampf starten'));
    await tester.pumpAndSettle();
  }

  Future<void> stand(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      source.show(squatPose(standing));
    }
    await tester.pump();
  }

  Future<void> squat(WidgetTester tester, double seconds) async {
    for (var i = 0; i <= seconds * 30; i++) {
      source.show(squatPose(squatBend(i / 30, seconds)));
    }
    await stand(tester, 0.3);
  }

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
    expect(audio.tone, isNotNull);
    await stand(tester, 1);

    await squat(tester, 5);
    expect(find.text('Perfekt'), findsOneWidget);
    expect(audio.played, contains(Cue.perfect));
    expect(audio.played, contains(Cue.bottom));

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
}
