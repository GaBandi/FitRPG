import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/features/stretch/stretch.dart';
import 'package:fitness_rpg/features/stretch/stretch_screen.dart';
import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';
import '../training/fake_camera.dart';
import 'stretch_body.dart';

void main() {
  late FakePoseSource source;
  late FakeAudio audio;
  late Database database;
  Object? result = 'offen';

  setUp(() async {
    source = FakePoseSource();
    audio = FakeAudio();
    database = await openTestDatabase();
    result = 'offen';
  });
  tearDown(() => database.close());

  Future<void> open(WidgetTester tester, String name) async {
    tester.view.physicalSize = const Size(320 * 2, 568 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          poseSourceProvider.overrideWithValue(() => source),
          coachAudioProvider.overrideWithValue(() => audio),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await Navigator.of(context)
                      .push(StretchScreen.route()),
              child: const Text('Rast'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Rast'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pump();
    await tester.tap(find.text('Dehnen starten'));
    for (
      var i = 0;
      i < 50 && find.text('Seite 1 von 2').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Seite 1 von 2'), findsOneWidget);
  }

  Future<void> hold(
    WidgetTester tester,
    String id,
    double seconds, {
    double depth = .8,
    BodySide side = BodySide.left,
  }) async {
    for (var i = 0; i < seconds * 30; i++) {
      source.show(stretchPose(id, depth, side: side));
    }
    await tester.pump();
  }

  for (final (id, name) in [
    ('sidebend', 'Seitbeuge'),
    ('lunge', 'Hüftbeuger'),
  ]) {
    testWidgets('$name: beide Seiten gehalten meldet Erfolg', (tester) async {
      await open(tester, name);
      await hold(tester, id, 3);
      expect(find.text('Einatmen'), findsOneWidget);
      expect(audio.tone, isNotNull);
      await hold(tester, id, 19);
      expect(find.text('Seite 2 von 2'), findsOneWidget);
      expect(audio.tone, isNull);
      await hold(tester, id, 1, depth: 0);
      await hold(tester, id, 22, side: BodySide.right);
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(audio.played, contains(Cue.win));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(result, isTrue);
      expect(source.closed, isTrue);
      expect(audio.stopped, isTrue);
    });
  }

  testWidgets('Abbrechen meldet keinen Erfolg', (tester) async {
    await open(tester, 'Seitbeuge');
    await hold(tester, 'sidebend', 5);
    await tester.tap(find.byTooltip('Beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Dehnen starten'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('ohne Kamerafreigabe steht da, was zu tun ist', (tester) async {
    source.failure = const PoseSourceException('Bitte Kamera erlauben.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          poseSourceProvider.overrideWithValue(() => source),
          coachAudioProvider.overrideWithValue(() => audio),
        ],
        child: const MaterialApp(home: StretchScreen()),
      ),
    );
    await tester.scrollUntilVisible(find.text('Dehnen starten'), 100);
    await tester.tap(find.text('Dehnen starten'));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Bitte Kamera erlauben.'), findsOneWidget);
  });
}
