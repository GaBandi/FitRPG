import 'dart:math';

import 'package:fitness_rpg/app.dart';
import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/core/save_store.dart';
import 'package:fitness_rpg/features/steps/step_ledger.dart';
import 'package:fitness_rpg/features/steps/step_providers.dart';
import 'package:fitness_rpg/features/steps/test_steps.dart';
import 'package:fitness_rpg/features/stretch/stretch.dart';
import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:fitness_rpg/features/world/world_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';
import '../stretch/stretch_body.dart';
import '../training/fake_camera.dart';

void main() {
  late Database database;
  late FakePoseSource camera;
  late FakeStepSource source;
  final now = DateTime(2026, 6, 10, 12);

  setUp(() async {
    rootBundle.clear();
    database = await openTestDatabase();
    camera = FakePoseSource();
    source = FakeStepSource(() => now);
  });
  tearDown(() => database.close());

  /// Datenbank und Spielwelt antworten in echter Zeit.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    double scale = 1,
    bool testTools = false,
  }) async {
    tester.view.physicalSize = const Size(375 * 3, 667 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          stepSourceProvider.overrideWithValue(source),
          stepLedgerProvider.overrideWithValue(
            StepLedger(database, source, now: () => now),
          ),
          randomProvider.overrideWithValue(Random(1)),
          clockProvider.overrideWithValue(() => now),
          poseSourceProvider.overrideWithValue(() => camera),
          coachAudioProvider.overrideWithValue(FakeAudio.new),
          if (testTools) testStepsProvider.overrideWithValue((_) async {}),
        ],
        child: const FitnessRpgApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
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

  Future<void> toTop(WidgetTester tester) async {
    // Die ersten Sprünge korrigieren nur geschätzte Höhen.
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    for (var i = 0; i < 10; i++) {
      position.jumpTo(0);
      await settle(tester);
      if (position.pixels == 0) return;
    }
  }

  /// Sucht im obersten Bildschirm von oben nach unten.
  Future<void> see(WidgetTester tester, Finder finder) async {
    final list = find.byType(Scrollable).last;
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await settle(tester);
    await tester.scrollUntilVisible(finder, 150, scrollable: list);
    expect(finder, findsOneWidget);
  }

  testWidgets('von den Schritten über den Test bis zur Beute', (tester) async {
    source.walk(DateTime(2026, 6, 10, 9), 1600);
    await open(tester);
    expect(find.text('1.600 Schritte im Vorrat'), findsOneWidget);

    await tap(tester, find.text('Ziel auf der Karte wählen'));
    await tap(tester, find.text('Birkenweiler · 1.500 Schritte'));
    await tap(tester, find.text('Losgehen, 1.500 Schritte'));
    expect(find.text('100 Schritte im Vorrat'), findsOneWidget);
    expect(find.text('Offene Kämpfe', skipOffstage: false), findsOneWidget);

    // Der erste Kampf führt zuerst in den Einstiegstest.
    await tap(tester, find.text('Moosling'));
    expect(find.text('Wie fit bist du gerade?'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.text('Nein').at(i));
    }
    await tap(tester, find.text('Weiter'));
    await tap(tester, find.text('Weiter'));
    await tap(tester, find.text('Ich bin warm'));
    await camera.stand(tester, 4.5);
    for (var i = 0; i < 7; i++) {
      await camera.squat(tester, 5);
    }
    await tap(tester, find.text('Ich höre auf'));
    expect(find.text('7 Kniebeugen'), findsOneWidget);
    expect(find.textContaining('Einstufung 8'), findsOneWidget);
    await tap(tester, find.text('Nächste Übung'));

    // An der Wand kann die Kamera nicht messen.
    expect(find.text('An der Wand'), findsNothing);
    await tap(tester, find.text('Weiter'));
    await tap(tester, find.text('Weiter'));
    expect(camera.degrees, 90);
    await camera.plank(tester, 4.5);
    for (var i = 0; i < 6; i++) {
      await camera.pushup(tester, 5);
    }
    await tap(tester, find.text('Ich höre auf'));
    expect(find.text('6 Liegestütze'), findsOneWidget);
    await tap(tester, find.text('Nächste Übung'));

    await tap(tester, find.text('Weiter'));
    await tap(tester, find.text('Weiter'));
    await camera.lie(tester, 4.5);
    for (var i = 0; i < 6; i++) {
      await camera.situp(tester, 5);
    }
    await tap(tester, find.text('Ich höre auf'));
    expect(find.text('6 Sit-ups'), findsOneWidget);
    await tap(tester, find.text('Fertig'));

    expect(find.text('Heute noch 4 Kämpfe'), findsOneWidget);
    await tap(tester, find.text('Kampf starten'));
    await camera.stand(tester, 5);
    for (var i = 0; i < 40 && find.text('Sieg!').evaluate().isEmpty; i++) {
      await camera.squat(tester, 5);
    }
    await settle(tester);
    expect(find.text('Sieg!'), findsOneWidget);
    expect(find.text('+40 Erfahrung'), findsOneWidget);
    expect(find.text('Noch einmal', skipOffstage: false), findsNothing);
    expect(
      find.textContaining('Freundschaftspunkt', skipOffstage: false),
      findsWidgets,
    );
    await tap(tester, find.text('Weiter'));

    // Zurück auf der Karte ist der Kampf verschwunden, Beinhard wartet noch.
    expect(find.text('Moosling', skipOffstage: false), findsNothing);
    expect(find.text('Beinhard', skipOffstage: false), findsOneWidget);
    await tap(tester, find.text('Dorfschmied'));
    expect(find.text('Lederwams'), findsOneWidget);
    expect(find.text('Jagdspeer', skipOffstage: false), findsOneWidget);
  });

  testWidgets('Ja bei der Sicherheit rät zum Arzt statt zur Messung', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.textContaining('Mach den Einstiegstest'));
    await tap(tester, find.text('Ja').first);
    await tap(tester, find.text('Nein').at(1));
    await tap(tester, find.text('Nein').at(2));
    await tap(tester, find.text('Weiter'));
    expect(find.text('Erst abklären'), findsOneWidget);
    await tap(tester, find.text('Verstanden'));
    expect(find.textContaining('Mach den Einstiegstest'), findsNothing);
  });

  /// Ein Spielstand, in dem der Moosling fast eingezogen ist und der
  /// Steintroll schon neun gemeinsame Kämpfe hinter sich hat.
  /// An den Tagen [active] war er in dieser Woche schon aktiv.
  Future<void> saveWithFriends(
    WidgetTester tester, {
    List<String> active = const [],
  }) => tester.runAsync(() async {
    final fight = {'enemy': 'moosling', 'life': 5, 'hero': false};
    await SaveStore(database).write(
      'world',
      SaveDocument(
        version: 1,
        data: {
          'xp': 40,
          'gold': 0,
          'bank': 0,
          'place': 'birkenweiler',
          'trip': null,
          'visited': ['grenzlager', 'birkenweiler'],
          'cleared': <String>[],
          'walked': ['grenzlager__birkenweiler'],
          'met': ['grenzlager__birkenweiler#0'],
          'owned': ['knueppel'],
          'equipped': {'weapon': 'knueppel'},
          'fights': [
            {...fight, 'key': 'repeat:0'},
          ],
          'chests': <String, String>{},
          'fitness': {
            'squat': {'tested': .5, 'share': .5, 'variant': 'full'},
            'pushup': {'tested': .5, 'share': .5, 'variant': 'full'},
            'situp': {'tested': .5, 'share': .5, 'variant': 'full'},
          },
          'testDay': '2026-06-01',
          'safetyHold': false,
          'quickWins': 0,
          'winsWithoutItem': 0,
          'fightDay': null,
          'fightsToday': 0,
          'counter': 1,
          'friendship': {'moosling': 4, 'steintroll': 5},
          'partnerFights': {'steintroll': 9},
          'partner': null,
          'fire': {
            'goal': null,
            'nextGoal': null,
            'streak': 0,
            'best': 0,
            'total': 0,
            'logs': 1,
            'paused': false,
            'news': <String>[],
            'open': '2026-06-08',
            'days': active,
            'stretchDays': <String>[],
          },
        },
      ),
    );
  });

  testWidgets('Partner wählen, gemeinsam gewinnen, neuer Freund zieht ein', (
    tester,
  ) async {
    await saveWithFriends(tester);
    await open(tester);
    await tap(tester, find.text('1 von 7 Monstern eingezogen'));
    await see(tester, find.text('Freundschaft 4 von 5'));
    await tap(tester, find.text('Mitnehmen'));
    expect(find.text('Bleibt im Gym'), findsOneWidget);
    await tester.tap(find.text('Held'));
    await settle(tester);
    expect(find.text('110 Leben'), findsOneWidget);
    await tester.tap(find.text('Burg'));
    await settle(tester);
    await toTop(tester);

    await tap(tester, find.text('Moosling'));
    await tap(tester, find.text('Wechseln'));
    await tap(tester, find.text('Ohne Partner'));
    expect(find.text('Niemand dabei'), findsOneWidget);
    await tap(tester, find.text('Wechseln'));
    await tap(tester, find.text('Steintroll'));
    expect(find.text('+10 Leben'), findsOneWidget);

    await tap(tester, find.text('Kampf starten'));
    await camera.stand(tester, 5);
    for (var i = 0; i < 5 && find.text('Sieg!').evaluate().isEmpty; i++) {
      await camera.squat(tester, 5);
    }
    await settle(tester);
    expect(
      find.textContaining('Moosling zieht in', skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.text(
        'Steintroll ist jetzt Partner Stufe 2: +15 Leben',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('Gym und Partnerwahl passen bei großer Schrift', (tester) async {
    await saveWithFriends(tester);
    await open(tester, scale: 2);
    await tap(tester, find.textContaining('Monstern eingezogen'));
    await tap(tester, find.text('Mitnehmen'));
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pump();
    expect(find.textContaining('Noch nicht verfügbar'), findsOneWidget);
    await tester.tap(find.text('Burg'));
    await settle(tester);
    await toTop(tester);
    await tap(tester, find.text('Moosling'));
    await tap(tester, find.text('Wechseln'));
    expect(find.text('Wer kommt mit?'), findsOneWidget);
  });

  testWidgets('der Partner feuert in der Pause an, auch auf kleinem Schirm', (
    tester,
  ) async {
    await saveWithFriends(tester);
    await open(tester);
    await tap(tester, find.textContaining('Monstern eingezogen'));
    await tap(tester, find.text('Mitnehmen'));
    await tester.tap(find.text('Burg'));
    await settle(tester);
    await toTop(tester);
    await tap(tester, find.text('Moosling'));
    await tap(tester, find.text('Kampf starten'));
    await camera.stand(tester, 36);
    expect(find.text('Langsam ist stark. Lass dir Zeit!'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('alle Ereignisse ausprobieren, Schrift $scale', (tester) async {
      await open(tester, scale: scale, testTools: true);
      await tap(tester, find.text('Alle Ereignisse herbeiholen'));
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);

      await toTop(tester);
      await tap(tester, find.text('Weg durch den Sumpf'));
      expect(find.text('Ein Hinweis auf den Boss'), findsOneWidget);
      await tap(tester, find.text('Über den Knüppeldamm'));
      await toTop(tester);
      expect(find.textContaining('erst noch 600 Schritte'), findsOneWidget);

      await toTop(tester);
      await tap(tester, find.text('Die Furt am Fluss'));
      await tap(tester, find.text('Durch die Furt'));
      expect(find.text('Offene Kämpfe', skipOffstage: false), findsOneWidget);

      await toTop(tester);
      await tap(tester, find.text('Jemand am Wegrand'));
      await tap(tester, find.text('Danke für den Tipp!'));
      expect(find.text('Ein kleines Geschenk'), findsOneWidget);
      await tap(tester, find.text('Einpacken'));
      expect(find.text('Jemand am Wegrand'), findsNothing);

      await toTop(tester);
      await tap(tester, find.text('Ruhige Wiese'));
      await tap(tester, find.text('Ohne Kamera auflockern'));
      for (var i = 0; i < 46; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await settle(tester);
      expect(find.text('Gut erholt'), findsOneWidget);
      await tap(tester, find.text('Einpacken'));
      expect(find.text('Ruhige Wiese'), findsNothing);
    });

    testWidgets('am Rastplatz vor der Kamera dehnen, Schrift $scale', (
      tester,
    ) async {
      Future<void> hold(double seconds, double depth, BodySide side) async {
        for (var i = 0; i < seconds * 30; i++) {
          camera.show(stretchPose('sidebend', depth, side: side));
        }
        await settle(tester);
      }

      await open(tester, scale: scale, testTools: true);
      await tap(tester, find.text('Alle Ereignisse herbeiholen'));
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);

      // Abbrechen lässt den Rastplatz offen.
      await toTop(tester);
      await tap(tester, find.text('Ruhige Wiese'));
      await tap(tester, find.widgetWithText(FilledButton, 'Dehnen'));
      await tester.pageBack();
      await settle(tester);
      expect(find.text('Gut erholt'), findsNothing);

      await toTop(tester);
      await tap(tester, find.text('Ruhige Wiese'));
      await tap(tester, find.widgetWithText(FilledButton, 'Dehnen'));
      await tap(tester, find.text('Dehnen starten'));
      await hold(22, .8, BodySide.left);
      await hold(1, 0, BodySide.left);
      await hold(22, .8, BodySide.right);
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(find.text('Gut erholt'), findsOneWidget);
      await tap(tester, find.text('Einpacken'));
      expect(find.text('Ruhige Wiese'), findsNothing);
    });

    testWidgets('Boss testen mit Übungswechsel, Schrift $scale', (
      tester,
    ) async {
      await open(tester, scale: scale, testTools: true);
      await tap(tester, find.text('Bosskampf testen'));
      await tap(tester, find.text('6'));
      expect(
        find.text('Runde 1: Panzer (geschwächt)', skipOffstage: false),
        findsOneWidget,
      );
      await tap(tester, find.text('Testkampf starten'));
      await camera.stand(tester, 5);
      expect(find.text('Panzer: ab 3 s'), findsOneWidget);
      expect(camera.degrees, 0);
      await camera.squat(tester, 1.5);
      expect(find.text('Abgeprallt'), findsOneWidget);
      for (var i = 0; i < 12 && camera.degrees == 0; i++) {
        await camera.squat(tester, 5);
      }
      // In der Pause dreht sich die Anzeige für die Liegestütze ins Querformat.
      expect(camera.degrees, 90);
      expect(find.textContaining('Handy quer'), findsOneWidget);
      await camera.plank(tester, 62);
      expect(find.text('Wechsel: Liegestütze'), findsOneWidget);
      for (var i = 0; i < 14 && camera.degrees != 0; i++) {
        await camera.pushup(tester, 5);
      }
      expect(camera.degrees, 0);
      await camera.stand(tester, 62);
      expect(find.text('Endspurt: Serie 0'), findsOneWidget);
      for (var i = 0; i < 14 && find.text('Sieg!').evaluate().isEmpty; i++) {
        await camera.squat(tester, 5);
      }
      await settle(tester);
      expect(find.text('Sieg!'), findsOneWidget);
      expect(
        find.textContaining('Das war ein Testkampf', skipOffstage: false),
        findsOne,
      );
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('Dehnen lässt sich jederzeit von der Startseite öffnen', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Dehnen'));
    expect(find.text('Dehnen starten'), findsOneWidget);
    await tap(tester, find.text('Hüftbeuger'));
    expect(find.textContaining('Ausfallschritt'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Burg'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Wochenziel wählen, pausieren, Truhe, Schrift $scale', (
      tester,
    ) async {
      await saveWithFriends(tester, active: ['2026-06-08', '2026-06-09']);
      await open(tester, scale: scale, testTools: true);
      await tap(tester, find.text('Dein Feuer'));
      await tap(tester, find.text('3 Tage'));
      await see(tester, find.text('2 von 3 aktiven Tagen'));
      await tap(tester, find.text('4 Tage'));
      expect(find.textContaining('Ab Montag gelten 4 Tage'), findsOneWidget);
      await tap(tester, find.text('Pause machen'));
      await tap(tester, find.text('Pause beenden'));
      // Nach der Pause genügen zwei Tage, und die sind schon da.
      await tester.pageBack();
      await settle(tester);
      await see(tester, find.text('1 Woche Streak'));
      await see(tester, find.text('Woche geschafft!'));
      await toTop(tester);
      await tap(tester, find.text('Wochentruhe'));
      await tap(tester, find.text('Einpacken'));
      expect(find.text('Wochentruhe'), findsNothing);
      await tap(tester, find.text('Eine Woche verpassen'));
      await tap(tester, find.text('Eine Woche verpassen'));
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      await see(tester, find.textContaining('ausgegangen'));
    });
  }

  testWidgets('ein Kampf macht den Tag aktiv und schafft das Wochenziel', (
    tester,
  ) async {
    await saveWithFriends(tester, active: ['2026-06-09']);
    await open(tester);
    await tap(tester, find.text('Dein Feuer'));
    await tap(tester, find.text('2 Tage'));
    await tester.pageBack();
    await settle(tester);
    await toTop(tester);
    await tap(tester, find.text('Moosling'));
    await tap(tester, find.text('Kampf starten'));
    await camera.stand(tester, 5);
    for (var i = 0; i < 5 && find.text('Sieg!').evaluate().isEmpty; i++) {
      await camera.squat(tester, 5);
    }
    await settle(tester);
    expect(
      find.textContaining('Wochenziel geschafft!', skipOffstage: false),
      findsOneWidget,
    );
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Kapitel 1: Etappen, Beutewahl, Schmiede, Schrift $scale', (
      tester,
    ) async {
      await open(tester, scale: scale, testTools: true);
      Future<void> skip() =>
          tap(tester, find.text('Zur nächsten Etappe springen'));

      await see(tester, find.text('Etappe 1-1'.toUpperCase()));
      await tap(tester, find.text('Der erste Schritt'));
      expect(find.text('Geschichte'), findsOneWidget);
      expect(find.textContaining('Die Große Esse'), findsOneWidget);
      await see(tester, find.text('1-7 Der hohle Thron'));
      await tester.pageBack();
      await settle(tester);

      await skip();
      await toTop(tester);
      await tap(tester, find.text('Etappe 1-1 geschafft'));
      expect(find.textContaining('Ohne Glut kein Eisen'), findsOneWidget);
      await tap(tester, find.text('Beute aussuchen'));
      expect(find.text('Such dir eins aus'), findsOneWidget);

      // Aufgeschoben bleibt die Wahl liegen.
      await tap(tester, find.text('Später entscheiden'));
      await tap(tester, find.text('Beute zum Aussuchen'));
      await tap(tester, find.text('Nehmen'));
      expect(find.text('Such dir eins aus'), findsNothing);
      expect(find.text('Beute zum Aussuchen'), findsNothing);

      // Bis zum Knochenwächter und seiner Macke.
      while (find.text('Knochenwächter').evaluate().isEmpty) {
        await skip();
        await toTop(tester);
        await tester.drag(find.byType(ListView).last, const Offset(0, -300));
        await settle(tester);
        final journey = ProviderScope.containerOf(
          tester.element(find.byType(ListView).last),
        ).read(worldProvider).value!;
        if (journey.fights.any((f) => f.enemy == 'knochenwaechter')) break;
      }
      await toTop(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ListView).last),
      );
      await tester.runAsync(container.read(worldProvider.notifier).skipTest);
      await settle(tester);
      await tap(tester, find.text('Knochenwächter'));
      await see(tester, find.text('Macke: Wachablösung'));
      await tap(tester, find.text('Umrüsten'));
      expect(find.text('Waffe'), findsOneWidget);
      await tester.pageBack();
      await settle(tester);
      await see(tester, find.text('Beides'));
      await tester.pageBack();
      await settle(tester);

      while (container.read(worldProvider).value!.stage != null) {
        await skip();
      }
      await toTop(tester);
      await see(tester, find.text('Kapitel geschafft!'));
      await tester.runAsync(
        () => container.read(saveStoreProvider).read('world').then((doc) async {
          final data = {...doc!.data, 'iron': 3, 'gold': 200};
          (data['owned'] as List).add('lederwams');
          await container
              .read(saveStoreProvider)
              .write('world', SaveDocument(version: 1, data: data));
        }),
      );
      container.invalidate(worldProvider);
      await settle(tester);
      await tester.tap(find.text('Held'));
      await settle(tester);
      await tap(tester, find.textContaining('Schmiede ·'));
      expect(find.text('3 Eisen'), findsOneWidget);
      final smelt = find.textContaining('Einschmelzen: +');
      await tap(tester, smelt);
      await tap(tester, find.widgetWithText(FilledButton, 'Einschmelzen'));
      await see(tester, find.textContaining(RegExp(r'^[45] Eisen')));
      await tap(tester, find.text('Schmieden'));
      expect(
        container
            .read(worldProvider)
            .value!
            .owned
            .where(
              (id) =>
                  container.read(worldProvider).value!.content.items[id]!.set !=
                  null,
            ),
        isNotEmpty,
      );
    });
  }

  testWidgets('ohne Testversion gibt es keine Abkürzungen', (tester) async {
    await open(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await tester.pump();
    expect(find.text('Testbereich'), findsNothing);
  });

  testWidgets('alles passt auch bei großer Schrift', (tester) async {
    source.walk(DateTime(2026, 6, 10, 9), 1000);
    await open(tester, scale: 2);
    await tap(tester, find.text('Ziel auf der Karte wählen'));
    await tap(tester, find.textContaining('Birkenweiler ·'));
    await tap(tester, find.textContaining('Losgehen'));
    expect(find.text('Unterwegs: Birkenweiler'), findsWidgets);
    await tester.tap(find.text('Burg'));
    await settle(tester);
    await tap(tester, find.textContaining('Erfahrung bis Level'));
    expect(find.text('Dein Held'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await tester.pump();
  });
}
