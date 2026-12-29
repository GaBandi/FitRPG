import 'dart:io';
import 'dart:math';

import 'package:fitness_world/fitness_world.dart';
import 'package:test/test.dart';

void main() {
  late WorldContent c;
  late WorldRules r;
  setUpAll(() async {
    c = await WorldContent.load((f) => File('data/$f').readAsString());
    r = WorldRules(c);
  });
  List<Json> list(String k) => (c.area[k] as List).cast<Json>();

  group('Inhalte', () {
    test('Umfang wie im Konzept', () {
      expect(list('places'), hasLength(10));
      expect(c.enemies, hasLength(8));
      expect(c.items, hasLength(26));
      expect(c.stages, hasLength(7));
    });

    test('alle Verweise zeigen auf vorhandene Einträge', () {
      final places = list('places').map((p) => p['id']).toSet();
      final chests = c.area['chests'] as Json;
      final shops = c.area['shops'] as Json;
      final slots = (c.texts['slots'] as Json).keys;
      expect(places, contains(c.area['start']));
      for (final p in list('places')) {
        if (p['gate'] != null) expect(c.enemies.keys, contains(p['gate']));
        if (p['chest'] != null) expect(chests.keys, contains(p['chest']));
        if (p['shop'] != null) expect(shops.keys, contains(p['shop']));
      }
      for (final route in list('routes')) {
        expect(places, containsAll([route['from'], route['to']]));
        expect(c.enemies.keys, containsAll(route['repeatEnemies'] as List));
        for (final e in (route['events'] as List).cast<Json>()) {
          expect(e['atPct'], inExclusiveRange(0, 100));
          final pool = switch (e['type']) {
            'fight' => (c.enemies.keys, e['enemy']),
            'chest' => (chests.keys, e['chest']),
            _ => (shops.keys, e['shop']),
          };
          expect(pool.$1, contains(pool.$2));
        }
      }
      final routes = list('routes').map((r) => r['id']);
      for (final e in list('encounters')) {
        final id = e['id'] as String;
        expect(c.name('encounters', id), isNotEmpty);
        if (e['route'] != null) expect(routes, contains(e['route']));
        if (e['type'] == 'chest') expect(chests.keys, contains(e['chest']));
        for (final o in (e['options'] as List? ?? []).cast<Json>()) {
          expect(((c.texts['encounters'] as Json)[id] as Json)[o['id']],
              isNotEmpty);
          if (o['enemy'] != null) {
            expect(c.enemies.keys, contains(o['enemy']));
          }
          if (o['chest'] != null) expect(chests.keys, contains(o['chest']));
        }
      }
      for (final clue in ((c.area['clues'] as Json)['all'] as List)) {
        expect(c.label('clues', (clue as Json)['id'] as String), isNotEmpty);
      }
      for (final e in c.enemies.values.where((e) => e.boss)) {
        expect(e.phases, hasLength(e.rounds.length));
        for (final (p, weak, tempo) in [
          for (final p in e.phases)
            for (final weak in [false, true])
              for (final tempo in [false, true]) (p, weak, tempo),
        ]) {
          expect(
            c.phaseText(p, weakened: weak, tempo: tempo),
            isNot(contains('{')),
          );
        }
      }
      for (final s in shops.values) {
        expect(c.items.keys, containsAll(s as List));
      }
      for (final ch in chests.values.cast<Json>()) {
        if (ch['item'] != null) expect(c.items.keys, contains(ch['item']));
        expect(c.items.keys, containsAll(ch['choices'] as List? ?? []));
      }
      for (final e in c.enemies.values.where((e) => e.canBefriend)) {
        expect(c.cheer(e.id), isNotEmpty);
        for (var level = 1; level <= 3; level++) {
          expect(c.effectText(e.partnerEffect(level)), isNot(contains('{')));
        }
      }
      for (final s in c.stages) {
        expect(places, containsAll(s.places));
        expect(c.enemies.keys, containsAll(s.enemies));
        expect(chests.keys, containsAll(s.chests));
        for (final key in ['name', 'text', 'done']) {
          expect(((c.texts['stages'] as Json)[s.id] as Json)[key], isNotEmpty);
        }
        for (final chest in s.chests) {
          expect(c.label('chests', chest), isNotEmpty);
        }
      }
      for (final e in c.enemies.values.where((e) => e.quirk != null)) {
        for (final key in ['name', 'text', 'tip']) {
          expect(c.quirkText(e, key), isNot(contains('{')));
        }
      }
      for (final s in c.sets) {
        expect(c.name('sets', s.id), isNotEmpty);
        expect(
          c.items.values.where((i) => i.set == s.id).map((i) => i.slot),
          unorderedEquals(['weapon', 'armor', 'talisman']),
        );
        for (final e in s.bonuses.expand((b) => b.effects)) {
          expect(c.effectText(e), isNot(contains('{')));
        }
      }
      for (final e in c.enemies.values) {
        expect(c.items.keys, containsAll(e.itemWeights.keys));
        if (e.firstWinItem != null) {
          expect(c.items.keys, contains(e.firstWinItem));
        }
      }
      for (final i in c.items.values) {
        expect(slots, contains(i.slot));
      }
    });

    test('jeder Ort ist erreichbar und jeder Gegenstand erhältlich', () {
      final seen = {c.area['start']};
      for (var i = 0; i < 10; i++) {
        for (final e in list('routes')) {
          if (seen.contains(e['from']) || seen.contains(e['to'])) {
            seen.addAll([e['from'], e['to']]);
          }
        }
      }
      expect(seen, hasLength(10));
      final available = {
        ...c.startItems,
        for (final s in (c.area['shops'] as Json).values) ...(s as List),
        for (final ch in (c.area['chests'] as Json).values.cast<Json>()) ...[
          ch['item'],
          ...?(ch['choices'] as List?),
        ],
        for (final e in c.enemies.values) ...[
          ...e.itemWeights.keys,
          e.firstWinItem,
        ],
      };
      expect(available, containsAll(c.items.keys));
    });

    test('alles hat einen deutschen Text', () {
      for (final p in list('places')) {
        expect(c.name('places', p['id'] as String), isNotEmpty);
      }
      for (final e in c.enemies.keys) {
        expect(c.name('enemies', e), isNotEmpty);
      }
      final effects = (c.texts['effects'] as Json).keys;
      for (final i in c.items.values) {
        expect(c.name('items', i.id), isNotEmpty);
        for (final e in i.effects) {
          final suffix = e['type'] == 'damagePct' ? '.${e['exercise']}' : '';
          expect(effects, contains('${e['type']}$suffix'));
        }
      }
    });

    test('beste Ausrüstung bleibt unter der Grenze von 50 %', () {
      for (final ex in ['squat', 'pushup']) {
        var sum = 0.0;
        for (final slot in (c.texts['slots'] as Json).keys) {
          sum += c.items.values
              .where((i) => i.slot == slot)
              .map((i) => r.equipmentDamagePct([i], ex, 100))
              .reduce(max);
        }
        expect(sum, lessThanOrEqualTo(50));
      }
    });
  });

  group('Macken und Sets', () {
    Fight against(String enemy, List<String> gear, {bool eased = false}) {
      final items = [for (final id in gear) c.items[id]!];
      return Fight(
        r,
        c.enemies[enemy]!,
        shares: {'squat': .75, 'pushup': .75},
        gear: [...items, ...r.setBonuses(items)],
        level: 8,
        eased: eased,
      );
    }

    test('an der Steinhaut prallen schnelle Wiederholungen ab', () {
      final slow = against('steintroll', [])
        ..rep('squat', seconds: 4, grade: 80);
      expect(slow.bounced, isFalse);
      final fast = against('steintroll', []);
      final dealt = fast.rep('squat', seconds: 3.9, grade: 80);
      expect(fast.bounced, isTrue);
      expect(dealt, closeTo(4 * 3.9 * .8 * .25, 1e-9));
      final eased = against('steintroll', [], eased: true)
        ..rep('squat', seconds: 3.9, grade: 80);
      expect(eased.bounced, isFalse);
    });

    test('die Wachablösung bestraft dieselbe Übung in zwei Runden', () {
      double second(String exercise, {bool eased = false}) {
        final f = against('knochenwaechter', [], eased: eased)
          ..rep('squat', seconds: 4, grade: 60)
          ..endRound();
        expect(f.repeats(exercise), exercise == 'squat');
        return f.rep(exercise, seconds: 4, grade: 60);
      }

      // Liegestütze sind in Runde zwei außerdem seine Schwäche.
      expect(second('pushup'), closeTo(4 * 4 * .6 * 1.2, 1e-9));
      expect(second('squat'), closeTo(4 * 4 * .6 * .75, 1e-9));
      expect(second('squat', eased: true), closeTo(4 * 4 * .6 * .9, 1e-9));
    });

    test('zwei Teile geben den ersten, drei den zweiten Bonus', () {
      List<String> bonus(List<String> ids) => [
            for (final b in r.setBonuses([for (final i in ids) c.items[i]!]))
              b.effects.single['type'] as String,
          ];
      expect(bonus(['absperrkeule', 'kriechpanzer']), isEmpty);
      expect(bonus(['absperrkeule', 'gaesteliste']), ['blockedDamagePct']);
      expect(
        bonus(['schneckenhammer', 'kriechpanzer', 'sanduhr']),
        ['damagePctMinSec', 'slowDelaySec'],
      );
    });

    test('Türsteher: Abwehr kostet nichts und schlägt zurück', () {
      final f = against('dornwolf', [
        'absperrkeule',
        'breitschulterplatte',
        'gaesteliste',
      ])
        ..rep('squat', seconds: 4, grade: 80);
      final (life, enemy) = (f.life, f.enemyLife);
      final attack = f.advance(7).single;
      expect(attack, (damage: 0, blocked: true, reflected: 6));
      expect(f.life, life);
      expect(f.enemyLife, enemy - 6);
      f.advance(7);
      expect(f.life, life - 15);
    });

    test('Rückschlag beendet Kampf, aber keine Bossphase zu früh', () {
      const set = ['absperrkeule', 'breitschulterplatte', 'gaesteliste'];
      final f = against('dornwolf', set)
        ..enemyLife = 20
        ..rep('squat', seconds: 1.5, grade: 70)
        ..enemyLife = 5
        ..advance(7);
      expect(f.state, FightState.won);
      final boss = against('hohlkoenig', set);
      boss
        ..advance(10)
        ..rep('squat', seconds: 5, grade: 70)
        ..enemyLife = boss.enemyMaxLife * 2 / 3 + 1
        ..advance(3);
      expect(boss.phaseBroken, isTrue);
      expect(boss.enemyLife, closeTo(boss.enemyMaxLife * 2 / 3, 1e-6));
    });

    test('Schneckentempo: mehr Schaden und späterer Angriff', () {
      final f = against('steintroll', [
        'schneckenhammer',
        'kriechpanzer',
        'sanduhr',
      ]);
      expect(r.equipmentDamagePct(f.gear, 'squat', 80, seconds: 4.4), 10);
      expect(r.equipmentDamagePct(f.gear, 'squat', 80, seconds: 4.5), 25);
      final before = f.secondsToAttack;
      for (var i = 0; i < 2; i++) {
        f.rep('squat', seconds: 5, grade: 80);
      }
      expect(f.secondsToAttack, before);
      f.rep('squat', seconds: 5, grade: 80);
      expect(f.secondsToAttack, before + 1);
    });
  });

  group('Regeln', () {
    test('Tagesgrenze halbiert Schritte ab 12.000', () {
      expect(r.effectiveSteps(8000), 8000);
      expect(r.effectiveSteps(14000), 13000);
      expect(r.effectiveStepsGained(11000, 13000), 1500);
      expect(
        r.distance(1000, [c.items['wanderstiefel']!]),
        closeTo(1100, 1e-6),
      );
    });

    test('Rechenbeispiel aus dem Konzept', () {
      for (final (sec, rom, posture, grade, damage) in [
        (6.0, 1.0, .9, 97.5, 23.4),
        (3.0, .9, .9, 76.0, 9.1),
        (1.2, .7, .7, 47.25, 2.3),
      ]) {
        final g = r.grade(rangeOfMotion: rom, seconds: sec, posture: posture);
        expect(g, closeTo(grade, .01));
        expect(r.repDamage(seconds: sec, grade: g), closeTo(damage, .05));
      }
    });

    test('Einstufung bleibt in den Grenzen', () {
      expect(r.shareFromTest([]), .3);
      expect(r.shareFromTest([4, 4, 4, 4, 4]), .5);
      expect(r.shareFromTest(List.filled(20, 10)), 1);
      expect(r.fitnessFactor(.75), 1);
      expect(r.shareAfterDefeat(.8, .8, 40), .8);
      expect(r.shareAfterDefeat(.8, .8, 80), closeTo(.744, 1e-9));
    });

    test('Level aus Erfahrung', () {
      expect(r.levelForXp(0), 1);
      expect(r.levelForXp(60), 2);
      expect(r.levelForXp(99999), 10);
    });

    test('Beute: Garantie, keine Doppelten, Bosswaffe', () {
      final boss = c.enemies['hohlkoenig']!;
      final a = r.loot(boss, Random(1), owned: {}, winsWithoutItem: 3);
      expect(a.items, hasLength(2));
      expect(a.items.first, 'koenigsklinge');
      final b = r.loot(
        boss,
        Random(1),
        owned: c.items.keys.toSet(),
        winsWithoutItem: 3,
      );
      expect(b.items, isEmpty);
    });
  });

  group('Kampf', () {
    Fight fight(String enemy, {List<String> gear = const []}) => Fight(
          r,
          c.enemies[enemy]!,
          shares: {'squat': .75, 'pushup': .75},
          gear: [for (final g in gear) c.items[g]!],
        );

    void play(Fight f, double sec, double grade) {
      while (f.state == FightState.running) {
        while (!f.roundTimeUp && f.state == FightState.running) {
          f.advance(sec);
          f.rep(
            c.enemies[f.enemy.id]!.rounds[f.round].weakTo,
            seconds: sec,
            grade: grade,
          );
        }
        f.endRound();
      }
    }

    test('langsam und sauber gewinnt, schnell und flach nicht', () {
      final slow = fight('dornwolf'), fast = fight('dornwolf');
      play(slow, 5, 95);
      play(fast, 1.2, 47);
      expect(slow.state, FightState.won);
      expect(fast.state, FightState.lost);
      expect(fast.enemyLifeNextTime, lessThanOrEqualTo(fast.enemy.life * .75));
      expect(fast.xpGained, 24);
    });

    test('gute Wiederholung wehrt den nächsten Angriff ab', () {
      final a = fight('dornwolf')..advance(7);
      expect(a.life, 85);
      final b = fight('dornwolf')
        ..advance(3)
        ..rep('pushup', seconds: 5, grade: 80)
        ..advance(4);
      expect(b.life, closeTo(100 - 15 * .3, 1e-9));
    });

    test('Plattenpanzer verzögert den Angriff', () {
      final f = fight('dornwolf', gear: ['plattenpanzer'])..advance(8.7);
      expect(f.life, 100);
      f.advance(.1);
      expect(f.life, 85);
    });

    Fight boss({int weakened = 0, bool tempo = false, double? life}) => Fight(
          r,
          c.enemies['hohlkoenig']!,
          shares: {'squat': .75, 'pushup': .75},
          weakened: weakened,
          tempoSwitch: tempo,
          enemyLife: life,
        );

    test('Panzer: schnelle Wiederholungen prallen ab', () {
      final f = boss();
      final fast = f.rep('squat', seconds: 3.5, grade: 90);
      expect(f.bounced, isTrue);
      final slow = f.rep('squat', seconds: 4, grade: 90);
      expect(f.bounced, isFalse);
      expect(slow, greaterThan(4 * fast));
      final weak = boss(weakened: 1)..rep('squat', seconds: 3.5, grade: 90);
      expect(weak.bounced, isFalse);
    });

    test('eine Phase endet spätestens bei einem Drittel des Lebens', () {
      final f = boss(life: 300);
      while (!f.phaseBroken) {
        f.rep('squat', seconds: 5, grade: 95);
      }
      expect(f.enemyLife, closeTo(200, 1e-6));
      expect(f.rep('squat', seconds: 5, grade: 95), closeTo(0, 1e-6));
      f.endRound();
      expect(f.phaseBroken, isFalse);
      expect(f.state, FightState.running);
    });

    test('Wechsel mit nur einer Übung verlangt langsam und zügig', () {
      final f = boss(tempo: true)..endRound();
      expect(f.wantsBrisk, isFalse);
      f.rep('squat', seconds: 5, grade: 90);
      expect(f.wantsBrisk, isTrue);
      f.rep('squat', seconds: 5, grade: 90);
      expect(f.bounced, isTrue);
      expect(f.wantsBrisk, isTrue);
      final combo = f.comboPct;
      f.rep('squat', seconds: 2.5, grade: 65);
      expect(f.bounced, isFalse);
      expect(f.comboPct, greaterThan(combo));
      expect(f.wantsBrisk, isFalse);
    });

    test('Wechsel: der Hinweis halbiert seine Angriffe', () {
      final a = boss()..endRound();
      final b = boss(weakened: 2)..endRound();
      expect(b.advance(13).single.damage, a.advance(13).single.damage / 2);
    });

    test('Endspurt: die Serie wächst und reißt', () {
      final f = boss(life: 5000)
        ..endRound()
        ..endRound();
      final hits = [
        for (var i = 0; i < 3; i++) f.rep('squat', seconds: 5, grade: 90),
      ];
      expect(f.streak, 3);
      expect(hits[2], greaterThan(hits[1]));
      f.miss();
      expect(f.streak, 0);
    });

    test('Kombo wächst mit Zeit, halbiert sich, Metronom verzeiht einmal', () {
      final f = fight('hohlkoenig', gear: ['metronom'])
        ..rep('squat', seconds: 5, grade: 90)
        ..rep('squat', seconds: 5, grade: 90);
      expect(f.comboPct, 10);
      f.miss();
      expect(f.comboPct, 10);
      f.miss();
      expect(f.comboPct, 5);
    });
  });
}
