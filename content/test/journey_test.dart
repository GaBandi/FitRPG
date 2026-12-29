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
        gear: j.boosts,
        level: j.level,
        enemyLife: open.life,
        heroMode: hero,
      );

  Reward win(Journey j, OpenFight open, {double grade = 90}) {
    final f = fightFor(j, open)..enemyLife = 1;
    f.rep('squat', seconds: 5, grade: grade);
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
    expect(j.fights.map((f) => f.enemy), ['moosling', 'beinhard']);
    // Der Rückweg auf bekanntem Weg bringt einen zufälligen Gegner.
    j
      ..travelTo('grenzlager', random)
      ..addSteps(1500, random);
    expect(j.fights, hasLength(3));
  });

  test('alter Spielstand trifft neue Gegner auf bekannten Wegen', () {
    final j = start()
      ..place = 'birkenweiler'
      ..visited.add('birkenweiler')
      ..walked.add('grenzlager__birkenweiler')
      ..met.add('grenzlager__birkenweiler#0')
      ..travelTo('grenzlager', random)
      ..addSteps(1500, random);
    expect(j.fights.first.enemy, 'beinhard');
    // Dazu kommt nur der übliche zufällige Kampf, kein zweiter Moosling.
    expect(j.fights, hasLength(2));
    expect(j.fights.last.key, startsWith('repeat:'));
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
    expect(j.chests['place:moosbruch'], 'moostruhe');
    expect(j.chests, hasLength(3));
    j.owned.add('lederwams');
    final reward = j.openChest('place:moosbruch', random);
    expect(reward.items, isEmpty);
    expect(reward.gold, inInclusiveRange(25, 35));
    expect(j.chests.keys, everyElement(startsWith('stage:')));
  });

  test('Sieg bringt Erfahrung, Gold und Level', () {
    final j = start()
      ..addSteps(1500, random)
      ..travelTo('birkenweiler', random);
    final gold = j.gold;
    expect(j.fights.map((f) => f.enemy), ['moosling', 'beinhard']);
    expect(win(j, j.fights.first).newLevel, isNull);
    expect(j.gold, greaterThan(gold));
    expect(j.xp, 40);
    expect(j.fights.single.enemy, 'beinhard');
    expect(j.fightsLeft(today), 3);
    expect(j.fightsLeft('2026-12-30'), 4);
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

  Reward beat(Journey j, String enemy, {double grade = 90}) {
    final open = OpenFight('x${j.xp}', enemy);
    j.fights.add(open);
    return win(j, open, grade: grade);
  }

  group('Gym', () {
    test('Siege bringen Freundschaft, saubere doppelt, bei 5 Einzug', () {
      final j = start();
      expect(beat(j, 'steintroll', grade: 80).friend, (
        enemy: 'steintroll',
        points: 1,
        total: 1,
        movedIn: false,
      ));
      expect(beat(j, 'steintroll', grade: 84.6).friend!.points, 2);
      expect(j.friends, isEmpty);
      expect(j.choosePartner('steintroll'), isFalse);
      expect(beat(j, 'steintroll').friend!.movedIn, isTrue);
      expect(j.friends.single.id, 'steintroll');
      expect(j.partner, 'steintroll');
      // Mehr als befreundet geht nicht.
      expect(beat(j, 'steintroll').friend, isNull);
    });

    test('der Boss zieht noch nicht ein', () {
      final j = start();
      for (var i = 0; i < 5; i++) {
        expect(beat(j, 'hohlkoenig').friend, isNull);
      }
      expect(j.friends, isEmpty);
    });

    test('Partner geben ihren Bonus nur, solange sie gewählt sind', () {
      final j = start({'squat', 'pushup'});
      for (final e in r.content.enemies.keys) {
        j.friendship[e] = 5;
      }
      final (life, steps) = (j.maxLife, j.destinations.first.steps);
      j.choosePartner('steintroll');
      expect(j.maxLife, life + 10);
      j.choosePartner('dornwolf');
      expect(j.maxLife, life);
      expect(j.destinations.first.steps, (steps / 1.05).ceil());
      j.choosePartner('knochenwaechter');
      expect(beat(j, 'moosling').xp, 44);
      j.choosePartner('moosling');
      double pct(String exercise) =>
          r.equipmentDamagePct(j.boosts, exercise, 80) -
          r.equipmentDamagePct(j.gear, exercise, 80);
      expect((pct('pushup'), pct('squat')), (5, 0));
      j.choosePartner(null);
      expect(j.boosts, j.gear);
    });

    test('gemeinsame Kämpfe heben die Stufe, sofortiger Rückzug nicht', () {
      final j = start()
        ..friendship['steintroll'] = 5
        ..choosePartner('steintroll');
      final open = OpenFight('x', 'moosling');
      j.fights.add(open);
      j.finishFight(
        'x',
        fightFor(j, open),
        exercise: 'squat',
        today: today,
        random: random,
      );
      expect(j.partnerFights, isEmpty);
      for (var i = 1; i < 10; i++) {
        expect(beat(j, 'moosling').partnerLevel, isNull);
      }
      expect(j.fightsToNextPartnerLevel('steintroll'), 1);
      expect(beat(j, 'moosling').partnerLevel, 2);
      expect(j.boosts.last.effects.single['value'], 15);
      j.partnerFights['steintroll'] = 25;
      expect(j.partnerLevel('steintroll'), 3);
      expect(j.fightsToNextPartnerLevel('steintroll'), isNull);
    });

    test('alter Spielstand ohne Gym: feste Siege zählen nachträglich', () {
      final j = start()
        ..addSteps(9000, random)
        ..travelTo('birkenweiler', random)
        ..travelTo('moosbruch', random)
        ..travelTo('wolfsschlucht', random);
      // Offen bleibt nur der zweite Moosling im Moosbruch.
      for (final f in [...j.fights]) {
        if (f.key != 'birkenweiler__moosbruch#1') win(j, f);
      }
      final old = j.toJson()
        ..remove('friendship')
        ..remove('partnerFights')
        ..remove('partner');
      final loaded = Journey.fromJson(
        r,
        jsonDecode(jsonEncode(old)) as Json,
        exercises: j.exercises,
      );
      expect(loaded.friendship, {
        'moosling': 2,
        'beinhard': 1,
        'muskelkater': 1,
        'plankenstein': 1,
        'dornwolf': 2,
      });
      expect(loaded.partner, isNull);
      // Nur einmal, nicht bei jedem Laden.
      expect(reload(loaded).friendship, loaded.friendship);
    });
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

  test('jedes Ereignis wartet nach dem ersten Lauf und kommt nur einmal', () {
    final j = start()
      ..travelTo('birkenweiler', random)
      ..addSteps(400, random);
    expect(j.stops.single.encounter, 'botin');
    final gold = j.gold;
    expect(j.finishStop(j.stops.single.key, random).gold, greaterThan(0));
    expect(j.gold, greaterThan(gold));
    j
      ..turnBack(random)
      ..addSteps(400, random);
    expect(j.stops, isEmpty);
  });

  Journey atSwampChoice() {
    final j = start()
      ..travelTo('birkenweiler', random)
      ..addSteps(1500, random)
      ..travelTo('moosbruch', random)
      ..addSteps(1600, random);
    j.stops.removeWhere((s) => s.encounter != 'sumpfweg');
    expect(j.stops, hasLength(1));
    return j;
  }

  test('Abkürzung bringt Schritte und einen Kampf', () {
    final j = atSwampChoice();
    final left = j.stepsToTarget, fights = j.fights.length;
    j.choose(j.stops.single.key, 'kurz', random);
    expect(j.stepsToTarget, left - 400);
    expect(j.fights.length, greaterThan(fights));
    final chosen = j.fights.firstWhere((f) => f.key.startsWith('choice:'));
    win(j, chosen);
    expect(j.clues, isEmpty);
  });

  test('Umweg kostet erst Schritte, dann gibt es Truhe und Hinweis', () {
    var j = atSwampChoice();
    final left = j.stepsToTarget;
    j.choose(j.stops.single.key, 'lang', random);
    j.addSteps(500, random);
    j = reload(j);
    expect(j.stepsToDetourEnd, 100);
    expect(j.stepsToTarget, left);
    expect(j.clues, isEmpty);
    j.addSteps(150, random);
    expect(j.detours, isEmpty);
    expect(j.stepsToTarget, left - 50);
    expect(j.chests.values, contains('wegtruhe'));
    expect(j.clues, ['sumpfweg']);
  });

  test('die Furt verrät ihren Hinweis erst nach dem Sieg', () {
    final j = start()..stops.add(Stop('test:furt:0', 'furt'));
    j.choose('test:furt:0', 'kurz', random);
    expect(j.bank, 500);
    expect(j.clues, isEmpty);
    win(j, j.fights.single);
    expect(j.clues, ['furt']);
  });

  test('das Versteck öffnet sich mit dem fünften Hinweis', () {
    final j = start()
      ..place = 'trollpass'
      ..visited.addAll(['trollpass', 'hohlfeste'])
      ..cleared.addAll(['wolfsschlucht', 'grauhoehle', 'trollpass'])
      ..choiceClues.add('sumpfweg');
    expect(j.cluesMissing, 1);
    j.stops.add(Stop('test:geroell:0', 'geroell'));
    j.choose('test:geroell:0', 'lang', random);
    expect(j.fights, isEmpty);
    j.addSteps(900, random);
    expect(j.fights.single.enemy, 'hohlkoenig');
    expect(j.weakenedPhases, 0);
    j
      ..cleared.add('nebelkapelle')
      ..visited.add('alte_muehle')
      ..choiceClues.add('furt');
    expect(j.weakenedPhases, 3);
    win(j, j.fights.single);
    expect(j.bossBeaten, isTrue);
    expect(j.fights, isEmpty);
  });

  test('der Boss ist auch ohne Glück bei Entscheidungen zu finden', () {
    final all = (r.content.area['clues'] as Json)['all'] as List;
    final sure = all.where((c) => (c as Json)['from'] != 'choice');
    expect(
      sure.length,
      greaterThanOrEqualTo(
        (r.content.area['clues'] as Json)['needed'] as int,
      ),
    );
  });

  test('Spielstand von vor den Ereignissen lädt und behält den Boss', () {
    final j = start()
      ..place = 'hohlfeste'
      ..visited.addAll(['wolfsschlucht', 'grauhoehle', 'hohlfeste'])
      ..cleared.addAll(['wolfsschlucht', 'grauhoehle']);
    j.fights.add(OpenFight('gate:hohlfeste', 'hohlkoenig', life: 100));
    final old = j.toJson()
      ..remove('stops')
      ..remove('detours')
      ..remove('choiceClues');
    final loaded = Journey.fromJson(
      r,
      jsonDecode(jsonEncode(old)) as Json,
      exercises: j.exercises,
    );
    expect(loaded.clues, ['wolfsschlucht', 'grauhoehle']);
    expect(loaded.fights.single.life, 100);
    // Die Truhen der geschafften Etappen gibt es nachträglich, aber nur einmal.
    expect(loaded.stagesDone, {'1-3', '1-5'});
    expect(loaded.chests.values, ['etappe_3', 'etappe_5']);
    expect(reload(loaded).toJson(), loaded.toJson());
  });

  test('bekannte Wege bringen höchstens drei wartende Überraschungen', () {
    final j = start()
      ..travelTo('birkenweiler', random)
      ..addSteps(1500, random);
    j.stops.clear();
    for (var i = 0; i < 10; i++) {
      j
        ..travelTo(i.isEven ? 'grenzlager' : 'birkenweiler', random)
        ..addSteps(1500, random);
    }
    final waiting = [...j.stops.map((s) => s.key), ...j.chests.keys];
    expect(waiting.where((key) => key.startsWith('surprise:')), hasLength(3));
  });

  test('Testereignisse: jede Art einmal, doppelt drücken stapelt nichts', () {
    final j = start()..addTestEncounters();
    expect(
      {for (final s in j.stops) j.encounterData(s.encounter)['type']},
      {'choice', 'rest', 'meeting'},
    );
    expect(j.chests, hasLength(1));
    final before = j.toJson();
    j.addTestEncounters();
    expect(j.toJson(), before);
  });

  group('Kapitel 1', () {
    /// Springt durch Etappen, bis [id] die nächste ist.
    void skipTo(Journey j, String id) {
      while (j.stage!.id != id) {
        j.skipStage();
      }
    }

    test('ein Ort schließt seine Etappe ab, der Wächter erst besiegt', () {
      final j = start()
        ..travelTo('birkenweiler', random)
        ..addSteps(9000, random);
      expect(j.stagesDone, {'1-1'});
      expect(j.chests, containsPair('stage:1-1:etappe_1', 'etappe_1'));
      expect(j.stage!.id, '1-2');
      skipTo(j, '1-3');
      expect(j.skipStage(), 'dornwolf');
      expect(j.stage!.id, '1-3');
      win(j, j.fights.firstWhere((f) => f.isGate));
      expect(j.stage!.id, '1-4');
      expect(j.chests, contains('stage:1-3:etappe_3'));
    });

    test('Beutewahl: eins von drei, übersteht das Speichern', () {
      final j = start({'squat', 'pushup'});
      skipTo(j, '1-4');
      final key = j.chests.keys.firstWhere(
        (k) => k.startsWith('stage:1-3'),
      );
      final reward = j.openChest(key, random);
      expect(reward.offer, key);
      expect(reward.items, isEmpty);
      final loaded = reload(j);
      final picks = loaded.offers[key]!;
      expect(picks, hasLength(3));
      expect(loaded.owned.intersection({...picks}), isEmpty);
      expect(loaded.takeOffer(key, 'gibtsnicht'), isFalse);
      expect(loaded.takeOffer(key, picks[1]), isTrue);
      expect(loaded.owned, contains(picks[1]));
      expect(loaded.owned, isNot(contains(picks[0])));
      expect(loaded.offers, isEmpty);
      expect(loaded.takeOffer(key, picks[0]), isFalse);
    });

    test('Beutewahl bietet ein Teil zum angefangenen Set an', () {
      for (var seed = 0; seed < 20; seed++) {
        final j = start({'squat', 'pushup'});
        skipTo(j, '1-4');
        j.owned.add('gaesteliste');
        final key = j.chests.keys.firstWhere(
          (k) => k.startsWith('stage:1-3'),
        );
        j.openChest(key, Random(seed));
        final open = r.content.items.values.where(
          (i) => i.set == 'tuersteher' && !j.owned.contains(i.id),
        );
        final pool = ((r.content.area['chests'] as Json)['etappe_3']
            as Json)['choices'] as List;
        if (open.any((i) => pool.contains(i.id))) {
          expect(
            j.offers[key]!.map((id) => r.content.items[id]!.set),
            contains('tuersteher'),
          );
        }
      }
    });

    test('wer alles hat, findet Eisen statt einer Auswahl', () {
      final j = start({'squat', 'pushup'});
      skipTo(j, '1-4');
      j.owned.addAll(r.content.items.keys);
      final key = j.chests.keys.firstWhere(
        (k) => k.startsWith('stage:1-3'),
      );
      final reward = j.openChest(key, random);
      expect((reward.offer, reward.iron), (null, 2));
      expect(j.iron, 2);
    });

    test('Schmiede öffnet nach dem Kapitel und tauscht Altes gegen Sets', () {
      final j = start({'squat', 'pushup'})
        ..owned.addAll(['lederwams', 'plattenpanzer', 'jagdspeer'])
        ..iron = 3
        ..gold = 50;
      expect(j.smelt('plattenpanzer'), isFalse);
      while (j.stage != null) {
        j.skipStage();
      }
      expect((j.bossBeaten, j.embers, j.forgeOpen), (true, 1, true));
      expect(j.forge('sanduhr'), isFalse);
      j.equipped['armor'] = 'plattenpanzer';
      expect(j.smeltValue('plattenpanzer'), 0);
      expect(j.smeltValue('knueppel'), 0);
      final value = j.smeltValue('lederwams');
      expect(value, greaterThan(0));
      expect(j.smelt('lederwams'), isTrue);
      expect(j.iron, 3 + value);
      expect(j.owned, isNot(contains('lederwams')));
      expect(j.forge('sanduhr'), isTrue);
      expect((j.iron, j.gold), (value - 1, 0));
      expect(j.owned, contains('sanduhr'));
      expect(j.forgeable.map((i) => i.id), isNot(contains('sanduhr')));
      expect(j.skipStage(), isNull);
      expect(reload(j).toJson(), j.toJson());
    });

    test('nach zwei Niederlagen darf die Macke halbiert werden', () {
      final j = start();
      skipTo(j, '1-3');
      j.skipStage();
      final open = j.fights.firstWhere((f) => f.enemy == 'dornwolf');
      for (var i = 0; i < 2; i++) {
        expect(j.canEase(open), isFalse);
        final f = fightFor(j, open)
          ..rep('squat', seconds: 4, grade: 80)
          ..endRound();
        j.finishFight(
          open.key,
          f,
          exercise: 'squat',
          today: today,
          random: random,
        );
      }
      expect(open.losses, 2);
      // Beim Dornwolf gibt es nichts zu halbieren, beim Troll schon.
      final troll = OpenFight('x', 'steintroll', losses: 2);
      expect(j.canEase(troll), isTrue);
      expect(j.canEase(OpenFight('x', 'moosling', losses: 9)), isFalse);
    });
  });

  test('die ganze Reise lässt sich durchspielen', () {
    final j = start();
    for (final p in [
      'birkenweiler', 'moosbruch', 'wolfsschlucht', 'brueckenwacht', //
      'nebelkapelle', 'brueckenwacht', 'grauhoehle', 'trollpass', 'hohlfeste',
    ]) {
      j.travelTo(p, random);
      expect(j.target, p);
      while (j.trip != null || j.detours.isNotEmpty) {
        j.addSteps(900, random);
        while (j.stops.isNotEmpty) {
          final s = j.stops.first;
          j.encounterData(s.encounter)['type'] == 'choice'
              ? j.choose(s.key, 'lang', random)
              : j.finishStop(s.key, random);
        }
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
    expect(j.stage, isNull);
    expect(j.owned, containsAll(['koenigsklinge', 'hammer_der_tiefe']));
    expect(j.shops, ['wanderhaendler']);
    expect(j.level, greaterThanOrEqualTo(7));
    // Wer sauber trainiert, hat nach einem Durchgang die häufigen Gegner im Gym.
    expect(
      j.friends.map((e) => e.id),
      containsAll(['moosling', 'dornwolf', 'knochenwaechter', 'steintroll']),
    );
  });
}
