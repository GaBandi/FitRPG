import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fitness_rpg/features/raid/practice_raid.dart';
import 'package:fitness_rpg/features/raid/raid_boss.dart';
import 'package:fitness_rpg/features/raid/raid_link.dart';
import 'package:fitness_rpg/features/training/fight/fight_session.dart';
import 'package:fitness_rpg/features/training/motion/exercise.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../training/demo_body.dart';

/// Leitung, an der der Test selbst der Server ist.
class _Wire implements RaidSocket {
  final sent = <Map<String, Object?>>[];
  final _in = StreamController<String>(sync: true);
  final _closed = Completer<int>();

  void state({
    String phase = 'fight',
    double life = 1000,
    double? clock = 0,
    int ack = 0,
    bool ready = true,
    int? hitBy,
  }) => _in.add(
    jsonEncode({
      't': 'state',
      'code': 'K7RMA',
      'stars': 3,
      'phase': phase,
      'life': life,
      'max': 1000,
      'clock': clock == null ? null : clock * 1000,
      'you': 1,
      'ack': ack,
      'players': [
        for (final nr in [1, 2])
          {
            'nr': nr,
            'name': 'P$nr',
            'online': true,
            'ready': ready,
            'damage': 0,
            'reps': 0,
            'grade': 0,
          },
      ],
      if (hitBy != null) 'hit': {'nr': hitBy},
    }),
  );

  void drop(int code) => _closed.complete(code);
  List<Object?> sentHits() => [
    for (final m in sent)
      if (m['t'] == 'hit') m['n'],
  ];

  @override
  Stream<String> get messages => _in.stream;
  @override
  Future<int> get closed => _closed.future;
  @override
  void send(String text) {
    if (text != 'ping') sent.add((jsonDecode(text) as Map).cast());
  }

  @override
  void close() {}
}

void main() {
  late double now;
  late List<_Wire> wires;
  late List<bool> firsts;
  setUp(() {
    now = 100;
    wires = [];
    firsts = [];
  });

  RaidLink connect({bool keep = false}) {
    final link = RaidLink(({required first}) {
      firsts.add(first);
      wires.add(_Wire());
      return wires.last;
    }, now: () => now);
    if (!keep) addTearDown(link.dispose);
    return link;
  }

  group('Verbindung', () {
    test('eigene Treffer zählen sofort und genau einmal', () {
      final link = connect();
      wires.last.state(life: 900);
      link.hit(40, 90);
      expect(link.life, 860);
      wires.last.state(life: 700, hitBy: 2);
      expect(link.life, 660, reason: 'noch nicht bestätigt');
      wires.last.state(life: 660, ack: 1);
      expect(link.life, 660);
    });

    testWidgets('nach einem Funkloch kommen offene Treffer nach', (
      tester,
    ) async {
      final link = connect(keep: true);
      wires.last.state();
      link.hit(40, 90);
      wires.last.drop(1006);
      await tester.pump();
      expect(link.connected, isFalse);
      link.hit(30, 80);
      await tester.pump(const Duration(milliseconds: 600));
      expect(wires, hasLength(2));
      expect(firsts, [true, false], reason: 'legt keinen neuen Raid an');
      wires.last.state(life: 960, ack: 1);
      expect(wires.last.sentHits(), [2]);
      expect(link.life, 930);
      link.dispose();
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('ein voller Raid wird nicht noch einmal versucht', (
      tester,
    ) async {
      final link = connect(keep: true);
      wires.last.drop(4003);
      await tester.pump(const Duration(seconds: 30));
      expect(link.problem, RaidProblem.full);
      expect(wires, hasLength(1));
      link.dispose();
    });

    testWidgets('meldet sich nach einem Abbruch wieder bereit', (tester) async {
      final link = connect(keep: true);
      wires.last.state(phase: 'lobby', clock: null, ready: false);
      link.ready(on: true);
      wires.last.drop(1006);
      await tester.pump(const Duration(milliseconds: 600));
      wires.last.state(phase: 'lobby', clock: null, ready: false);
      expect(wires.last.sent.last, {'t': 'ready', 'on': true});

      // Nach dem Kampf soll niemand ungefragt wieder bereit sein.
      wires.last.state(phase: 'won', life: 0, clock: null);
      wires.last.drop(1006);
      await tester.pump(const Duration(milliseconds: 600));
      wires.last.state(phase: 'lobby', clock: null, ready: false);
      expect(wires.last.sent, isEmpty);
      link.dispose();
    });

    test('liest Codes und Einladungslinks', () {
      expect(readRaidCode(' k7rma '), 'K7RMA');
      expect(
        readRaidCode('https://gabandi.github.io/FitRPG/spiel/?raid=K7RMA'),
        'K7RMA',
      );
      expect(readRaidCode('K7RM'), isNull);
      expect(readRaidCode('K7RMO'), isNull, reason: 'O sieht aus wie 0');
      expect(readRaidCode(newRaidCode()), isNotNull);
      expect(newRaidId(), matches(RegExp(r'^[a-z0-9]{24}$')));
    });
  });

  group('Kampf', () {
    late WorldRules rules;
    setUpAll(() async {
      rules = WorldRules(
        await WorldContent.load(
          (f) => File('../content/data/$f').readAsString(),
        ),
      );
    });
    late RaidLink link;
    late FightSession session;
    late List<FightEvent> events;

    void start(double clock) {
      link = connect();
      wires.last.state(clock: clock);
      session = FightSession(
        rules: rules,
        enemy: raidBoss(1000),
        exercise: const Squat(),
        share: .75,
        raid: link,
      );
      events = [];
    }

    void show(double seconds, Pose? Function(double t) pose) {
      for (var i = 0; i < seconds * 30; i++) {
        events.addAll(session.onFrame(PoseFrame(now * 1000, pose(i / 30))));
        now += 1 / 30;
      }
    }

    void stand(double seconds) => show(seconds, (_) => squatPose(standing));
    void squat() {
      show(4, (t) => squatPose(squatBend(t, 4)));
      stand(.3);
    }

    int count<T>() => events.whereType<T>().length;

    test('die Uhr läuft für alle gleich, auch ohne Sicht', () {
      start(-20);
      show(10, (_) => null);
      expect(session.phase, FightPhase.setup);
      expect(session.phaseLeft, closeTo(10, .1));
      show(7, (_) => null);
      expect(session.phase, FightPhase.countdown);
      stand(3.5);
      expect(session.phase, FightPhase.round);
      expect(
        [for (final e in events.whereType<CountdownTick>()) e.seconds],
        [3, 2, 1],
      );
      expect(session.fight.roundSecondsLeft, closeTo(44.5, .1));
      show(20, (_) => null);
      expect(session.paused, isTrue);
      expect(session.fight.roundSecondsLeft, closeTo(24.5, .1));
      stand(25);
      expect(session.phase, FightPhase.rest);
      expect(session.phaseLeft, closeTo(59.5, .1));
      session.fight.life = 5;
      stand(60);
      expect(session.roundNumber, 2);
      stand(105);
      expect(session.roundNumber, 3);
      expect(session.fight.life, greaterThan(0));
      expect(count<RoundStarted>(), 3);
      expect(count<RoundEnded>(), 2);
      stand(46);
      expect(session.counting, isTrue);
      expect(session.phase, FightPhase.rest);
      expect(count<FightEnded>(), 0, reason: 'das sagt nur der Server');
    });

    test('Treffer gehen an den Server, er allein erklärt den Sieg', () {
      start(0);
      stand(1);
      squat();
      expect(count<HeroHit>(), 1);
      final hit = wires.last.sent.single;
      expect(hit['damage'], session.reps.single.damage);
      wires.last.state(life: 5, clock: 6, ack: 1);
      squat();
      expect(session.fight.enemyLife, 1);
      expect(session.phase, FightPhase.round);
      wires.last.state(phase: 'won', life: 0, clock: null, ack: 2);
      expect(session.finishRaid().won, isTrue);
      expect(session.phase, FightPhase.finished);
      expect(session.won, isTrue);
    });

    test('wer später kommt, steigt in der laufenden Runde ein', () {
      start(120);
      stand(.5);
      expect(session.roundNumber, 2);
      expect(session.phase, FightPhase.round);
      expect(session.fight.roundSecondsLeft, closeTo(29.5, .1));
      start(160);
      stand(.5);
      expect(session.phase, FightPhase.rest);
      expect(session.roundNumber, 3);
      start(258);
      stand(.5);
      expect(session.counting, isTrue);
    });
  });

  testWidgets('der Übungsraid spielt einen ganzen Raid durch', (tester) async {
    var t = 0.0;
    final link = RaidLink(
      ({required first}) => PracticeRaid(
        'Andi',
        const ['Mia', 'Ben', 'Lea', 'Tom'],
        now: () => t,
        random: Random(1),
      ),
      now: () => t,
    );
    Future<void> pass(double seconds) async {
      for (var i = 0; i < seconds * 4; i++) {
        t += .25;
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await pass(1);
    expect(link.state!.players, hasLength(5));
    link.ready(on: true);
    await pass(19);
    expect(link.life, 1800, reason: 'vor dem Start schlägt niemand');
    await pass(46);
    final afterRound = link.life;
    expect(afterRound, inInclusiveRange(1200, 1500));
    await pass(50);
    expect(link.life, afterRound, reason: 'Pause');
    await pass(170);
    expect(
      link.state!.phase,
      RaidPhase.lost,
      reason: 'ohne dich reicht es nicht',
    );
    link.again();
    await pass(1);
    expect(link.state!.phase, RaidPhase.lobby);
    expect(link.state!.me!.ready, isFalse);
    link.dispose();
  });
}
