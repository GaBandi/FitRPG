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
  const today = '2026-12-29';
  final random = Random(1);
  Journey start([Set<String> exercises = const {'squat'}]) =>
      Journey.start(r, exercises: exercises);
  Journey reload(Journey j) => Journey.fromJson(
        r,
        jsonDecode(jsonEncode(j.toJson())) as Json,
        exercises: j.exercises,
      );

  Fight fightFor(Journey j, OpenFight open, {bool hero = false}) => Fight(
        r,
        r.content.enemies[open.enemy]!,
        shares: {'squat': j.share('squat')},
        gear: j.gear,
        level: j.level,
        enemyLife: open.life,
        heroMode: hero,
      );

  Reward win(Journey j, OpenFight open) {
    final f = fightFor(j, open)..enemyLife = 1;
    f.rep('squat', seconds: 5, grade: 90);
    expect(f.state, FightState.won);
    return j.finishFight(
      open.key,
      f,
      exercise: 'squat',
      today: today,
      random: random,
    );
  }

  test('Schritte sammeln sich ohne Ziel und bringen dann voran', () {
    final j = start()..addSteps(1000, random);
    expect(j.bank, 1000);
    j.travelTo('birkenweiler', random);
    expect(j.bank, 0);
    expect(j.stepsToTarget, 500);
    expect(j.tripProgress, closeTo(2 / 3, 1e-9));
    expect(j.fights.single.enemy, 'moosling');
    j.addSteps(700, random);
    expect(j.place, 'birkenweiler');
    expect(j.trip, isNull);
    expect(j.bank, closeTo(200, 1e-6));
    expect(j.shops, ['dorfladen']);
  });

  test('viele kleine Abgleiche ergeben dasselbe wie ein großer', () {
    final a = start()..travelTo('birkenweiler', random);
    final b = start()..travelTo('birkenweiler', random);
    a.addSteps(1600, random);
    for (var i = 0; i < 160; i++) {
      b.addSteps(10, random);
    }
    expect(b.place, a.place);
    expect(b.bank, closeTo(a.bank, 1e-6));
    expect(b.fights, hasLength(a.fights.length));
  });

  test('Umkehren: Ereignisse nur einmal, Weg gilt nicht als gelaufen', () {
    final j = start()..travelTo('birkenweiler', random);
    j.addSteps(1000, random);
    j.turnBack(random);
    j.addSteps(1000, random);
    expect(j.place, 'grenzlager');
    expect(j.walked, isEmpty);
    j
      ..travelTo('birkenweiler', random)
      ..addSteps(1500, random);
    expect(j.fights, hasLength(1));
    // Der Rückweg auf bekanntem Weg bringt einen zufälligen Gegner.
    j
      ..travelTo('grenzlager', random)
      ..addSteps(1500, random);
    expect(j.fights, hasLength(2));
  });

  test('sofort umkehren bringt zurück zum Start', () {
    final j = start()..travelTo('birkenweiler', random);
    j.turnBack(random);
    expect(j.trip, isNull);
    expect(j.place, 'grenzlager');
    expect(j.walked, isEmpty);
  });

  test('Wächter versperrt neue Orte, nicht den Rückweg', () {
    final j = start()..addSteps(9000, random);
    for (final p in ['birkenweiler', 'alte_muehle', 'wolfsschlucht']) {
      j.travelTo(p, random);
    }
    expect(j.place, 'wolfsschlucht');
    final locked = {for (final d in j.destinations) d.place: d.locked};
    expect(locked, {
      'moosbruch': true,
      'alte_muehle': false,
      'brueckenwacht': true,
    });
    j.travelTo('brueckenwacht', random);
    expect(j.trip, isNull);
    win(j, j.fights.firstWhere((f) => f.isGate));
    expect(j.destinations.any((d) => d.locked), isFalse);
  });

  test('Truhen: einmal, Besitz wird zu Gold', () {
    final j = start()
      ..addSteps(4500, random)
      ..travelTo('birkenweiler', random)
      ..travelTo('moosbruch', random);
    expect(j.chests, {'place:moosbruch': 'moostruhe'});
    j.owned.add('lederwams');
    final reward = j.openChest('place:moosbruch', random);
    expect(reward.items, isEmpty);
    expect(reward.gold, inInclusiveRange(25, 35));
    expect(j.chests, isEmpty);
  });

  test('Sieg bringt Erfahrung, Gold und Level', () {
    final j = start()
      ..addSteps(1500, random)
      ..travelTo('birkenweiler', random);
    final gold = j.gold;
    expect(win(j, j.fights.single).newLevel, isNull);
    expect(j.gold, greaterThan(gold));
    expect(j.xp, 40);
    expect(j.fights, isEmpty);
    expect(j.fightsLeft(today), 3);
    expect(j.fightsLeft('2026-12-30'), 4);
    j.fights.add(OpenFight('x', 'moosling'));
    expect(win(j, j.fights.single).newLevel, 2);
    expect(j.quickWins, 2);
  });

  test('Niederlage: Gegner bleibt verwundet, Einstufung sinkt', () {
    final j = start();
    j.setFitness({'squat': Fitness(.8, 'full')}, today);
    j.fights.add(OpenFight('x', 'moosling'));
    final f = fightFor(j, j.fights.single)
      ..rep('squat', seconds: 5, grade: 80)
      ..endRound();
    final reward = j.finishFight(
      'x',
      f,
      exercise: 'squat',
      today: today,
      random: random,
    );
    expect(reward.xp, 16);
    expect(j.fights.single.life, closeTo(230 * .75, 1e-9));
    expect(j.share('squat'), closeTo(.744, 1e-9));
  });

  test('sofortiger Rückzug bringt keine Erfahrung', () {
    final j = start()..fights.add(OpenFight('x', 'moosling'));
    final f = fightFor(j, j.fights.single)..rep('squat', seconds: 5, grade: 80);
    final reward = j.finishFight(
      'x',
      f,
      exercise: 'squat',
      today: today,
      random: random,
    );
    expect(reward.xp, 0);
    expect(j.fightsLeft(today), 3);
  });

  test('ohne Liegestütze gibt es den Jagdspeer nirgends', () {
    final spear = r.content.items['jagdspeer']!;
    expect(start().shopItems('dorfladen'), isNot(contains(spear)));
    expect(start({'squat', 'pushup'}).shopItems('dorfladen'), contains(spear));
    for (var i = 0; i < 40; i++) {
      final j = start()..fights.add(OpenFight('x', 'moosling'));
      win(j, j.fights.single);
      expect(j.owned, isNot(contains('jagdspeer')));
    }
  });

  test('Kaufen und Anlegen achten auf Gold und Level', () {
    final j = start();
    expect(j.equipped, {'weapon': 'knueppel'});
    expect(j.buy('lederwams'), isFalse);
    j.gold = 100;
    expect(j.buy('lederwams'), isTrue);
    expect(j.gold, 70);
    expect(j.equipped['armor'], 'lederwams');
    expect(j.maxLife, 110);
    expect(j.buy('holzaxt'), isTrue);
    expect(j.equip('holzaxt'), isFalse);
    j.xp = 60;
    expect(j.equip('holzaxt'), isTrue);
    j.unequip('armor');
    expect(j.maxLife, 105);
  });

  test('Stiefel strecken die Schritte', () {
    final j = start()
      ..xp = 60
      ..owned.add('filzschuhe')
      ..equip('filzschuhe')
      ..travelTo('birkenweiler', random);
    expect(j.stepsToTarget, 1429);
    j.addSteps(1429, random);
    expect(j.place, 'birkenweiler');
  });

  test('Einstufung: überspringen, Sicherheit, neuer Test', () {
    final j = start({'squat', 'pushup'});
    expect(j.untested, ['squat', 'pushup']);
    j.skipTest();
    expect(j.untested, isEmpty);
    expect(j.share('squat'), .5);
    j.holdForSafety('2026-12-20');
    expect(j.safetyHold, isTrue);
    expect(j.fitness['pushup']!.variant, 'knee');
    expect(j.share('squat'), .3);
    j.quickWins = 4;
    expect(j.offerRetest('2026-12-26'), isFalse);
    expect(j.offerRetest('2026-12-27'), isTrue);
  });

  test('Speichern und Laden ändert nichts', () {
    final j = start()
      ..addSteps(9000, random)
      ..travelTo('birkenweiler', random)
      ..travelTo('moosbruch', random)
      ..setFitness({'squat': Fitness(.6, 'chair')}, today)
      ..travelTo('wolfsschlucht', random);
    win(j, j.fights.first);
    expect(reload(j).toJson(), j.toJson());
  });

  test('die ganze Reise lässt sich durchspielen', () {
    final j = start();
    for (final p in [
      'birkenweiler', 'moosbruch', 'wolfsschlucht', 'brueckenwacht', //
      'nebelkapelle', 'brueckenwacht', 'grauhoehle', 'trollpass', 'hohlfeste',
    ]) {
      j.travelTo(p, random);
      expect(j.target, p);
      while (j.trip != null) {
        j.addSteps(900, random);
      }
      for (final key in [...j.chests.keys]) {
        j.openChest(key, random);
      }
      while (j.fights.isNotEmpty) {
        win(j, j.fights.first);
      }
      for (final key in [...j.chests.keys]) {
        j.openChest(key, random);
      }
    }
    expect(j.cleared, contains('hohlfeste'));
    expect(j.owned, containsAll(['koenigsklinge', 'hammer_der_tiefe']));
    expect(j.shops, ['wanderhaendler']);
    expect(j.level, greaterThanOrEqualTo(7));
  });
}
