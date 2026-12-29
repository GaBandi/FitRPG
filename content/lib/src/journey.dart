import 'dart:math';

import 'world_content.dart';
import 'world_rules.dart';

/// Ein Kampf, der auf den Spieler wartet.
class OpenFight {
  OpenFight(this.key, this.enemy, {this.life, this.hero = false});

  OpenFight.fromJson(Json j)
      : key = j['key'] as String,
        enemy = j['enemy'] as String,
        life = (j['life'] as num?)?.toDouble(),
        hero = j['hero'] as bool? ?? false;

  final String key;
  final String enemy;

  /// Restleben eines schon verwundeten Gegners, sonst `null`.
  double? life;

  /// Der angefangene Kampf läuft im Heldenmodus und bleibt darin.
  bool hero;

  /// Wächter eines Orts. Erst nach seinem Fall geht es zu neuen Orten weiter.
  bool get isGate => key.startsWith('gate:');

  Json toJson() => {'key': key, 'enemy': enemy, 'life': life, 'hero': hero};
}

/// Eine laufende Wanderung. [at] ist die Strecke ab dem Anfang des Wegs, wie
/// er in den Daten steht, egal in welche Richtung es geht.
class Trip {
  Trip(this.route, {required this.forward, required this.at});

  Trip.fromJson(Json j)
      : route = j['route'] as String,
        forward = j['forward'] as bool,
        at = (j['at'] as num).toDouble(),
        repeatMet = j['repeatMet'] as bool;

  final String route;
  bool forward;
  double at;
  bool repeatMet = false;

  Json toJson() =>
      {'route': route, 'forward': forward, 'at': at, 'repeatMet': repeatMet};
}

/// Einstufung einer Übung aus dem Einstiegstest.
class Fitness {
  Fitness(this.tested, this.variant, {double? share}) : share = share ?? tested;

  Fitness.fromJson(Json j)
      : tested = (j['tested'] as num).toDouble(),
        share = (j['share'] as num).toDouble(),
        variant = j['variant'] as String;

  final double tested;
  final String variant;
  double share;

  Json toJson() => {'tested': tested, 'share': share, 'variant': variant};
}

/// Was ein Sieg an Freundschaft gebracht hat.
typedef FriendGain = ({String enemy, int points, int total, bool movedIn});

/// Was ein Kampf oder eine Truhe eingebracht hat. [partnerLevel] ist die neue
/// Stufe des Trainingspartners, falls er gerade aufgestiegen ist.
typedef Reward = ({
  int xp,
  int gold,
  List<String> items,
  int? newLevel,
  FriendGain? friend,
  int? partnerLevel,
});

typedef Destination = ({Json route, String place, int steps, bool locked});

/// Der ganze Fortschritt eines Spielers: Reise, Beute, Ausrüstung, Einstufung.
///
/// Reines Dart. Die App lädt den Stand, ruft eine Methode auf und speichert
/// ihn wieder. Zufall und Datum kommen von außen.
class Journey {
  Journey.start(this.rules, {this.exercises = const {'squat', 'pushup'}})
      : gold = rules.content.startGold,
        place = rules.content.area['start'] as String,
        visited = {rules.content.area['start'] as String} {
    for (final id in rules.content.startItems) {
      _gain(id);
    }
  }

  Journey.fromJson(
    this.rules,
    Json j, {
    this.exercises = const {'squat', 'pushup'},
  })  : xp = j['xp'] as int,
        gold = j['gold'] as int,
        bank = (j['bank'] as num).toDouble(),
        place = j['place'] as String,
        trip = j['trip'] == null ? null : Trip.fromJson(j['trip'] as Json),
        visited = _set(j['visited']),
        cleared = _set(j['cleared']),
        walked = _set(j['walked']),
        met = _set(j['met']),
        owned = _set(j['owned']),
        equipped = (j['equipped'] as Json).cast<String, String>(),
        fights = [
          for (final f in j['fights'] as List) OpenFight.fromJson(f as Json),
        ],
        chests = (j['chests'] as Json).cast<String, String>(),
        fitness = {
          for (final e in (j['fitness'] as Json).entries)
            e.key: Fitness.fromJson(e.value as Json),
        },
        testDay = j['testDay'] as String?,
        safetyHold = j['safetyHold'] as bool,
        quickWins = j['quickWins'] as int,
        winsWithoutItem = j['winsWithoutItem'] as int,
        fightDay = j['fightDay'] as String?,
        fightsToday = j['fightsToday'] as int,
        partnerFights = {
          ...?(j['partnerFights'] as Json?)?.cast<String, int>()
        },
        partner = j['partner'] as String?,
        _counter = j['counter'] as int {
    if (j['friendship'] case final Json saved) {
      friendship = saved.cast<String, int>();
    } else {
      _creditOldWins();
    }
  }

  static Set<String> _set(Object? list) => {...(list! as List).cast<String>()};

  Json toJson() => {
        'xp': xp,
        'gold': gold,
        'bank': bank,
        'place': place,
        'trip': trip?.toJson(),
        'visited': [...visited],
        'cleared': [...cleared],
        'walked': [...walked],
        'met': [...met],
        'owned': [...owned],
        'equipped': equipped,
        'fights': [for (final f in fights) f.toJson()],
        'chests': chests,
        'fitness': {for (final e in fitness.entries) e.key: e.value.toJson()},
        'testDay': testDay,
        'safetyHold': safetyHold,
        'quickWins': quickWins,
        'winsWithoutItem': winsWithoutItem,
        'fightDay': fightDay,
        'fightsToday': fightsToday,
        'friendship': friendship,
        'partnerFights': partnerFights,
        'partner': partner,
        'counter': _counter,
      };

  /// Mehr zufällige Kämpfe sammeln sich auf schon bekannten Wegen nicht an.
  static const _maxRepeatFights = 3;

  final WorldRules rules;
  WorldContent get content => rules.content;

  /// Übungen, die die App erkennt. Was nur anderen Übungen hilft, taucht weder
  /// als Beute noch im Laden auf.
  final Set<String> exercises;

  int xp = 0;
  int gold;

  /// Gewertete Schritte, die noch nicht verbraucht sind. Verfallen nie.
  double bank = 0;

  /// Letzter erreichter Ort, während einer Wanderung ihr Startpunkt.
  String place;
  Trip? trip;
  Set<String> visited;
  Set<String> cleared = {};

  /// Wege, die schon einmal ganz gelaufen wurden.
  Set<String> walked = {};

  /// Feste Ereignisse, die schon eingetreten sind, als `weg#nummer`.
  Set<String> met = {};
  Set<String> owned = {};
  Map<String, String> equipped = {};
  List<OpenFight> fights = [];

  /// Gefundene, noch geschlossene Truhen: Fundstelle zu Truhe.
  Map<String, String> chests = {};
  Map<String, Fitness> fitness = {};
  String? testDay;

  /// Eine Sicherheitsfrage wurde mit Ja beantwortet.
  bool safetyHold = false;
  int quickWins = 0;
  int winsWithoutItem = 0;
  String? fightDay;
  int fightsToday = 0;

  /// Freundschaftspunkte je Gegner. Mit [pointsToMoveIn] zieht er ins Gym ein.
  Map<String, int> friendship = {};

  /// Gemeinsame Kämpfe je Trainingspartner.
  Map<String, int> partnerFights = {};

  /// Der gewählte Trainingspartner. Nur einer ist aktiv.
  String? partner;
  int _counter = 0;

  // --- Nachschlagen -------------------------------------------------------

  List<Json> get places => (content.area['places'] as List).cast<Json>();
  List<Json> get routes => (content.area['routes'] as List).cast<Json>();
  Json placeData(String id) => places.firstWhere((p) => p['id'] == id);
  Json routeData(String id) => routes.firstWhere((r) => r['id'] == id);
  static List<Json> _events(Json route) =>
      (route['events'] as List).cast<Json>();

  int get level => rules.levelForXp(xp);
  List<Item> get gear => [for (final id in equipped.values) content.items[id]!];

  /// Alles, was gerade einen Bonus gibt: Ausrüstung und Trainingspartner.
  List<Item> get boosts => [
        ...gear,
        if (partner case final id?)
          Item.partner(content.enemies[id]!, partnerLevel(id)),
      ];
  double get maxLife => rules.maxLife(level, boosts);

  /// Erfahrung im aktuellen Level und bis zum nächsten, `null` auf dem höchsten.
  ({int have, int need})? get levelProgress {
    if (level >= content.levels.length) return null;
    final from = content.levels[level - 1]['totalXp'] as int;
    final to = content.levels[level]['totalXp'] as int;
    return (have: xp - from, need: to - from);
  }

  // --- Reise --------------------------------------------------------------

  /// Ziel der laufenden Wanderung.
  String? get target {
    final t = trip;
    if (t == null) return null;
    return routeData(t.route)[t.forward ? 'to' : 'from'] as String;
  }

  /// Zurückgelegter Anteil der laufenden Wanderung von 0 bis 1.
  double get tripProgress {
    final t = trip;
    if (t == null) return 0;
    final part = t.at / (routeData(t.route)['steps'] as int);
    return t.forward ? part : 1 - part;
  }

  /// Echte Schritte bis zum Ziel, mit den Stiefeln, die gerade getragen werden.
  int get stepsToTarget {
    final t = trip;
    if (t == null) return 0;
    final steps = routeData(t.route)['steps'] as int;
    return (((t.forward ? steps - t.at : t.at) / _stride) - 1e-6).ceil();
  }

  double get _stride => rules.distance(1, boosts);

  /// Der Wächter dieses Orts steht noch im Weg.
  bool get gateClosed =>
      placeData(place)['gate'] != null && !cleared.contains(place);

  /// Nachbarorte. Während einer Wanderung gibt es keine Auswahl.
  List<Destination> get destinations => [
        if (trip == null)
          for (final r in routes)
            if (r['from'] == place || r['to'] == place)
              _destination(
                r,
                (r['from'] == place ? r['to'] : r['from']) as String,
              ),
      ];

  Destination _destination(Json route, String to) => (
        route: route,
        place: to,
        steps: ((route['steps'] as int) / _stride).ceil(),
        locked: gateClosed && !visited.contains(to),
      );

  void addSteps(double effectiveSteps, Random random) {
    bank += effectiveSteps;
    _walk(random);
  }

  void travelTo(String to, Random random) {
    final d = destinations.where((d) => d.place == to && !d.locked).firstOrNull;
    if (d == null) return;
    final forward = d.route['from'] == place;
    trip = Trip(
      d.route['id'] as String,
      forward: forward,
      at: forward ? 0 : (d.route['steps'] as int).toDouble(),
    );
    _walk(random);
  }

  void turnBack(Random random) {
    final t = trip;
    if (t == null) return;
    t.forward = !t.forward;
    _walk(random);
  }

  void _walk(Random random) {
    final t = trip;
    if (t == null) return;
    final route = routeData(t.route);
    final length = (route['steps'] as int).toDouble();
    final left = t.forward ? length - t.at : t.at;
    final reach = bank * _stride;
    final arrived = reach >= left - 1e-6;
    final before = t.at;
    final go = arrived ? left : reach;
    t.at += t.forward ? go : -go;
    bank = arrived ? max(0, bank - left / _stride) : 0;

    final (low, high) = (min(before, t.at), max(before, t.at));
    bool passed(num pct) =>
        low <= length * pct / 100 && length * pct / 100 <= high;
    for (final (i, e) in _events(route).indexed) {
      final key = '${t.route}#$i';
      if (!passed(e['atPct'] as num) || !met.add(key)) continue;
      switch (e['type']) {
        case 'fight':
          fights.add(OpenFight(key, e['enemy'] as String));
        case 'chest':
          chests[key] = e['chest'] as String;
      }
    }
    if (walked.contains(t.route) && !t.repeatMet && passed(50)) {
      t.repeatMet = true;
      if (fights.where((f) => f.key.startsWith('repeat:')).length <
          _maxRepeatFights) {
        final pool = (route['repeatEnemies'] as List).cast<String>();
        fights.add(
          OpenFight(
            'repeat:${_counter++}',
            pool[random.nextInt(pool.length)],
          ),
        );
      }
    }
    if (arrived) _arrive(target!);
  }

  void _arrive(String to) {
    // Wer umgekehrt ist, hat den Weg nicht ganz geschafft.
    if (to != place) walked.add(trip!.route);
    place = to;
    trip = null;
    if (!visited.add(to)) return;
    final data = placeData(to);
    if (data['gate'] case final String enemy) {
      fights.add(OpenFight('gate:$to', enemy));
    } else {
      _findPlaceChest(to);
    }
  }

  void _findPlaceChest(String id) {
    if (placeData(id)['chest'] case final String chest) {
      chests['place:$id'] = chest;
    }
  }

  // --- Beute, Läden, Ausrüstung -------------------------------------------

  /// Hilft der Gegenstand bei einer Übung, die die App erkennt?
  bool isUseful(Item item) => item.effects.any(works);

  /// Gilt [effect] bei mindestens einer Übung, die die App erkennt?
  bool works(Json effect) =>
      effect['type'] != 'damagePct' ||
      effect['exercise'] == 'any' ||
      exercises.contains(effect['exercise']);

  /// Nimmt einen Gegenstand auf und legt ihn an, wenn der Platz leer ist.
  bool _gain(String id) {
    if (!owned.add(id)) return false;
    final item = content.items[id]!;
    if (!equipped.containsKey(item.slot)) equip(id);
    return true;
  }

  Reward openChest(String key, Random random) {
    final chest = (content.area['chests'] as Json)[chests.remove(key)!] as Json;
    final range = (chest['gold'] as List).cast<int>();
    var found = range[0] + random.nextInt(range[1] - range[0] + 1);
    final items = <String>[];
    if (chest['item'] case final String id) {
      // Schon im Laden gekauft: Dafür liegt der halbe Preis in der Truhe.
      _gain(id) ? items.add(id) : found += content.items[id]!.price ~/ 2;
    }
    return _reward(0, found, items);
  }

  /// Läden, die gerade erreichbar sind. Ein Händler vom Wegrand bleibt an
  /// seinem Weg und an dessen beiden Enden.
  List<String> get shops => {
        if (trip == null)
          if (placeData(place)['shop'] case final String shop) shop,
        for (final r in routes)
          if (trip == null
              ? r['from'] == place || r['to'] == place
              : r['id'] == trip!.route)
            for (final (i, e) in _events(r).indexed)
              if (e['type'] == 'merchant' && met.contains('${r['id']}#$i'))
                e['shop'] as String,
      }.toList();

  List<Item> shopItems(String shop) => [
        for (final id in (content.area['shops'] as Json)[shop] as List)
          if (isUseful(content.items[id]!)) content.items[id]!,
      ];

  bool buy(String id) {
    final price = content.items[id]!.price;
    if (owned.contains(id) || gold < price) return false;
    gold -= price;
    _gain(id);
    return true;
  }

  bool equip(String id) {
    final item = content.items[id]!;
    if (!owned.contains(id) || item.minLevel > level) return false;
    equipped[item.slot] = id;
    return true;
  }

  void unequip(String slot) => equipped.remove(slot);

  // --- Einstufung ---------------------------------------------------------

  Json get _fitnessRules => content.rules['fitness'] as Json;

  /// Übungen, für die es noch keine Einstufung gibt.
  List<String> get untested => [
        for (final e in exercises)
          if (!fitness.containsKey(e)) e
      ];

  double share(String exercise) =>
      fitness[exercise]?.share ??
      (_fitnessRules['defaultShareIfSkipped'] as num).toDouble();

  /// Varianten einer Übung, von leicht nach schwer.
  List<String> variants(String exercise) {
    final e = (content.exercises['exercises'] as List)
        .cast<Json>()
        .firstWhere((e) => e['id'] == exercise);
    return [
      for (final v in (e['variants'] as List).cast<Json>()) v['id'] as String,
    ];
  }

  void setFitness(Map<String, Fitness> results, String day) {
    fitness.addAll(results);
    testDay = day;
    safetyHold = false;
    quickWins = 0;
  }

  /// Ohne Test weiter: mittlere Einstufung, sicherste Annahme zur Variante.
  void skipTest() {
    for (final e in untested) {
      fitness[e] = Fitness(share(e), variants(e).last);
    }
  }

  /// Nach einem Ja bei den Sicherheitsfragen: leichteste Einstufung.
  void holdForSafety(String day) {
    final rule = content.fitnessTest['ifAnyYes'] as Json;
    setFitness({
      for (final e in exercises)
        e: Fitness(
          (rule['share'] as num).toDouble(),
          (rule['variants'] as Json)[e] as String,
        ),
    }, day);
    safetyHold = true;
  }

  /// Wer mehrmals schnell gewinnt, darf sich neu einstufen lassen.
  bool offerRetest(String today) {
    final rule = _fitnessRules['retest'] as Json;
    if (quickWins < (rule['offerAfterWinsWithinTwoRounds'] as int)) {
      return false;
    }
    final last = testDay;
    return last == null ||
        DateTime.parse('${today}T00Z')
                .difference(DateTime.parse('${last}T00Z'))
                .inDays >=
            (rule['minDaysBetween'] as int);
  }

  // --- Gym und Trainingspartner -------------------------------------------

  Json get _friendRules => content.rules['friendship'] as Json;

  int get pointsToMoveIn => _friendRules['movesInAt'] as int;

  int friendPoints(String enemy) => friendship[enemy] ?? 0;

  bool isFriend(String enemy) => friendPoints(enemy) >= pointsToMoveIn;

  /// Alle Monster, die im Gym wohnen.
  List<Enemy> get friends => [
        for (final e in content.enemies.values)
          if (isFriend(e.id)) e,
      ];

  /// Dieses Monster ist schon einmal aufgetaucht.
  bool hasMet(String enemy) =>
      friendPoints(enemy) > 0 || fights.any((f) => f.enemy == enemy);

  List<int> get _levelSteps =>
      ((content.rules['partner'] as Json)['levelAtFights'] as List).cast<int>();

  int partnerLevel(String enemy) {
    final fought = partnerFights[enemy] ?? 0;
    return _levelSteps.where((n) => n <= fought).length;
  }

  /// Gemeinsame Kämpfe bis zur nächsten Stufe, `null` auf der höchsten.
  int? fightsToNextPartnerLevel(String enemy) {
    final fought = partnerFights[enemy] ?? 0;
    final next = _levelSteps.where((n) => n > fought).firstOrNull;
    return next == null ? null : next - fought;
  }

  /// Wählt einen Freund aus dem Gym als Trainingspartner, `null` für keinen.
  bool choosePartner(String? enemy) {
    if (enemy != null && !isFriend(enemy)) return false;
    partner = enemy;
    return true;
  }

  FriendGain? _befriend(Enemy enemy, double averageGrade) {
    if (!enemy.canBefriend || isFriend(enemy.id)) return null;
    // Gerundet, wie die Note auch angezeigt wird.
    final clean =
        averageGrade.round() >= (_friendRules['cleanGradeAtLeast'] as num);
    final points = _friendRules[clean ? 'perCleanWin' : 'perWin'] as int;
    final total = min(pointsToMoveIn, friendPoints(enemy.id) + points);
    friendship[enemy.id] = total;
    final movedIn = isFriend(enemy.id);
    // Der erste Freund kommt gleich mit.
    if (movedIn) partner ??= enemy.id;
    return (enemy: enemy.id, points: points, total: total, movedIn: movedIn);
  }

  /// Spielstände von vor dem Gym: Jeder gewonnene feste Kampf zählt nachträglich
  /// einen Punkt. Noten und zufällige Kämpfe wurden damals nicht gespeichert.
  void _creditOldWins() {
    final beaten = [
      for (final r in routes)
        for (final (i, e) in _events(r).indexed)
          if (e['type'] == 'fight' &&
              met.contains('${r['id']}#$i') &&
              !fights.any((f) => f.key == '${r['id']}#$i'))
            e['enemy'] as String,
      for (final id in cleared) placeData(id)['gate'] as String,
    ];
    for (final id in beaten) {
      if (content.enemies[id]!.canBefriend) {
        friendship[id] = min(
          pointsToMoveIn,
          friendPoints(id) + (_friendRules['perWin'] as int),
        );
      }
    }
  }

  // --- Kämpfe -------------------------------------------------------------

  int fightsLeft(String today) =>
      (content.rules['fightsPerDay'] as int) -
      (fightDay == today ? fightsToday : 0);

  bool heroModeUnlocked(String exercise) =>
      share(exercise) >=
      ((content.rules['heroMode'] as Json)['unlockShareAtLeast'] as num);

  /// Verbucht einen beendeten Kampf und liefert die Beute.
  Reward finishFight(
    String key,
    Fight fight, {
    required String exercise,
    required String today,
    required Random random,
  }) {
    final open = fights.firstWhere((f) => f.key == key);
    fightsToday = fightDay == today ? fightsToday + 1 : 1;
    fightDay = today;

    if (fight.state != FightState.won) {
      open
        ..life = fight.enemyLifeNextTime
        ..hero = fight.heroMode;
      // Ein sofortiger Rückzug bringt nichts und stellt auch nichts um.
      if (fight.round == 0 && fight.life > 0) {
        return _reward(0, 0, const []);
      }
      if (fitness[exercise] case final f?) {
        f.share = rules.shareAfterDefeat(f.share, f.tested, fight.averageGrade);
      }
      quickWins = 0;
      return _reward(
        fight.xpGained,
        0,
        const [],
        partnerLevel: _trainWithPartner(),
      );
    }

    fights.remove(open);
    if (fight.round < 2) quickWins++;
    final loot = rules.loot(
      fight.enemy,
      random,
      owned: {
        ...owned,
        for (final i in content.items.values)
          if (!isUseful(i)) i.id,
      },
      winsWithoutItem: winsWithoutItem,
      gear: boosts,
      heroMode: fight.heroMode,
    );
    winsWithoutItem = loot.winsWithoutItem;
    if (open.isGate) {
      final id = key.substring('gate:'.length);
      cleared.add(id);
      _findPlaceChest(id);
    }
    // Erst zählt der Partner dieses Kampfs, dann zieht vielleicht jemand ein.
    final partnerLevel = _trainWithPartner();
    return _reward(
      fight.xpGained,
      loot.gold,
      loot.items,
      friend: _befriend(fight.enemy, fight.averageGrade),
      partnerLevel: partnerLevel,
    );
  }

  /// Zählt einen gemeinsamen Kampf und liefert die neue Stufe nach Aufstieg.
  int? _trainWithPartner() {
    final id = partner;
    if (id == null) return null;
    final before = partnerLevel(id);
    partnerFights[id] = (partnerFights[id] ?? 0) + 1;
    final now = partnerLevel(id);
    return now > before ? now : null;
  }

  Reward _reward(
    int gainedXp,
    int gainedGold,
    List<String> items, {
    FriendGain? friend,
    int? partnerLevel,
  }) {
    final before = level;
    xp += gainedXp;
    gold += gainedGold;
    items.forEach(_gain);
    return (
      xp: gainedXp,
      gold: gainedGold,
      items: items,
      newLevel: level > before ? level : null,
      friend: friend,
      partnerLevel: partnerLevel,
    );
  }
}
