import 'dart:async';
import 'dart:math';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/save_store.dart';
import '../../core/world.dart';
import '../steps/step_ledger.dart';
import '../steps/step_providers.dart';
import '../steps/step_source.dart';
import '../training/motion/exercise.dart';

/// Übungen, die im Abenteuer und im Einstiegstest vorkommen. Zurzeit
/// alle, die die Kamera zählt.
const List<Exercise> gameExercises = exercises;

final Set<String> _exerciseIds = {for (final e in gameExercises) e.id};

/// In Tests durch einen festen Zufall und eine feste Uhr ersetzbar.
final randomProvider = Provider<Random>((ref) => Random());
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final worldProvider = AsyncNotifierProvider<WorldController, Journey>(
  WorldController.new,
);

/// Lädt den Fortschritt, verbucht neue Schritte und speichert jede Änderung.
class WorldController extends AsyncNotifier<Journey> {
  static const _area = 'world';
  static const _version = 1;

  late WorldRules _rules;
  Future<void> _last = Future.value();

  String get today => StepLedger.dayKey(ref.read(clockProvider)());

  @override
  Future<Journey> build() async {
    // Nach jedem Abgleich liegen vielleicht neue Schritte bereit.
    ref.listen(stepsProvider, (_, next) {
      if (next case AsyncData(:final value)) unawaited(_collect(value));
    });
    _rules = await ref.watch(worldRulesProvider.future);
    return _inOrder(() async {
      final claimed = await _claim();
      return claimed ?? _decode(await ref.read(saveStoreProvider).read(_area));
    });
  }

  Future<void> _collect(StepsState steps) async {
    final next = await AsyncValue.guard(() async {
      await future;
      return _inOrder(() async {
        final claimed = await _claim();
        // Ohne gelungenen Abgleich fehlen vielleicht Schritte von gestern.
        // Dann warten vergangene Wochen, bis sie da sind.
        final known = !steps.syncFailed || steps.access != StepAccess.granted;
        return (known ? await _updateWeek() : null) ?? claimed;
      });
    });
    // Klappt es nicht, gelten die Schritte weiter als neu.
    if (next.value case final journey? when ref.mounted) {
      state = AsyncData(journey);
    }
  }

  Future<Journey?> _claim() async {
    final document = await ref.read(stepLedgerProvider).claim(_area, (
      current,
      steps,
    ) {
      final journey = _decode(current);
      for (final s in steps) {
        journey.addSteps(
          _rules.effectiveStepsGained(s.alreadyUsed, s.alreadyUsed + s.steps),
          ref.read(randomProvider),
        );
      }
      return _encode(journey);
    });
    return document == null ? null : _decode(document);
  }

  Future<Journey?> _updateWeek() async {
    final days = await ref.read(stepLedgerProvider).recentDays(14);
    final store = ref.read(saveStoreProvider);
    final journey = _decode(await store.read(_area));
    if (!journey.updateWeek({for (final d in days) d.day: d.steps}, today)) {
      return null;
    }
    await store.write(_area, _encode(journey));
    return journey;
  }

  /// Führt [action] auf dem gespeicherten Stand aus und speichert das Ergebnis.
  Future<T> _change<T>(T Function(Journey journey) action) =>
      _inOrder(() async {
        final store = ref.read(saveStoreProvider);
        final journey = _decode(await store.read(_area));
        final result = action(journey);
        await store.write(_area, _encode(journey));
        if (ref.mounted) state = AsyncData(journey);
        return result;
      });

  /// Eins nach dem anderen, damit sich Schritte und Aktionen nie überschreiben.
  Future<T> _inOrder<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Journey _decode(SaveDocument? document) {
    if (document == null) return Journey.start(_rules, exercises: _exerciseIds);
    if (document.version != _version) {
      throw FormatException('Unbekannter Spielstand: ${document.version}');
    }
    return Journey.fromJson(_rules, document.data, exercises: _exerciseIds);
  }

  static SaveDocument _encode(Journey journey) =>
      SaveDocument(version: _version, data: journey.toJson());

  Random get _random => ref.read(randomProvider);

  Future<void> travelTo(String place) =>
      _change((j) => j.travelTo(place, _random));

  Future<void> turnBack() => _change((j) => j.turnBack(_random));

  Future<Reward> openChest(String key) =>
      _change((j) => j.openChest(key, _random));

  Future<Reward> finishStop(String key) =>
      _change((j) => j.finishStop(key, _random));

  Future<void> skipStop(String key) => _change((j) => j.skipStop(key));

  Future<void> choose(String key, String option) =>
      _change((j) => j.choose(key, option, _random));

  /// Nur für die Online-Testversion.
  Future<void> addTestEncounters() => _change((j) => j.addTestEncounters());

  /// Nur für die Online-Testversion.
  Future<void> resetFightsToday() => _change((j) => j.fightsToday = 0);

  Future<void> setWeekGoal(int days) =>
      _change((j) => j.setWeekGoal(days, today));

  Future<void> setWeekPause({required bool on}) =>
      _change((j) => j.setWeekPause(on, today));

  Future<void> finishStretch() => _change((j) => j.finishStretch(today));

  Future<void> clearFireNews() => _change((j) => j.fire.news.clear());

  /// Nur für die Online-Testversion.
  Future<void> addTestWeek({required bool done}) =>
      _change((j) => j.addTestWeek(done: done));

  /// Behält eins der angebotenen Teile.
  Future<bool> takeOffer(String key, String item) =>
      _change((j) => j.takeOffer(key, item));

  Future<bool> smelt(String item) => _change((j) => j.smelt(item));

  Future<bool> forge(String item) => _change((j) => j.forge(item));

  /// Nur für die Online-Testversion.
  Future<String?> skipStage() => _change((j) => j.skipStage());

  Future<bool> buy(String item) => _change((j) => j.buy(item));

  Future<bool> equip(String item) => _change((j) => j.equip(item));

  Future<void> unequip(String slot) => _change((j) => j.unequip(slot));

  Future<bool> choosePartner(String? enemy) =>
      _change((j) => j.choosePartner(enemy));

  Future<void> saveTest(Map<String, Fitness> results) =>
      _change((j) => j.setFitness(results, today));

  Future<void> skipTest() => _change((j) => j.skipTest());

  Future<void> holdForSafety() => _change((j) => j.holdForSafety(today));

  Future<void> clearSafetyHold() => _change((j) => j.safetyHold = false);

  Future<Reward> finishFight(String key, Fight fight, String exercise) =>
      _change(
        (j) => j.finishFight(
          key,
          fight,
          exercise: exercise,
          today: today,
          random: _random,
        ),
      );
}
