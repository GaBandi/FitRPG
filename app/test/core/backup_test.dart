import 'package:fitness_rpg/core/backup.dart';
import 'package:fitness_rpg/core/save_store.dart';
import 'package:fitness_rpg/features/steps/step_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  test('Sicherung auf neuem Gerät ergibt denselben Stand', () async {
    final now = DateTime(2026, 6, 10, 12);
    final source = FakeStepSource(() => now)
      ..walk(DateTime(2026, 6, 10, 8), 300);
    SaveDocument apply(SaveDocument? _, List<NewSteps> steps) =>
        SaveDocument(version: 2, data: {'distance': steps.single.steps});

    final old = await openTestDatabase();
    final oldLedger = StepLedger(old, source, now: () => now);
    await oldLedger.sync();
    await oldLedger.claim('world', apply);
    final text = await Backup(old).export();
    await old.close();

    final fresh = await openTestDatabase();
    addTearDown(fresh.close);
    await SaveStore(fresh)
        .write('alt', const SaveDocument(version: 1, data: {}));
    await Backup(fresh).restore(text);

    final world = await SaveStore(fresh).read('world');
    expect(world!.version, 2);
    expect(world.data, {'distance': 300});
    expect(await SaveStore(fresh).read('alt'), isNull);

    // Ein weiterer Abgleich nach dem Wiederherstellen zählt nichts doppelt.
    final ledger = StepLedger(fresh, source, now: () => now);
    await ledger.sync();
    expect((await ledger.recentDays(1)).single.steps, 300);
    expect(await ledger.claim('world', apply), isNull);
  });

  test('unbrauchbare Dateien lassen den Spielstand unverändert', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final store = SaveStore(db);
    await store.write('world', const SaveDocument(version: 1, data: {'a': 1}));
    final good = await Backup(db).export();

    for (final bad in [
      'kein json',
      '[]',
      '{"format":"etwas anderes"}',
      good.replaceFirst('"version":1', '"version":99'),
      good.replaceFirst('"step_hours":[]', '"step_hours":[{"start_ms":-1}]'),
      good.replaceFirst('"step_hours":[],', ''),
      good.replaceFirst(
        '"step_hours":[]',
        '"step_hours":[{"start_ms":1,"day":"a","steps":1},'
            '{"start_ms":1,"day":"a","steps":1}]',
      ),
    ]) {
      expect(bad, isNot(good));
      await expectLater(Backup(db).restore(bad), throwsFormatException);
      expect((await store.read('world'))!.data, {'a': 1});
    }
  });
}
