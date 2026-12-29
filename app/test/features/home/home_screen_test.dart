import 'package:fitness_rpg/app.dart';
import 'package:fitness_rpg/features/steps/step_providers.dart';
import 'package:fitness_rpg/features/steps/step_source.dart';
import 'package:fitness_rpg/features/steps/steps_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FixedSteps extends StepsController {
  _FixedSteps(this._state);

  final StepsState _state;

  @override
  Future<StepsState> build() async => _state;
}

StepsState _state(StepAccess access, {bool failed = false}) => StepsState(
  access: access,
  week: [
    for (final (index, steps) in [
      4200, 8100, 0, 12650, 6400, 9900, 7345, //
    ].indexed)
      (day: '2026-06-0${index + 1}', steps: steps),
  ],
  gap: failed ? (from: DateTime(2026, 5, 20), to: DateTime(2026, 5, 25)) : null,
  syncFailed: failed,
);

Future<void> _pump(WidgetTester tester, StepsState state) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [stepsProvider.overrideWith(() => _FixedSteps(state))],
      child: const FitnessRpgApp(),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('zeigt die Schritte von heute', (tester) async {
    await _pump(tester, _state(StepAccess.granted));
    expect(find.text('7.345'), findsOneWidget);
  });

  testWidgets('erklärt vor der Erlaubnis, wofür sie da ist', (tester) async {
    await _pump(tester, _state(StepAccess.notDetermined));
    expect(find.text('Schrittzähler verbinden'), findsOneWidget);
  });

  testWidgets('führt nach einer Ablehnung in die Einstellungen', (
    tester,
  ) async {
    await _pump(tester, _state(StepAccess.denied));
    expect(find.text('Einstellungen öffnen'), findsOneWidget);
  });

  testWidgets('nennt Fehler und Lücken, passt auch bei großer Schrift', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375 * 3, 667 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _pump(tester, _state(StepAccess.granted, failed: true));
    expect(find.textContaining('20.5.'), findsOneWidget);
    expect(find.textContaining('nachgeholt'), findsOneWidget);
  });

  test('formatSteps setzt Tausenderpunkte', () {
    expect(formatSteps(0), '0');
    expect(formatSteps(999), '999');
    expect(formatSteps(12345), '12.345');
    expect(formatSteps(1234567), '1.234.567');
  });
}
