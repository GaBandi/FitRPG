import 'package:fitness_rpg/core/providers.dart';
import 'package:fitness_rpg/features/steps/step_providers.dart';
import 'package:fitness_rpg/features/steps/step_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes.dart';

void main() {
  late FakeStepSource source;
  late ProviderContainer container;

  setUp(() async {
    final db = await openTestDatabase();
    source = FakeStepSource(DateTime.now)..walk(DateTime.now(), 42);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        stepSourceProvider.overrideWithValue(source),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
  });

  Future<StepsState> start() {
    container.listen(stepsProvider, (_, _) {});
    return container.read(stepsProvider.future);
  }

  test('fragt nie ungebeten nach der Erlaubnis', () async {
    source.current = StepAccess.notDetermined;
    await start();
    await container.read(stepsProvider.notifier).refresh();
    expect(source.calls, 0);

    await container.read(stepsProvider.notifier).connect();
    final state = container.read(stepsProvider).requireValue;
    expect(state.access, StepAccess.granted);
    expect(state.today, 42);
  });

  test('Ablehnen ist kein Fehler', () async {
    source
      ..current = StepAccess.notDetermined
      ..afterPrompt = StepAccess.denied;
    await start();
    await container.read(stepsProvider.notifier).connect();
    final state = container.read(stepsProvider).requireValue;
    expect(state.access, StepAccess.denied);
    expect(state.syncFailed, isFalse);
  });

  test('ein Fehler behält die bisherigen Schritte', () async {
    await start();
    source.failure = Exception('Fehler');
    await container.read(stepsProvider.notifier).refresh();
    final state = container.read(stepsProvider).requireValue;
    expect(state.syncFailed, isTrue);
    expect(state.today, 42);
  });
}
