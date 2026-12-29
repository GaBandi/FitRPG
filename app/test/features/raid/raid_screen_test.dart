import 'dart:async';

import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/core/comic.dart';
import 'package:fitness_rpg/features/raid/raid_link.dart';
import 'package:fitness_rpg/features/raid/raid_screen.dart';
import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';
import '../training/fake_camera.dart';

class _Silent implements RaidSocket {
  _Silent(this.address);
  final Uri address;
  final out = StreamController<String>();
  final done = Completer<int>();
  @override
  Stream<String> get messages => out.stream;
  @override
  Future<int> get closed => done.future;
  @override
  void send(String text) {}
  @override
  void close() {}
}

void main() {
  late Database database;
  late FakePoseSource camera;
  late List<_Silent> sockets;

  setUp(() async {
    rootBundle.clear();
    database = await openTestDatabase();
    camera = FakePoseSource();
    sockets = [];
  });
  tearDown(() => database.close());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    String server = '',
    String? invite,
  }) async {
    tester.view.physicalSize = const Size(375 * 3, 667 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          poseSourceProvider.overrideWithValue(() => camera),
          coachAudioProvider.overrideWithValue(FakeAudio.new),
          raidConnectProvider.overrideWithValue((address) {
            sockets.add(_Silent(address));
            return sockets.last;
          }),
        ],
        child: MaterialApp(
          theme: comicTheme(),
          home: RaidScreen(server: server, invite: invite),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.text(text);
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.tap(finder.first);
    await settle(tester);
  }

  testWidgets('ohne Server bleibt der Übungsraid', (tester) async {
    await open(tester);
    expect(find.text('Raid eröffnen'), findsNothing);
    await tap(tester, 'Übungsraid starten');
    expect(find.textContaining('simuliert'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bot Tom'), 150);
    await tap(tester, 'Ich bin bereit');
    camera.show(null);
    await tester.pump();
    expect(find.textContaining('Start in'), findsOneWidget);
    await tester.tap(find.byTooltip('Rückzug'));
    await settle(tester);
    expect(find.text('Kampf läuft, einsteigen'), findsOneWidget);
    await tester.tap(find.byTooltip('Raid verlassen'));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('eine Einladung führt mit Spitznamen in den Raid', (
    tester,
  ) async {
    await open(tester, server: 'wss://raid.test', invite: 'K7RMA');
    await tap(tester, 'Beitreten');
    expect(sockets, isEmpty);
    expect(find.textContaining('Spitznamen'), findsOneWidget);
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await settle(tester);
    final name = find.widgetWithText(TextField, 'Dein Spitzname');
    await tester.scrollUntilVisible(
      name,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(name, 'Jo & Co');
    // Der Hinweis verdeckt unten sonst den Knopf.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tap(tester, 'Beitreten');
    final address = sockets.single.address;
    expect(address.path, '/raid/K7RMA');
    expect(address.queryParameters['name'], 'Jo & Co');
    // Der Hinweis verdeckt unten sonst den Knopf.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(address.queryParameters.containsKey('neu'), isFalse);
    sockets.single.done.complete(4004);
    await settle(tester);
    expect(find.textContaining('gibt es nicht mehr'), findsOneWidget);
    await tap(tester, 'Zurück');
    expect(find.textContaining('Zu groß'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
