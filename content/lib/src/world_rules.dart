import 'dart:math';

import 'world_content.dart';

/// Rechenregeln des Spiels. Alle Zahlen kommen aus `rules.json`.
class WorldRules {
  WorldRules(this.content);

  final WorldContent content;

  Json _r(String key) => content.rules[key] as Json;
  static double _d(Object? v) => (v! as num).toDouble();

  // --- Schritte -----------------------------------------------------------

  /// Wertung aller echten Schritte eines Kalendertags (Tagesgrenze).
  double effectiveSteps(int realStepsOfDay) {
    final limit = _d(_r('steps')['fullValueUntilPerDay']);
    return min(realStepsOfDay.toDouble(), limit) +
        max(0, realStepsOfDay - limit) * _d(_r('steps')['factorAbove']);
  }

  /// Neue Wegschritte, wenn der Tageswert von [before] auf [after] steigt.
  double effectiveStepsGained(int before, int after) =>
      max(0, effectiveSteps(after) - effectiveSteps(before));

  /// Strecke auf der Karte. Stiefel wirken erst beim Verbrauch der Schritte.
  double distance(double effectiveSteps, Iterable<Item> gear) =>
      effectiveSteps * (1 + effect(gear, 'stepPct') / 100);

  // --- Ausrüstung und Level -----------------------------------------------

  double effect(Iterable<Item> gear, String type) => gear
      .expand((i) => i.effects)
      .where((e) => e['type'] == type)
      .fold(0, (sum, e) => sum + _d(e['value']));

  double equipmentDamagePct(
    Iterable<Item> gear,
    String exercise,
    double grade,
  ) {
    var pct = 0.0;
    for (final e in gear.expand((i) => i.effects)) {
      final applies = switch (e['type']) {
        'damagePct' => e['exercise'] == 'any' || e['exercise'] == exercise,
        'damagePctMinGrade' => grade >= _d(e['minGrade']),
        _ => false,
      };
      if (applies) pct += _d(e['value']);
    }
    return min(pct, _d(_r('damage')['equipmentCapPct']));
  }

  int levelForXp(int xp) =>
      content.levels.lastWhere((l) => (l['totalXp'] as int) <= xp)['level']
          as int;

  double maxLife(int level, Iterable<Item> gear) =>
      _d(_r('player')['baseLife']) +
      _d(content.levels[level - 1]['lifeBonus']) +
      effect(gear, 'lifeFlat');

  // --- Bewertung und Einstiegstest ----------------------------------------

  /// Note 0 bis 100. [rangeOfMotion] und [posture] liegen zwischen 0 und 1.
  /// Ist die Haltung nicht messbar (`null`), zählen nur Umfang und Tempo.
  double grade({
    required double rangeOfMotion,
    required double seconds,
    required double? posture,
  }) {
    final g = _r('grade');
    final w = g['weights'] as Json;
    final zero = _d(g['tempoZeroAtSec']);
    final tempo = ((seconds - zero) / (_d(g['tempoFullAtSec']) - zero)).clamp(
      0.0,
      1.0,
    );
    final (range, speed) = (_d(w['rangeOfMotion']), _d(w['tempo']));
    final measured = range * rangeOfMotion + speed * tempo;
    return posture == null
        ? 100 * measured / (range + speed)
        : 100 * (measured + _d(w['posture']) * posture);
  }

  /// Trefferstufe einer Note, zum Beispiel `perfect`.
  String tier(double grade) => (_r('grade')['tiers'] as List)
      .cast<Json>()
      .firstWhere((t) => grade >= _d(t['min']))['id'] as String;

  double _counted(double sec) => min(sec, _d(_r('damage')['maxCountedSec']));

  /// Einstufung aus dem Test: Anteil der Zeit in kontrollierter Bewegung.
  /// Die Note zählt absichtlich nicht, sonst würde unsauberes Üben belohnt.
  double shareFromTest(Iterable<double> validRepSeconds) {
    final f = _r('fitness');
    final sum = validRepSeconds.fold(0.0, (s, r) => s + _counted(r));
    return (sum / _d(content.fitnessTest['measureSec'])).clamp(
      _d(f['minShare']),
      _d(f['maxShare']),
    );
  }

  /// Gleicht die Ausdauer aus: über 1 für schwächere, unter 1 für stärkere.
  double fitnessFactor(double share) => pow(
        _d(_r('fitness')['referenceShare']) / share,
        _d(_r('fitness')['exponent']),
      ).toDouble();

  /// Neue Einstufung nach einem Rückzug. Schlampige Ausführung senkt sie nicht.
  double shareAfterDefeat(double share, double testedShare, double avgGrade) {
    final f = _r('fitness');
    final a = f['afterDefeat'] as Json;
    if (avgGrade < _d(a['onlyIfAvgGradeAtLeast'])) return share;
    return [
      share * _d(a['shareFactor']),
      testedShare * _d(a['floorOfTestedShare']),
      _d(f['minShare']),
    ].reduce(max);
  }

  double repDamage({
    required double seconds,
    required double grade,
    double fitness = 1,
    double equipmentPct = 0,
    double comboPct = 0,
    bool weakness = false,
  }) =>
      _d(_r('damage')['base']) *
      _counted(seconds) *
      grade /
      100 *
      fitness *
      (1 + equipmentPct / 100) *
      (1 + comboPct / 100) *
      (weakness ? _d(_r('damage')['weaknessFactor']) : 1);

  // --- Beute --------------------------------------------------------------

  /// Gold und höchstens ein Gegenstand nach einem Sieg. [winsWithoutItem]
  /// zählt Siege in Folge ohne Fund, obwohl noch etwas zu finden war.
  ({int gold, List<String> items, int winsWithoutItem}) loot(
    Enemy enemy,
    Random random, {
    required Set<String> owned,
    required int winsWithoutItem,
    Iterable<Item> gear = const [],
    bool heroMode = false,
  }) {
    final base =
        enemy.goldMin + random.nextInt(enemy.goldMax - enemy.goldMin + 1);
    final gold = (base *
            (1 + effect(gear, 'goldPct') / 100) *
            (heroMode ? _d(_r('heroMode')['goldFactor']) : 1))
        .round();
    final first = enemy.firstWinItem;
    final have = {...owned};
    final items = <String>[];
    if (first != null && have.add(first)) items.add(first);

    final open = {
      for (final e in enemy.itemWeights.entries)
        if (!have.contains(e.key)) e.key: e.value,
    };
    if (open.isEmpty) {
      return (gold: gold, items: items, winsWithoutItem: winsWithoutItem);
    }
    final guaranteed =
        winsWithoutItem >= _d(_r('loot')['guaranteedAfterWinsWithoutItem']);
    if (!guaranteed && random.nextInt(100) >= enemy.itemChancePct) {
      return (gold: gold, items: items, winsWithoutItem: winsWithoutItem + 1);
    }
    var roll = random.nextInt(open.values.reduce((a, b) => a + b));
    for (final e in open.entries) {
      if (roll < e.value) {
        items.add(e.key);
        break;
      }
      roll -= e.value;
    }
    return (gold: gold, items: items, winsWithoutItem: 0);
  }
}

enum FightState { running, won, lost }

/// Ein Kampf ohne Oberfläche. Die App ruft [advance] mit der Übungszeit und
/// [rep] bei jeder gültigen Wiederholung auf. Zu flache Wiederholungen meldet
/// [miss]; Bilder mit schlechter Sicht werden gar nicht gemeldet.
class Fight {
  Fight(
    this.rules,
    this.enemy, {
    required this.shares,
    this.gear = const [],
    int level = 1,
    double? enemyLife,
    this.heroMode = false,
  }) {
    maxLife = life = rules.maxLife(level, gear);
    this.enemyLife = enemyLife ?? enemyMaxLife;
    _comboSec = rules.effect(gear, 'comboStartSec');
    _forgive = rules.effect(gear, 'comboForgivePerFight').round();
  }

  final WorldRules rules;
  final Enemy enemy;

  /// Einstufung je Übung, z. B. `{'squat': 0.8, 'pushup': 0.5}`.
  final Map<String, double> shares;
  final List<Item> gear;
  final bool heroMode;

  late final double maxLife;
  late double life;
  late double enemyLife;

  /// Volles Leben des Gegners, im Heldenmodus mehr als in den Daten.
  double get enemyMaxLife =>
      enemy.life * (heroMode ? _d(_r('heroMode')['enemyLifeFactor']) : 1);
  int round = 0;
  double _roundSec = 0;
  double _attackTimer = 0;
  double _lastGoodRep = double.negativeInfinity;
  late double _comboSec;
  late int _forgive;
  double _gradeSum = 0;
  int reps = 0;

  Json _r(String key) => rules.content.rules[key] as Json;
  static double _d(Object? v) => (v! as num).toDouble();

  FightState get state {
    if (enemyLife <= 0) return FightState.won;
    if (life <= 0 || round >= enemy.rounds.length) return FightState.lost;
    return FightState.running;
  }

  double get roundLength =>
      enemy.rounds[round].sec +
      (heroMode ? _d(_r('heroMode')['extraRoundSec']) : 0);
  double get comboPct => min(
        _comboSec * _d(_r('combo')['pctPerControlledSec']),
        _d(_r('combo')['maxPct']),
      );
  double get averageGrade => reps == 0 ? 0 : _gradeSum / reps;

  double get _attackInterval =>
      enemy.attackEverySec *
      (1 + rules.effect(gear, 'enemyAttackDelayPct') / 100);

  double get roundSecondsLeft => roundLength - _roundSec;
  double get secondsToAttack => _attackInterval - _attackTimer;

  /// Eine gute Wiederholung ist frisch genug, um den nächsten Angriff
  /// abzuwehren.
  bool get blocking =>
      _roundSec - _lastGoodRep <= _d(_r('block')['goodRepWithinSec']);

  /// Übungszeit läuft weiter, Pausen zählen nicht mit. Liefert die Angriffe
  /// des Gegners in dieser Zeit.
  List<({double damage, bool blocked})> advance(double seconds) {
    final attacks = <({double damage, bool blocked})>[];
    if (state != FightState.running) return attacks;
    final interval = _attackInterval;
    var left = min(seconds, roundLength - _roundSec);
    while (left > 0) {
      final step = min(left, interval - _attackTimer);
      _roundSec += step;
      _attackTimer += step;
      left -= step;
      if (_attackTimer < interval - 1e-9) continue;
      _attackTimer = 0;
      final blocked = blocking;
      final damage = enemy.attackDamage *
          (1 + rules.effect(gear, 'damageTakenPct') / 100) *
          (blocked ? _d(_r('block')['damageFactor']) : 1);
      life -= damage;
      attacks.add((damage: damage, blocked: blocked));
      if (life <= 0) break;
    }
    return attacks;
  }

  bool get roundTimeUp =>
      round < enemy.rounds.length && _roundSec >= roundLength - 1e-9;

  /// Schaden einer gültigen Wiederholung. Eine angefangene Wiederholung zählt
  /// auch dann noch, wenn die Rundenzeit gerade abgelaufen ist.
  double rep(
    String exercise, {
    required double seconds,
    required double grade,
  }) {
    if (state != FightState.running) return 0;
    final dealt = rules.repDamage(
      seconds: seconds,
      grade: grade,
      fitness: rules.fitnessFactor(shares[exercise]!),
      equipmentPct: rules.equipmentDamagePct(gear, exercise, grade),
      comboPct: comboPct,
      weakness: enemy.rounds[round].weakTo == exercise,
    );
    enemyLife -= dealt;
    reps++;
    _gradeSum += grade;
    if (grade >= _d(_r('combo')['minGrade'])) {
      _comboSec += min(seconds, _d(_r('damage')['maxCountedSec']));
      _lastGoodRep = _roundSec;
    } else {
      miss();
    }
    return dealt;
  }

  /// Zu flache oder unsaubere Wiederholung: Die Kombo halbiert sich.
  void miss() {
    if (_forgive > 0) {
      _forgive--;
      return;
    }
    final c = _r('combo');
    _comboSec = min(_comboSec, _d(c['maxPct']) / _d(c['pctPerControlledSec'])) *
        _d(c['keepOnMistake']);
  }

  void endRound() {
    if (state != FightState.running) return;
    round++;
    _roundSec = 0;
    _lastGoodRep = double.negativeInfinity;
    if (state == FightState.running) {
      life = min(maxLife, life + rules.effect(gear, 'healBetweenRounds'));
    }
  }

  /// Leben des Gegners beim nächsten Versuch nach einem Rückzug.
  double get enemyLifeNextTime => min(
        enemyLife,
        enemyMaxLife * _d(_r('defeat')['maxStartLifePct']) / 100,
      );

  int get xpGained => (enemy.xp *
          (state == FightState.won ? 1 : _d(_r('defeat')['xpFactor'])) *
          (1 + rules.effect(gear, 'xpPct') / 100))
      .round();
}
