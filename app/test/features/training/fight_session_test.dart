import 'dart:io';

import 'package:fitness_rpg/features/training/fight/fight_session.dart';
import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_body.dart';

/// Steuert einen Kampf mit 30 Bildern je Sekunde.
class Player {
  Player(this.session);

  final FightSession session;
  final events = <FightEvent>[];
  double ms = 0;

  int count<T>() => events.whereType<T>().length;

  void _step(Pose? pose) {
    events.addAll(session.onFrame(PoseFrame(ms, pose)));
    ms += 1000 / 30;
  }

  void stand(double seconds) {
    for (var i = 0; i < seconds * 30; i++) {
      _step(squatPose(standing));
    }
  }

  void vanish(double seconds) {
    for (var i = 0; i < seconds * 30; i++) {
      _step(null);
    }
  }

  void squat(double seconds, {double dip = 80}) {
    for (var i = 0; i <= seconds * 30; i++) {
      _step(squatPose(squatBend(i / 30, seconds, dip: dip)));
    }
    stand(0.3);
  }

  void plank(double seconds) {
    for (var i = 0; i < seconds * 30; i++) {
      _step(pushupPose(stretched));
    }
  }

  void pushup(double seconds) {
    for (var i = 0; i <= seconds * 30; i++) {
      _step(pushupPose(squatBend(i / 30, seconds)));
    }
    plank(0.3);
  }

  void untilRound() {
    while (session.phase != FightPhase.round) {
      stand(0.1);
    }
  }
}

void main() {
  late WorldRules rules;
  setUpAll(() async {
    rules = WorldRules(
      await WorldContent.load((f) => File('../content/data/$f').readAsString()),
    );
  });

  Player start({double share = 0.75, double? enemyLife}) => Player(
    FightSession(
      rules: rules,
      enemy: rules.content.enemies['moosling']!,
      exercise: const Squat(),
      share: share,
      enemyLife: enemyLife,
    ),
  );

  Player boss({bool both = false, int weakened = 0}) => Player(
    FightSession(
      rules: rules,
      enemy: rules.content.enemies['hohlkoenig']!,
      exercise: const Squat(),
      share: 0.75,
      level: 8,
      weakened: weakened,
      switchTo: both ? (exercise: const Pushup(), share: 0.75) : null,
    ),
  );

  Player against(
    String enemy, {
    bool both = false,
    bool eased = false,
    List<String> gear = const [],
  }) {
    final items = [for (final id in gear) rules.content.items[id]!];
    return Player(
      FightSession(
        rules: rules,
        enemy: rules.content.enemies[enemy]!,
        exercise: const Squat(),
        share: 0.75,
        level: 7,
        eased: eased,
        gear: [...items, ...rules.setBonuses(items)],
        switchTo: both ? (exercise: const Pushup(), share: 0.75) : null,
      ),
    );
  }

  test('Steinhaut: Regel steht da, schnelle Kniebeugen prallen ab', () {
    final p = against('steintroll')..untilRound();
    expect(p.session.phaseCall, 'Steinhaut: ab 4 s');
    expect(p.events.whereType<RoundStarted>().single.rule, contains('4 Sek'));
    p.squat(3);
    expect(p.session.reps.last.bounced, isTrue);
    expect(p.session.reps.last.hint, 'Langsamer!');
    p.squat(5);
    expect(p.session.reps.last.bounced, isFalse);
    final eased = against('steintroll', eased: true)..untilRound();
    expect(eased.session.phaseCall, 'Steinhaut: ab 3 s');
  });

  test('Wachablösung: im Wechsel jede Runde eine neue Übung', () {
    final p = against('knochenwaechter', both: true)..untilRound();
    p.squat(4);
    while (p.session.phase == FightPhase.round) {
      p.stand(1);
    }
    expect(p.events.whereType<RoundEnded>().single.next?.id, 'pushup');
    expect(p.session.exercise.id, 'pushup');
    expect(p.session.phaseCall, isNull);

    final same = against('knochenwaechter')..untilRound();
    same.squat(4);
    while (same.session.phase == FightPhase.round) {
      same.stand(1);
    }
    expect(same.session.exercise.id, 'squat');
    expect(same.session.phaseCall, 'Kennt er schon: nur 75 %');
  });

  test('Türsteher: Abwehr schlägt zurück und zählt als Schaden', () {
    final p = against(
      'dornwolf',
      gear: ['absperrkeule', 'breitschulterplatte', 'gaesteliste'],
    )..untilRound();
    while (p.count<EnemyAttacked>() == 0) {
      p.squat(4);
    }
    final attack = p.events.whereType<EnemyAttacked>().first;
    expect((attack.blocked, attack.damage, attack.reflected), (true, 0, 6));
    final hits = p.session.reps.fold<double>(0, (sum, r) => sum + r.damage);
    expect(p.session.damageDealt, hits + 6);
  });

  test('Boss: am Panzer prallen schnelle Kniebeugen ab', () {
    final p = boss()..untilRound();
    expect(p.session.phaseCall, 'Panzer: ab 4 s');
    p.squat(3);
    expect(p.session.reps.last.bounced, isTrue);
    expect(p.session.reps.last.hint, 'Langsamer!');
    p.squat(5);
    expect(p.session.reps.last.bounced, isFalse);
  });

  test('Boss: geschaffte Phase beendet die Runde, dann neue Übung', () {
    final p = boss(both: true, weakened: 1)..untilRound();
    p.session.fight.enemyLife = 480;
    while (p.session.phase == FightPhase.round) {
      p.squat(5);
    }
    final end = p.events.whereType<RoundEnded>().single;
    expect(end.phaseBroken, isTrue);
    expect(end.next?.id, 'pushup');
    expect(p.session.exercise.id, 'pushup');
    // Wer noch steht, liegt nicht: Die Runde wartet auf den Liegestütz.
    p.stand(70);
    expect(p.session.phase, FightPhase.round);
    expect(p.session.paused, isTrue);
    expect(p.count<EnemyAttacked>(), 0);
    p.plank(2);
    expect(p.session.paused, isFalse);
    p.pushup(5);
    expect(p.session.reps.last.bounced, isFalse);
    expect(p.session.reps.last.damage, greaterThan(5));
  });

  test('Boss: mit einer Übung wechselt das Tempo, am Ende zählt die Serie', () {
    final p = boss()..untilRound();
    while (p.session.roundNumber == 1) {
      p.squat(5);
    }
    p.session.skipRest();
    p.untilRound();
    expect(p.session.phaseCall, 'Jetzt langsam: ab 4 s');
    p.squat(5);
    expect(p.session.reps.last.nextBrisk, isTrue);
    expect(p.session.phaseCall, 'Jetzt zügig: unter 3 s');
    p.squat(2.4);
    expect(p.session.reps.last.bounced, isFalse);
    while (p.session.roundNumber == 2) {
      p.squat(p.session.fight.wantsBrisk == true ? 2.4 : 5);
    }
    p.session.skipRest();
    p.untilRound();
    p
      ..squat(5)
      ..squat(5);
    expect(p.session.phaseCall, 'Endspurt: Serie 2');
    while (p.session.phase != FightPhase.finished) {
      p.squat(5);
    }
    expect(p.session.won, isTrue);
  });

  test('beginnt erst, wenn der Körper ruhig im Bild ist', () {
    final p = start()..vanish(5);
    expect(p.session.phase, FightPhase.setup);
    p.stand(2);
    expect(p.session.phase, FightPhase.countdown);
    p.vanish(1);
    expect(p.session.phase, FightPhase.setup);
    p.stand(6);
    expect(p.session.phase, FightPhase.round);
    expect(p.count<RoundStarted>(), 1);
  });

  test('langsame Kniebeugen besiegen den Moosling', () {
    final p = start()..untilRound();
    while (p.session.phase != FightPhase.finished) {
      p.squat(5);
    }
    expect(p.session.won, isTrue);
    expect(p.events.last, isA<FightEnded>());
    expect(p.session.damageDealt, greaterThan(200));
    expect(p.session.reps.first.tier, 'perfect');
    expect(p.count<DepthReached>(), greaterThan(3));
  });

  test('eine langsame macht viel mehr Schaden als eine schnelle', () {
    final slow = start()..untilRound();
    slow.squat(6);
    final fast = start()..untilRound();
    fast.squat(1.2);
    final (s, f) = (slow.session.reps.single, fast.session.reps.single);
    expect(s.damage, greaterThan(5 * f.damage));
    expect(f.hint, 'Langsamer und kontrollierter');
  });

  test('wer nur dasteht, wird angegriffen und zieht sich zurück', () {
    final p = start()..untilRound();
    for (var i = 0; i < 400 && p.session.phase != FightPhase.finished; i++) {
      p.stand(1);
    }
    expect(p.session.phase, FightPhase.finished);
    expect(p.session.won, isFalse);
    expect(p.count<RoundEnded>(), 2);
    expect(p.count<EnemyAttacked>(), 6);
    expect(p.session.roundNumber, 3);
  });

  test('gute Wiederholungen wehren Angriffe ab', () {
    final p = start()..untilRound();
    while (p.count<EnemyAttacked>() == 0) {
      p.squat(4);
    }
    expect(p.events.whereType<EnemyAttacked>().first.blocked, isTrue);
  });

  test('ohne Sicht steht der Kampf still und geht danach weiter', () {
    final p = start()..untilRound();
    p
      ..stand(5)
      ..vanish(1);
    expect(p.session.paused, isTrue);
    final left = p.session.fight.roundSecondsLeft;
    p.vanish(60);
    expect(p.session.fight.roundSecondsLeft, left);
    expect(p.count<EnemyAttacked>(), 0);
    expect(p.count<SightLost>(), 1);
    p.stand(2);
    expect(p.session.paused, isFalse);
    expect(p.count<SightBack>(), 1);
    expect(p.session.fight.roundSecondsLeft, lessThan(left));
  });

  test('Sicht weg mitten in der Kniebeuge bestraft nicht', () {
    final p = start()..untilRound();
    for (var i = 0; i < 60; i++) {
      p._step(squatPose(squatBend(i / 30, 4)));
    }
    p
      ..vanish(2)
      ..stand(2);
    expect(p.session.reps, isEmpty);
    expect(p.session.misses, 0);
  });

  test('zu flach macht keinen Schaden und halbiert die Kombo', () {
    final p = start()..untilRound();
    p
      ..squat(5)
      ..squat(5);
    final combo = p.session.fight.comboPct, life = p.session.fight.enemyLife;
    p.squat(3, dip: 130);
    expect(p.session.misses, 1);
    expect(p.session.fight.enemyLife, life);
    expect(p.session.fight.comboPct, closeTo(combo / 2, 0.01));
  });

  test('eine angefangene Kniebeuge zählt über das Rundenende hinaus', () {
    final p = start(enemyLife: 5000)..untilRound();
    while (p.session.fight.roundSecondsLeft > 2) {
      p.stand(0.1);
    }
    p.squat(5);
    expect(p.session.reps, hasLength(1));
    expect(p.session.reps.single.round, 1);
    expect(p.session.phase, FightPhase.rest);
    p.session.skipRest();
    p.stand(4);
    expect(p.session.roundNumber, 2);
    expect(p.session.phase, FightPhase.round);
  });

  test('Hinweise zum Aufstellen passen zum Problem', () {
    final pose = squatPose(standing);
    final cut = Pose(
      image: [
        for (final (i, p) in pose.image.indexed)
          i == Joint.kneeL || i == Joint.kneeR ? PosePoint(p.x, 1.2, 0, .9) : p,
      ],
      world: pose.world,
      aspect: pose.aspect,
    );
    String hintFor(Pose? pose) {
      final player = start().._step(pose);
      return sightHint(const Squat(), player.session.tracker.problem, pose);
    }

    expect(hintFor(null), contains('Schultern bis Knie'));
    expect(hintFor(cut), contains('Geh etwas zurück'));
    expect(hintFor(squatPose(100)), 'Stell dich aufrecht hin.');
  });
}
