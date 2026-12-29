import 'dart:io';
import 'dart:math';

import 'package:fitness_rpg/core/backup.dart';
import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/core/save_store.dart';
import 'package:fitness_rpg/core/world.dart';
import 'package:fitness_rpg/features/steps/step_ledger.dart';
import 'package:fitness_rpg/features/steps/step_providers.dart';
import 'package:fitness_rpg/features/world/world_controller.dart';
import 'package:fitness_rpg/web/browser_steps.dart';
import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';

class _MemoryStore implements SaveStore {
  final _documents = <String, SaveDocument>{};
  @override
  Future<SaveDocument?> read(String area) async => _documents[area];
  @override
  Future<void> write(String area, SaveDocument document) async =>
      _documents[area] = document;
}

void main() {
  late Database database;
  late FakeStepSource source;
  late WorldRules rules;
  var now = DateTime(2026, 6, 10, 12);

  setUpAll(() async {
    rules = WorldRules(
      await WorldContent.load((f) => File('../content/data/$f').readAsString()),
    );
  });
  setUp(() async {
    now = DateTime(2026, 6, 10, 12);
    source = FakeStepSource(() => now);
    database = await openTestDatabase();
  });
  tearDown(() => database.close());

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        stepSourceProvider.overrideWithValue(source),
        stepLedgerProvider.overrideWithValue(
          StepLedger(database, source, now: () => now),
        ),
        worldRulesProvider.overrideWith((ref) => rules),
        randomProvider.overrideWithValue(Random(1)),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    container.listen(worldProvider, (_, _) {});
    return container;
  }

  Future<void> settle() async {
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test(
    'Schritte bringen voran und zählen nach Neustart nicht doppelt',
    () async {
      source.walk(DateTime(2026, 6, 10, 9), 1000);
      var app = open();
      await app.read(stepsProvider.future);
      await settle();
      expect(app.read(worldProvider).value!.bank, 1000);

      await app.read(worldProvider.notifier).travelTo('birkenweiler');
      expect(app.read(worldProvider).value!.stepsToTarget, 500);

      app.dispose();
      app = open();
      await app.read(stepsProvider.future);
      await settle();
      expect(app.read(worldProvider).value!.stepsToTarget, 500);

      source.walk(DateTime(2026, 6, 10, 11), 600);
      await app.read(stepsProvider.notifier).refresh();
      await settle();
      final journey = app.read(worldProvider).value!;
      expect(journey.place, 'birkenweiler');
      expect(journey.bank, closeTo(100, 1e-6));
    },
  );

  test('die Tagesgrenze gilt über mehrere Abgleiche', () async {
    final app = open();
    source.walk(DateTime(2026, 6, 10, 9), 11000);
    await app.read(stepsProvider.future);
    source.walk(DateTime(2026, 6, 10, 10), 3000);
    await app.read(stepsProvider.notifier).refresh();
    await settle();
    expect(app.read(worldProvider).value!.bank, 13000);
  });

  test('gleichzeitige Aktionen und Schritte gehen nicht verloren', () async {
    final app = open();
    await app.read(worldProvider.future);
    source.walk(DateTime(2026, 6, 10, 9), 1700);
    await Future.wait([
      app.read(stepsProvider.notifier).refresh(),
      app.read(worldProvider.notifier).travelTo('birkenweiler'),
      app.read(worldProvider.notifier).skipTest(),
    ]);
    await settle();
    final journey = app.read(worldProvider).value!;
    expect(journey.place, 'birkenweiler');
    expect(journey.untested, isEmpty);
    expect(journey.fights, hasLength(2));
  });

  test('Schritte vom Sonntag retten die Woche noch am Montag', () async {
    now = DateTime(2026, 6, 8, 8);
    var app = open();
    await app.read(stepsProvider.future);
    await app.read(worldProvider.notifier).setWeekGoal(2);
    source.walk(DateTime(2026, 6, 9, 9), 6000);
    now = DateTime(2026, 6, 14, 10);
    await app.read(stepsProvider.notifier).refresh();
    await settle();
    expect(app.read(worldProvider).value!.fire.activeDays('2026-06-14'), 1);
    app.dispose();

    // Sonntagabend gelaufen, Montag geöffnet, der erste Abgleich scheitert.
    source.walk(DateTime(2026, 6, 14, 18), 6000);
    now = DateTime(2026, 6, 15, 9);
    source.failure = Exception('gesperrt');
    app = open();
    await app.read(stepsProvider.future);
    await settle();
    expect(app.read(worldProvider).value!.fire.isDue('2026-06-15'), isTrue);

    source.failure = null;
    await app.read(stepsProvider.notifier).refresh();
    await settle();
    final journey = app.read(worldProvider).value!;
    expect(journey.fire.streak, 1);
    expect(journey.fire.isDue('2026-06-15'), isFalse);
    expect(journey.chests.values, ['wochentruhe_2']);
  });

  test('Sicherung stellt das Abenteuer wieder her', () async {
    source.walk(DateTime(2026, 6, 10, 9), 1000);
    final app = open();
    await app.read(stepsProvider.future);
    await settle();
    final text = await Backup(database).export();
    await app.read(worldProvider.notifier).travelTo('birkenweiler');
    await Backup(database).restore(text);
    app.invalidate(worldProvider);
    final journey = await app.read(worldProvider.future);
    expect(journey.trip, isNull);
    expect(journey.bank, 1000);
  });

  test('Testschritte im Browser zählen genau einmal', () async {
    final steps = BrowserSteps(_MemoryStore());
    await steps.add(500);
    var seen = 0;
    SaveDocument take(SaveDocument? _, List<NewSteps> fresh) {
      seen += fresh.fold(0, (sum, s) => sum + s.steps);
      return const SaveDocument(version: 1, data: {});
    }

    await steps.claim('world', take);
    expect(await steps.claim('world', take), isNull);
    await steps.add(200);
    await steps.claim('world', take);
    expect(seen, 700);
    expect((await steps.recentDays(7)).last.steps, 700);
  });
}
