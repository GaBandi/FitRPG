import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fitness_world/fitness_world.dart';
import 'package:test/test.dart';

void main() {
  late WorldRules r;
  setUpAll(() async {
    r = WorldRules(
      await WorldContent.load((f) => File('data/$f').readAsString()),
    );
  });

  // Der 28. Dezember 2026 ist ein Montag.
  String day(int offset) =>
      DateTime.utc(2026, 12, 28 + offset).toIso8601String().substring(0, 10);

  Journey reload(Journey j) =>
      Journey.fromJson(r, jsonDecode(jsonEncode(j.toJson())) as Json);

  Journey start({int goal = 2, int streak = 0, int logs = 1}) =>
      Journey.start(r)
        ..setWeekGoal(goal, day(0))
        ..fire.streak = streak
        ..fire.logs = logs;

  /// Schritte an den Tagen [active], abgeglichen am Tag [at].
  void walk(Journey j, List<int> active, {required int at, int steps = 6000}) =>
      j.updateWeek({for (final d in active) day(d): steps}, day(at));

  test('Woche von Montag bis Sonntag, auch über den Jahreswechsel', () {
    expect(WeekFire.weekOf('2027-01-03'), '2026-12-28');
    expect(WeekFire.weekOf('2027-01-04'), '2027-01-04');
    expect(WeekFire.weekOf('2026-12-28'), '2026-12-28');
  });

  test('Schritte an genug Tagen schaffen die Woche genau einmal', () {
    final j = start(goal: 3);
    walk(j, [0, 1], at: 1);
    expect(j.fire.activeDays(day(1)), 2);
    expect(
        j.fire.week(day(1)), [true, true, false, false, false, false, false]);
    expect(j.fire.streak, 0);
    walk(j, [2], at: 2, steps: 5999);
    expect(j.fire.streak, 0);
    walk(j, [2], at: 2);
    walk(j, [3, 4], at: 4);
    expect(j.fire.streak, 1);
    expect(j.fire.isDone(day(4)), isTrue);
    expect(j.chests.values, ['wochentruhe_3']);
    final reward = j.openChest(j.chests.keys.single, Random(1));
    expect(reward.gold, inInclusiveRange(26, 34));
  });

  test('Dehnen zählt an einem Tag pro Woche und nie doppelt', () {
    final j = start(goal: 3)
      ..finishStretch(day(0))
      ..finishStretch(day(1));
    expect(j.fire.activeDays(day(1)), 1);
    walk(j, [0], at: 1);
    expect(j.fire.activeDays(day(1)), 2);
    walk(j, [1], at: 1);
    expect(j.fire.activeDays(day(1)), 2);
  });

  test('Kampf zählt, ein sofortiger Rückzug nicht', () {
    for (final (win, days) in [(true, 1), (false, 0)]) {
      final j = start()..fights.add(OpenFight('repeat:9', 'moosling'));
      final f = Fight(r, r.content.enemies['moosling']!, shares: {'squat': .5})
        ..enemyLife = 1;
      if (win) f.rep('squat', seconds: 5, grade: 90);
      j.finishFight('repeat:9', f,
          exercise: 'squat', today: day(0), random: Random(1));
      expect(j.fire.activeDays(day(0)), days);
    }
  });

  test('Schritte vom Sonntag zählen auch, wenn sie erst montags kommen', () {
    final j = start(streak: 4);
    walk(j, [5], at: 5);
    walk(j, [6], at: 7);
    expect(j.fire.streak, 5);
    expect(j.fire.logs, 1);
    expect(j.fire.news, isEmpty);
    expect(j.fire.activeDays(day(7)), 0);
  });

  test('Holzscheit rettet, danach fällt das Feuer Stufe um Stufe', () {
    final j = start(streak: 14);
    // Die Startwoche kann nicht schaden.
    walk(j, [], at: 7);
    expect((j.fire.streak, j.fire.logs), (14, 1));
    walk(j, [], at: 14);
    expect((j.fire.streak, j.fire.logs), (14, 0));
    walk(j, [], at: 21);
    expect(j.fire.streak, 6);
    // Drei Wochen nicht geöffnet.
    walk(j, [], at: 42);
    expect(j.fire.streak, 0);
    expect(j.fire.news, [
      FireNews.saved,
      FireNews.fell,
      FireNews.fell,
      FireNews.fell,
      FireNews.out,
    ]);
    // Aus ist aus, weitere Wochen melden nichts mehr.
    walk(j, [], at: 70);
    expect(j.fire.news, hasLength(5));
  });

  test('alle vier geschafften Wochen ein Holzscheit, höchstens zwei', () {
    final j = start();
    for (var w = 0; w < 12; w++) {
      walk(j, [w * 7, w * 7 + 1], at: w * 7 + 1);
      expect(j.fire.logs, w < 3 ? 1 : 2);
    }
    expect(j.fire.streak, 12);
    expect(j.fire.stage!.id, 'beacon');
    expect(j.fire.trophies.map(j.fire.hasTrophy), [true, true, true]);
  });

  test('Stufen geben mehr Gold, Trophäen bleiben', () {
    final j = start(streak: 2, logs: 0);
    expect(r.effect(j.boosts, 'goldPct'), 0);
    walk(j, [0, 1], at: 1);
    expect(r.effect(j.boosts, 'goldPct'), 5);
    walk(j, [], at: 14);
    expect(j.fire.streak, 1);
    expect(r.effect(j.boosts, 'goldPct'), 0);
    expect(j.fire.hasTrophy(j.fire.trophies.first), isTrue);
  });

  test('Ziel senken gilt sofort, erhöhen ab Montag', () {
    final j = start(goal: 3);
    j.setWeekGoal(4, day(0));
    expect((j.fire.goal, j.fire.nextGoal), (3, 4));
    walk(j, [0, 1], at: 1);
    expect(j.fire.streak, 0);
    j.setWeekGoal(2, day(1));
    expect(j.fire.streak, 1);
    expect(j.chests.values, ['wochentruhe_2']);
    j.setWeekGoal(4, day(1));
    walk(j, [], at: 7);
    expect((j.fire.goal, j.fire.nextGoal), (4, null));
  });

  test('Pause hält den Streak an, danach genügen zwei Tage', () {
    var j = start(goal: 4, streak: 7);
    walk(j, [], at: 7);
    j.setWeekPause(true, day(8));
    walk(j, [], at: 37);
    j = reload(j);
    expect((j.fire.streak, j.fire.logs), (7, 1));
    // Zurück am Mittwoch: Der Rest der Woche kann nicht schaden.
    j.setWeekPause(false, day(37));
    expect(j.fire.isSafe(day(37)), isTrue);
    expect(j.fire.target(day(37)), 2);
    walk(j, [], at: 42);
    expect((j.fire.streak, j.fire.logs), (7, 1));
    expect(j.fire.target(day(42)), 2);
    walk(j, [42, 43], at: 43);
    expect(j.fire.streak, 8);
    walk(j, [], at: 49);
    expect(j.fire.target(day(49)), 4);
  });

  test('ohne Ziel passiert nichts, Tage dieser Woche zählen nachträglich', () {
    final j = Journey.start(r);
    walk(j, [-6, 0, 1], at: 1);
    expect(j.updateWeek({day(0): 7000}, day(1)), isFalse);
    expect(j.chests, isEmpty);
    j.setWeekGoal(2, day(1));
    expect(j.fire.streak, 1);
  });

  test('alte Spielstände laden, der letzte Kampftag zählt mit', () {
    final old = Journey.start(r).toJson()
      ..remove('fire')
      ..['fightDay'] = day(1);
    final j = Journey.fromJson(r, jsonDecode(jsonEncode(old)) as Json);
    expect(j.fire.goal, isNull);
    expect(j.fire.logs, 1);
    expect(j.fire.activeDays(day(1)), 1);
  });

  test('eine zurückgestellte Uhr kostet nichts', () {
    final j = start(streak: 5);
    walk(j, [], at: 7);
    walk(j, [], at: -20);
    walk(j, [], at: 8);
    expect((j.fire.streak, j.fire.logs), (5, 1));
  });

  test('jede Stufe und jedes Ziel hat Texte und Truhe', () {
    final fire = Journey.start(r).fire;
    for (final s in fire.stages) {
      expect(r.content.name('fire', s.id), isNotEmpty);
    }
    for (final g in fire.goals) {
      expect(r.content.area['chests'], contains('wochentruhe_$g'));
      expect(r.content.label('chests', 'wochentruhe_$g'), isNotEmpty);
    }
  });
}
