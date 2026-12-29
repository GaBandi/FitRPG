import 'dart:async';

import 'package:fitness_rpg/core/app_database.dart';
import 'package:fitness_rpg/features/steps/step_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Eigene Datenbank im Arbeitsspeicher für jeden Test.
Future<Database> openTestDatabase() {
  sqfliteFfiInit();
  return openAppDatabase(
    factory: createDatabaseFactoryFfi(noIsolate: true),
    path: inMemoryDatabasePath,
  );
}

/// Verhält sich wie Core Motion: kennt jeden Schritt mit Uhrzeit, liefert aber
/// nur die letzten sieben Tage vor [clock].
class FakeStepSource implements StepSource {
  FakeStepSource(this.clock);

  DateTime Function() clock;
  final List<DateTime> walked = [];
  StepAccess current = StepAccess.granted;
  StepAccess afterPrompt = StepAccess.granted;
  Exception? failure;
  int calls = 0;

  /// Bildet eine Abfrage nach, auf die iOS nie antwortet.
  bool silent = false;
  final live = StreamController<void>.broadcast(sync: true);

  @override
  Stream<void> get changes => live.stream;

  void walk(DateTime start, int steps, {Duration pace = Duration.zero}) {
    for (var i = 0; i < steps; i++) {
      walked.add(start.add(pace * i));
    }
  }

  @override
  Duration get retention => const Duration(days: 7);

  @override
  Future<StepAccess> access() async => current;

  @override
  Future<void> openSettings() async {}

  @override
  Future<List<int>> steps(List<DateTime> boundaries) async {
    calls++;
    if (current == StepAccess.notDetermined) current = afterPrompt;
    if (silent) return Completer<List<int>>().future;
    if (failure case final failure?) throw failure;
    if (current != StepAccess.granted) throw Exception('denied');
    final now = clock();
    final oldest = now.subtract(retention);
    return [
      for (var i = 0; i + 1 < boundaries.length; i++)
        walked
            .where(
              (t) =>
                  !t.isBefore(boundaries[i]) &&
                  t.isBefore(boundaries[i + 1]) &&
                  !t.isBefore(oldest) &&
                  !t.isAfter(now),
            )
            .length,
    ];
  }
}
