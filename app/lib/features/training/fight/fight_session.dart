import 'dart:math';

import 'package:fitness_world/fitness_world.dart';

import '../motion/exercise.dart';
import '../motion/pose.dart';
import '../motion/rep_tracker.dart';

enum FightPhase { setup, countdown, round, rest, finished }

/// Eine gewertete Wiederholung.
class ScoredRep {
  const ScoredRep({
    required this.round,
    required this.seconds,
    required this.grade,
    required this.tier,
    required this.damage,
    this.hint,
    this.bounced = false,
    this.nextBrisk,
  });

  final int round;
  final double seconds;
  final int grade;

  /// Kennung der Trefferstufe, zum Beispiel `perfect`.
  final String tier;
  final double damage;

  /// Der eine Hinweis, der am meisten Punkte bringt.
  final String? hint;

  /// An der Regel der Bossphase abgeprallt.
  final bool bounced;

  /// Verlangtes Tempo der nächsten Wiederholung, sonst `null`.
  final bool? nextBrisk;
}

sealed class FightEvent {
  const FightEvent();
}

/// Noch [seconds] ganze Sekunden bis zur Runde.
class CountdownTick extends FightEvent {
  const CountdownTick(this.seconds);
  final int seconds;
}

class RoundStarted extends FightEvent {
  const RoundStarted(this.number, this.exercise, {this.rule});
  final int number;
  final Exercise exercise;

  /// Regel der Bossphase in Worten.
  final String? rule;
}

class RoundAlmostOver extends FightEvent {
  const RoundAlmostOver(this.seconds);
  final int seconds;
}

class RoundEnded extends FightEvent {
  const RoundEnded(this.restSeconds, {this.phaseBroken = false, this.next});
  final int restSeconds;

  /// Die Bossphase wurde vor Ablauf der Zeit geschafft.
  final bool phaseBroken;

  /// Neue Übung der nächsten Runde, `null` ohne Wechsel.
  final Exercise? next;
}

/// Volle Tiefe erreicht, ab hier geht es wieder zurück.
class DepthReached extends FightEvent {
  const DepthReached();
}

class HeroHit extends FightEvent {
  const HeroHit(this.rep);
  final ScoredRep rep;
}

class HeroMissed extends FightEvent {
  const HeroMissed(this.exercise);
  final Exercise exercise;
}

class EnemyAttacked extends FightEvent {
  const EnemyAttacked({
    required this.damage,
    required this.blocked,
    this.reflected = 0,
  });
  final double damage;
  final bool blocked;

  /// Schaden, den die Abwehr zurückgibt.
  final double reflected;
}

class SightLost extends FightEvent {
  const SightLost();
}

class SightBack extends FightEvent {
  const SightBack();
}

class FightEnded extends FightEvent {
  const FightEnded({required this.won});
  final bool won;
}

/// Führt einen Kampf vom Aufstellen bis zum Ergebnis.
///
/// Verbindet die Zählung ([RepTracker]) mit den Kampfregeln ([Fight]). Die Zeit
/// kommt nur aus den Kamerabildern: Ohne gute Sicht steht der Kampf still.
class FightSession {
  FightSession({
    required this.rules,
    required this.enemy,
    required Exercise exercise,
    required double share,
    this.switchTo,
    int weakened = 0,
    List<Item> gear = const [],
    int level = 1,
    double? enemyLife,
    bool heroMode = false,
    bool eased = false,
  }) : _first = exercise,
       tracker = RepTracker(exercise),
       fight = Fight(
         rules,
         enemy,
         shares: {
           exercise.id: share,
           if (switchTo case final s?) s.exercise.id: s.share,
         },
         weakened: weakened,
         tempoSwitch: switchTo == null,
         gear: gear,
         level: level,
         enemyLife: enemyLife,
         heroMode: heroMode,
         eased: eased,
       ) {
    enemyStartLife = fight.enemyLife;
  }

  /// So lange muss der Körper vor dem Start ruhig im Bild sein.
  static const _steadySec = 1.0;
  static const _countdownSec = 3.0;
  static const _warnSec = 10;

  /// Wie lange eine angefangene Wiederholung die Runde überziehen darf.
  static const _overtimeSec = 8.0;

  /// Längere Lücken zwischen zwei Bildern zählen nicht als Übungszeit.
  static const _maxStepSec = 0.25;

  final WorldRules rules;
  final Enemy enemy;
  final Exercise _first;

  /// Die andere Übung für die Wechselphase eines Bosses oder für jede zweite
  /// Runde gegen eine Wachablösung.
  final ({Exercise exercise, double share})? switchTo;
  RepTracker tracker;
  final Fight fight;
  late final double enemyStartLife;

  FightPhase phase = FightPhase.setup;
  final List<ScoredRep> reps = [];
  int misses = 0;
  double bestComboPct = 0;

  /// Restzeit von Countdown oder Pause zwischen den Runden.
  double phaseLeft = 0;

  /// Beginn der laufenden Wiederholung, daran hängt die Zielkurve.
  double? repStartMs;

  double? _lastMs;
  double _steady = 0, _overtime = 0;
  bool _sighted = false, _deep = false, _warned = false;

  /// Der Kampf steht, weil die Kamera den Körper nicht gut genug sieht.
  bool get paused => phase == FightPhase.round && !_sighted;

  /// Übung der laufenden Runde, in der Pause schon die der nächsten.
  Exercise get exercise => tracker.exercise;

  Exercise _exerciseFor(int round) => switch (switchTo) {
    final other?
        when fight.phaseAt(round)?.type == 'switch' ||
            enemy.quirk?.type == 'guard' && round.isOdd =>
      other.exercise,
    _ => _first,
  };

  /// Gerade kam eine neue Übung dran, das Handy muss vielleicht umziehen.
  bool switched = false;

  /// Die letzte Bossphase wurde vor Ablauf der Zeit geschafft.
  bool phaseBroken = false;

  /// Macken mit einer eigenen Regel für den Schaden.
  bool get _quirkRules => const {'stone', 'guard'}.contains(enemy.quirk?.type);

  String? phaseName(int round) => switch (fight.phaseAt(round)) {
    final p? =>
      ((rules.content.texts['phases'] as Json)[p.type] as Json)['name']
          as String,
    null when _quirkRules => rules.content.quirkText(enemy, 'name'),
    null => null,
  };

  /// Regel der Bossphase oder der Macke in dieser Runde.
  String? phaseRule(int round) => switch (fight.phaseAt(round)) {
    final p? => rules.content.phaseText(
      p,
      weakened: fight.isWeakened(round),
      tempo: switchTo == null,
    ),
    null when _quirkRules => rules.content.quirkText(
      enemy,
      'text',
      eased: fight.eased,
    ),
    null => null,
  };

  /// Die Regel so kurz, dass man sie beim Üben lesen kann.
  String? get phaseCall {
    final p = fight.phase;
    if (p == null) return _quirkCall;
    final weak = fight.isWeakened(fight.round);
    return switch (p.type) {
      'armor' => 'Panzer: ab ${_sec(p.slowSec(weak))} s',
      'switch' => switch (fight.wantsBrisk) {
        null => 'Wechsel: ${exercise.plural}',
        true => 'Jetzt zügig: unter ${_sec(p.briskSec)} s',
        false => 'Jetzt langsam: ab ${_sec(p.slowSec(weak))} s',
      },
      _ => 'Endspurt: Serie ${fight.streak}',
    };
  }

  String? get _quirkCall {
    final q = enemy.quirk;
    return switch (q?.type) {
      'stone' => 'Steinhaut: ab ${_sec(q!.slowSec(fight.eased))} s',
      'guard' when fight.repeats(exercise.id) =>
        'Kennt er schon: nur ${(q!.repeatFactor(fight.eased) * 100).round()} %',
      _ => null,
    };
  }

  static String _sec(double v) => WorldContent.decimal(v);

  int get roundNumber => min(fight.round + 1, enemy.rounds.length);
  bool get won => fight.state == FightState.won;

  /// Schaden durch Abwehr, den manche Sets austeilen.
  double _reflected = 0;
  double get damageDealt => reps.fold(_reflected, (sum, r) => sum + r.damage);

  List<FightEvent> onFrame(PoseFrame frame) {
    final events = <FightEvent>[];
    final dt = _lastMs == null
        ? 0.0
        : ((frame.ms - _lastMs!) / 1000).clamp(0.0, _maxStepSec);
    _lastMs = frame.ms;
    final tracked = tracker.update(frame);

    switch (phase) {
      case FightPhase.setup:
        _steady = tracker.visible ? _steady + dt : 0;
        if (_steady >= _steadySec) {
          phase = FightPhase.countdown;
          phaseLeft = _countdownSec;
          events.add(CountdownTick(_countdownSec.round()));
        }
      case FightPhase.countdown:
        if (tracker.state == TrackerState.searching) {
          phase = FightPhase.setup;
          _steady = 0;
        } else {
          _countDown(dt, events);
        }
      case FightPhase.round:
        _playRound(dt, tracked, events);
      case FightPhase.rest:
        _countDown(dt, events);
      case FightPhase.finished:
        break;
    }
    return events;
  }

  /// Verkürzt die Pause auf den Countdown.
  void skipRest() {
    if (phase == FightPhase.rest) phaseLeft = min(phaseLeft, _countdownSec);
  }

  /// Rückzug: beendet den Kampf sofort.
  void retreat() => phase = FightPhase.finished;

  void _countDown(double dt, List<FightEvent> events) {
    final before = phaseLeft.ceil();
    phaseLeft -= dt;
    if (phaseLeft <= 0) {
      _startRound(events);
    } else if (phaseLeft.ceil() < before && phaseLeft <= _countdownSec) {
      events.add(CountdownTick(phaseLeft.ceil()));
    }
  }

  void _startRound(List<FightEvent> events) {
    phase = FightPhase.round;
    phaseLeft = _overtime = 0;
    _warned = false;
    _sighted = tracker.state != TrackerState.searching;
    repStartMs = null;
    switched = false;
    events.add(
      RoundStarted(
        roundNumber,
        exercise,
        // Die Macke ändert sich nicht, einmal ansagen reicht.
        rule: fight.phase != null || fight.round == 0
            ? phaseRule(fight.round)
            : null,
      ),
    );
    if (!_sighted) events.add(const SightLost());
  }

  void _playRound(
    double dt,
    List<TrackerEvent> tracked,
    List<FightEvent> events,
  ) {
    for (final event in tracked) {
      switch (event) {
        case TrackerReady():
          break;
        case RepStarted(:final ms):
          repStartMs = ms;
          _deep = false;
        case RepCompleted(:final rep):
          repStartMs = null;
          _score(rep, events);
        case RepTooShallow():
          repStartMs = null;
          misses++;
          fight.miss();
          events.add(HeroMissed(exercise));
        case TrackerLost():
          repStartMs = null;
      }
    }

    final sighted = tracker.state != TrackerState.searching;
    if (sighted != _sighted) {
      _sighted = sighted;
      events.add(sighted ? const SightBack() : const SightLost());
    }
    if (tracker.state == TrackerState.moving) {
      if (!_deep && tracker.p >= 1) {
        _deep = true;
        events.add(const DepthReached());
      }
    } else {
      repStartMs = null;
    }

    if (tracker.visible) {
      for (final a in fight.advance(dt)) {
        _reflected += a.reflected;
        events.add(
          EnemyAttacked(
            damage: a.damage,
            blocked: a.blocked,
            reflected: a.reflected,
          ),
        );
      }
    }
    if (fight.state == FightState.running) {
      final broken = fight.phaseBroken;
      if (!broken && !_warned && fight.roundSecondsLeft <= _warnSec) {
        _warned = true;
        events.add(const RoundAlmostOver(_warnSec));
      }
      if (!broken && !fight.roundTimeUp) return;
      // Eine angefangene Wiederholung darf noch fertig werden.
      _overtime += dt;
      if (!broken &&
          tracker.state == TrackerState.moving &&
          _overtime < _overtimeSec) {
        return;
      }
      final rest = enemy.rounds[fight.round].restAfterSec;
      fight.endRound();
      if (fight.state == FightState.running) {
        phase = FightPhase.rest;
        phaseLeft = rest.toDouble();
        phaseBroken = broken;
        final next = _exerciseFor(fight.round);
        switched = next.id != exercise.id;
        if (switched) tracker = RepTracker(next);
        events.add(
          RoundEnded(rest, phaseBroken: broken, next: switched ? next : null),
        );
        return;
      }
    }
    phase = FightPhase.finished;
    events.add(FightEnded(won: won));
  }

  void _score(RepMeasurement rep, List<FightEvent> events) {
    final seconds = rep.seconds;
    final range = rep.depth.clamp(0.0, 1.0);
    final posture = rep.posture;
    final grade = rules
        .grade(rangeOfMotion: range, seconds: seconds, posture: posture?.score)
        .round();
    final brisk = fight.wantsBrisk;
    final dealt = fight.rep(
      exercise.id,
      seconds: seconds,
      grade: grade.toDouble(),
    );
    bestComboPct = max(bestComboPct, fight.comboPct);
    final scored = ScoredRep(
      round: roundNumber,
      seconds: seconds,
      grade: grade,
      tier: rules.tier(grade.toDouble()),
      damage: dealt,
      hint: fight.bounced
          ? (brisk == true ? 'Diese sollte zügig sein' : 'Langsamer!')
          : brisk == true
          ? null
          : _hint(range, seconds, posture),
      bounced: fight.bounced,
      nextBrisk: fight.wantsBrisk,
    );
    reps.add(scored);
    events.add(HeroHit(scored));
  }

  String? _hint(double range, double seconds, Posture? posture) {
    // Verlorene Punkte je Teil gegenüber einer perfekten Wiederholung.
    double lost({double range = 1, double seconds = 60, double posture = 1}) =>
        100 -
        rules.grade(rangeOfMotion: range, seconds: seconds, posture: posture);
    final parts = [
      (lost(range: range), exercise.furtherHint),
      (lost(seconds: seconds), 'Langsamer und kontrollierter'),
      if (posture != null) (lost(posture: posture.score), posture.hint),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return parts.first.$1 > 4 ? parts.first.$2 : null;
  }
}

/// Was beim Aufstellen oder in der Pause gerade zu tun ist.
String sightHint(Exercise exercise, SightProblem? problem, Pose? pose) {
  switch (problem) {
    case SightProblem.nobody:
      return exercise.setupHint;
    case SightProblem.position:
      return exercise.startHint;
    case SightProblem.unclear:
      return pose != null &&
              exercise.needed.any((i) => !pose.image[i].within(exercise.edge))
          ? exercise.unclearHint
          : 'Ich sehe dich nicht gut. Mach mehr Licht oder dreh dich etwas.';
    case null:
      return 'Gut so, bleib so.';
  }
}
