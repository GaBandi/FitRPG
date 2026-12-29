import 'dart:async';
import 'dart:math';

import 'package:fitness_rpg/core/save_store.dart';
import 'package:fitness_rpg/features/steps/step_ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import '../../fakes.dart';

void main() {
  late Database db;
  late DateTime now;
  late FakeStepSource source;
  late StepLedger ledger;

  setUp(() async {
    db = await openTestDatabase();
    now = DateTime(2026, 6, 10, 12);
    source = FakeStepSource(() => now);
    ledger = StepLedger(db, source, now: () => now);
  });
  tearDown(() => db.close());

  Future<int> total() async => Sqflite.firstIntValue(
    await db.rawQuery('SELECT coalesce(sum(steps), 0) FROM step_hours'),
  )!;

  test('zählt am ersten Tag ab Mitternacht, nicht davor', () async {
    source
      ..walk(DateTime(2026, 6, 9, 20), 500)
      ..walk(DateTime(2026, 6, 10, 8), 300);
    await ledger.sync();
    expect(await total(), 300);
  });

  test('wiederholter Abgleich zählt nichts doppelt', () async {
    source.walk(DateTime(2026, 6, 10, 8), 300);
    await ledger.sync();
    await ledger.sync();
    now = now.add(const Duration(minutes: 5));
    await ledger.sync();
    expect(await total(), 300);
  });

  test('gleichzeitige Aufrufe teilen sich einen Abgleich', () async {
    source.walk(DateTime(2026, 6, 10, 8), 300);
    await Future.wait([ledger.sync(), ledger.sync(), ledger.sync()]);
    expect(source.calls, 1);
    expect(await total(), 300);
  });

  test('verspätet eingetragene Schritte kommen nach', () async {
    source.walk(DateTime(2026, 6, 10, 8), 300);
    await ledger.sync();
    source.walk(DateTime(2026, 6, 10, 11, 50), 40);
    now = now.add(const Duration(hours: 3));
    await ledger.sync();
    expect(await total(), 340);
  });

  test(
    'eine Woche mit zufälligen Abgleichen ergibt genau die Schritte',
    () async {
      for (var seed = 0; seed < 10; seed++) {
        final random = Random(seed);
        final db = await openTestDatabase();
        var clock = DateTime(2026, 6, 1, 7);
        final source = FakeStepSource(() => clock);
        final ledger = StepLedger(db, source, now: () => clock);
        final end = DateTime(2026, 6, 8, 23);
        for (
          var t = DateTime(2026, 6, 1, 6);
          t.isBefore(end);
          t = t.add(Duration(minutes: 5 + random.nextInt(180)))
        ) {
          source.walk(t, random.nextInt(400), pace: const Duration(seconds: 1));
        }
        while (clock.isBefore(end)) {
          // Manchmal scheitert ein Abgleich mittendrin.
          source.failure = random.nextInt(4) == 0 ? Exception('Fehler') : null;
          await ledger.sync().then<void>((_) {}, onError: (_) {});
          clock = clock.add(Duration(minutes: random.nextInt(60 * 40)));
        }
        source.failure = null;
        await ledger.sync();
        final counted = Sqflite.firstIntValue(
          await db.rawQuery('SELECT sum(steps) FROM step_hours'),
        );
        expect(
          counted,
          source.walked.where((t) => !t.isAfter(clock)).length,
          reason: 'Startwert $seed',
        );
        await db.close();
      }
    },
  );

  test('sechs Tage geschlossen: alles da, keine Lücke', () async {
    await ledger.sync();
    source.walk(DateTime(2026, 6, 12, 9), 1000);
    now = now.add(const Duration(days: 6));
    expect(await ledger.sync(), isNull);
    expect(await total(), 1000);
  });

  test('neun Tage geschlossen: Lücke wird genau benannt', () async {
    await ledger.sync();
    final lastOpen = now;
    source
      ..walk(DateTime(2026, 6, 11, 9), 1000)
      ..walk(DateTime(2026, 6, 15, 9), 200);
    now = now.add(const Duration(days: 9));
    final gap = await ledger.sync();
    expect(gap!.from, lastOpen);
    expect(gap.to, now.subtract(const Duration(days: 7)));
    expect(await total(), 200);
  });

  test('alte Stunden schrumpfen nicht, wenn iOS sie löscht', () async {
    source.walk(
      DateTime(2026, 6, 10, 11),
      100,
      pace: const Duration(seconds: 30),
    );
    await ledger.sync();
    now = DateTime(2026, 6, 17, 11, 25);
    await ledger.sync();
    expect(await total(), 100);
  });

  test('eine Abfrage ohne Antwort blockiert spätere Abgleiche nicht', () async {
    final ledger = StepLedger(
      db,
      source,
      now: () => now,
      patience: const Duration(milliseconds: 20),
    );
    source
      ..walk(DateTime(2026, 6, 10, 8), 300)
      ..silent = true;
    await expectLater(ledger.sync(), throwsA(isA<TimeoutException>()));
    source.silent = false;
    await ledger.sync();
    expect(await total(), 300);
  });

  test('fehlgeschlagener Abgleich ändert nichts und wird nachgeholt', () async {
    await ledger.sync();
    source
      ..walk(DateTime(2026, 6, 10, 13), 250)
      ..failure = Exception('Fehler');
    now = now.add(const Duration(hours: 2));
    await expectLater(ledger.sync(), throwsException);
    expect(await total(), 0);
    source.failure = null;
    await ledger.sync();
    expect(await total(), 250);
  });

  test('scheitert schon der erste Abgleich, zählt der Tag trotzdem', () async {
    source
      ..walk(DateTime(2026, 6, 10, 8), 300)
      ..failure = Exception('Fehler');
    await expectLater(ledger.sync(), throwsException);
    source.failure = null;
    now = now.add(const Duration(days: 2));
    await ledger.sync();
    expect(await total(), 300);
  });

  test('vor- und zurückgestellte Uhr verliert keine Schritte', () async {
    await ledger.sync();
    now = now.add(const Duration(days: 3));
    await ledger.sync();
    now = DateTime(2026, 6, 10, 15);
    source.walk(DateTime(2026, 6, 10, 14), 80);
    await ledger.sync();
    expect(await total(), 80);
  });

  test('recentDays füllt Tage ohne Schritte mit 0', () async {
    source.walk(DateTime(2026, 6, 10, 8), 300);
    await ledger.sync();
    final days = await ledger.recentDays(3);
    expect(days, [
      (day: '2026-06-08', steps: 0),
      (day: '2026-06-09', steps: 0),
      (day: '2026-06-10', steps: 300),
    ]);
  });

  group('claim', () {
    SaveDocument add(SaveDocument? current, List<NewSteps> steps) =>
        SaveDocument(
          version: 1,
          data: {
            'distance': steps.fold<int>(
              (current?.data['distance'] as int?) ?? 0,
              (sum, entry) => sum + entry.steps,
            ),
          },
        );

    test('gibt jeden Schritt genau einmal je Bereich heraus', () async {
      source.walk(DateTime(2026, 6, 10, 8), 300);
      await ledger.sync();
      expect((await ledger.claim('world', add))!.data['distance'], 300);
      expect(await ledger.claim('world', add), isNull);

      source.walk(DateTime(2026, 6, 10, 12, 30), 50);
      now = now.add(const Duration(hours: 1));
      await ledger.sync();
      late List<NewSteps> seen;
      final world = await ledger.claim('world', (current, steps) {
        seen = steps;
        return add(current, steps);
      });
      expect(world!.data['distance'], 350);
      expect(seen.single.alreadyUsed, 300);
      expect(seen.single.steps, 50);

      expect((await ledger.claim('quests', add))!.data['distance'], 350);
    });

    test('wirft apply, bleiben die Schritte neu', () async {
      source.walk(DateTime(2026, 6, 10, 8), 300);
      await ledger.sync();
      await expectLater(
        ledger.claim('world', (_, _) => throw StateError('Absturz')),
        throwsStateError,
      );
      expect((await ledger.claim('world', add))!.data['distance'], 300);
    });
  });
}
