import 'dart:convert';

typedef Json = Map<String, dynamic>;

/// Spielinhalte aus `data/`. Reines Dart, damit alles ohne Gerät
/// testbar bleibt. Alle Namen und Texte stehen getrennt in `texts_de.json`.
class WorldContent {
  WorldContent._(
    this.rules,
    this.enemies,
    this.items,
    this.levels,
    this.area,
    this.exercises,
    this.fitnessTest,
    this.texts,
    this.startItems,
    this.startGold,
    this.sets,
    this.stages,
  );

  /// Dateien, die geladen werden müssen, relativ zu `data/`.
  static const files = [
    'rules.json',
    'enemies.json',
    'items.json',
    'levels.json',
    'area_eschental.json',
    'story_eschental.json',
    'exercises.json',
    'fitness_test.json',
    'texts_de.json',
  ];

  /// [read] liefert den Inhalt einer Datei, in der App zum Beispiel
  /// `(f) => rootBundle.loadString('packages/fitness_world/data/$f')`.
  static Future<WorldContent> load(Future<String> Function(String) read) async {
    final d = <String, Json>{};
    for (final f in files) {
      final json = jsonDecode(await read(f)) as Json;
      if (json['schemaVersion'] != 1) {
        throw FormatException('Unbekannte schemaVersion in $f');
      }
      d[f] = json;
    }
    return WorldContent._(
      d['rules.json']!,
      {
        for (final e in (d['enemies.json']!['enemies'] as List).cast<Json>())
          e['id'] as String: Enemy(e),
      },
      {
        for (final i in (d['items.json']!['items'] as List).cast<Json>())
          i['id'] as String: Item(i),
      },
      (d['levels.json']!['levels'] as List).cast<Json>(),
      d['area_eschental.json']!,
      d['exercises.json']!,
      d['fitness_test.json']!,
      d['texts_de.json']!,
      (d['levels.json']!['startItems'] as List).cast<String>(),
      d['levels.json']!['startGold'] as int,
      [
        for (final s in (d['items.json']!['sets'] as List).cast<Json>())
          GearSet(s),
      ],
      [
        for (final s
            in (d['story_eschental.json']!['stages'] as List).cast<Json>())
          Stage(s),
      ],
    );
  }

  final Json rules;
  final Map<String, Enemy> enemies;
  final Map<String, Item> items;
  final List<Json> levels;
  final Json area;
  final Json exercises;
  final Json fitnessTest;
  final Json texts;
  final List<String> startItems;
  final int startGold;
  final List<GearSet> sets;

  /// Etappen der Geschichte in ihrer Reihenfolge.
  final List<Stage> stages;

  /// Name eines Orts, Gegners oder Gegenstands, z. B. `name('enemies', id)`.
  String name(String group, String id) =>
      ((texts[group] as Json)[id] as Json)['name'] as String;

  /// Beschreibung zu [name].
  String text(String group, String id) =>
      ((texts[group] as Json)[id] as Json)['text'] as String;

  /// Einfacher Text ohne Beschreibung, z. B. `label('slots', 'weapon')`.
  String label(String group, String id) => (texts[group] as Json)[id] as String;

  /// Regel einer Bossphase in Worten. [tempo] heißt: Es wird nur eine Übung
  /// gemacht, statt der Übung wechselt das Tempo.
  String phaseText(
    BossPhase phase, {
    required bool weakened,
    required bool tempo,
  }) {
    final texts = (this.texts['phases'] as Json)[phase.type] as Json;
    final rule = (tempo ? texts['tempo'] : null) ?? texts['text'];
    return phase.fill(
      weakened ? '$rule ${texts['weak']}' : rule as String,
      weakened: weakened,
    );
  }

  /// Text zur Macke eines Gegners: `name`, `text` oder `tip`.
  String quirkText(Enemy enemy, String key, {bool eased = false}) {
    final quirk = enemy.quirk!;
    String pct(double v) => '${(v * 100).round()}';
    return (((texts['quirks'] as Json)[quirk.type] as Json)[key] as String)
        .replaceAll('{everySec}', decimal(enemy.attackEverySec))
        .replaceAll('{damage}', decimal(enemy.attackDamage))
        .replaceAll('{slowSec}', decimal(quirk.slowSec(eased)))
        .replaceAll('{bouncePct}', pct(quirk.bounceFactor))
        .replaceAll('{repeatPct}', pct(quirk.repeatFactor(eased)));
  }

  /// Zahl in deutscher Schreibweise, ohne unnötige Nachkommastelle.
  static String decimal(num v) =>
      v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1).replaceAll('.', ',');

  /// Womit [enemy] als Trainingspartner anfeuert.
  String cheer(String enemy) =>
      ((texts['enemies'] as Json)[enemy] as Json)['cheer'] as String;

  /// Wirkung eines Gegenstands in Worten.
  String effectText(Json effect) {
    final suffix =
        effect['type'] == 'damagePct' ? '.${effect['exercise']}' : '';
    return label('effects', '${effect['type']}$suffix')
        .replaceAll('{value}', '${effect['value']}'.replaceAll('-', '−'))
        .replaceAll('{minGrade}', '${effect['minGrade']}')
        .replaceAll('{every}', '${effect['every']}')
        .replaceAll('{minSec}', decimal(effect['minSec'] as num? ?? 0));
  }
}

class Enemy {
  Enemy(Json j)
      : id = j['id'] as String,
        level = j['level'] as int,
        life = (j['life'] as num).toDouble(),
        rounds = [
          for (final r in (j['rounds'] as List).cast<Json>())
            (
              sec: r['sec'] as int,
              restAfterSec: r['restAfterSec'] as int,
              weakTo: r['weakTo'] as String,
            ),
        ],
        attackEverySec = ((j['attack'] as Json)['everySec'] as num).toDouble(),
        attackDamage = ((j['attack'] as Json)['damage'] as num).toDouble(),
        xp = j['xp'] as int,
        goldMin = (j['gold'] as List)[0] as int,
        goldMax = (j['gold'] as List)[1] as int,
        itemChancePct = j['itemChancePct'] as int,
        itemWeights = (j['itemWeights'] as Json).cast<String, int>(),
        boss = j['boss'] as bool? ?? false,
        phases = [
          for (final p in (j['phases'] as List? ?? const []).cast<Json>())
            BossPhase(p),
        ],
        firstWinItem = j['firstWinItem'] as String?,
        quirk = j['quirk'] == null ? null : Quirk(j['quirk'] as Json),
        _partner = j['partner'] as Json?;

  final String id;
  final int level;
  final double life;
  final List<({int sec, int restAfterSec, String weakTo})> rounds;
  final double attackEverySec;
  final double attackDamage;
  final int xp;
  final int goldMin;
  final int goldMax;
  final int itemChancePct;
  final Map<String, int> itemWeights;
  final bool boss;

  /// Eine Phase je Runde, leer bei normalen Gegnern.
  final List<BossPhase> phases;
  final String? firstWinItem;

  /// Macke, die den Kampf verändert, `null` ohne Besonderheit.
  final Quirk? quirk;
  final Json? _partner;

  /// Zieht dieser Gegner nach genug Siegen ins Gym ein?
  bool get canBefriend => _partner != null;

  /// Bonus als Trainingspartner auf Stufe 1, 2, …, im Format der Ausrüstung.
  Json partnerEffect(int level) => {
        ..._partner!,
        'value': (_partner['values'] as List)[level - 1],
      };
}

/// Die Macke eines Gegners. `stone` und `guard` haben eigene Regeln, `frenzy`
/// und `heavy` beschreiben nur seine Angriffswerte.
class Quirk {
  const Quirk(this._data);

  final Json _data;

  String get type => _data['type'] as String;

  double _d(String key) => (_data[key] as num? ?? 0).toDouble();

  /// Darunter prallt eine Wiederholung an der Steinhaut ab. [eased] gilt nach
  /// mehreren Niederlagen auf Wunsch.
  double slowSec(bool eased) => _d(eased ? 'easedSlowSec' : 'slowSec');
  double get bounceFactor => _d('bounceFactor');

  /// Was von einer Übung übrig bleibt, die schon in der letzten Runde dran war.
  double repeatFactor(bool eased) =>
      _d(eased ? 'easedRepeatFactor' : 'repeatFactor');

  bool get canEase =>
      _data.containsKey('easedSlowSec') ||
      _data.containsKey('easedRepeatFactor');
}

/// Teile, die zusammen getragen mehr können.
class GearSet {
  GearSet(Json j)
      : id = j['id'] as String,
        bonuses = [
          for (final b in (j['bonuses'] as List).cast<Json>())
            (
              pieces: b['pieces'] as int,
              effects: (b['effects'] as List).cast<Json>(),
            ),
        ];

  final String id;
  final List<({int pieces, List<Json> effects})> bonuses;
}

/// Eine Etappe der Geschichte. Geschafft ist sie, wenn einer ihrer Orte
/// erreicht und sein Wächter besiegt ist.
class Stage {
  Stage(Json j)
      : id = j['id'] as String,
        places = (j['places'] as List).cast<String>(),
        enemies = (j['enemies'] as List).cast<String>(),
        chests = (j['chests'] as List).cast<String>(),
        elite = j['elite'] as bool? ?? false,
        boss = j['boss'] as bool? ?? false;

  final String id;
  final List<String> places;
  final List<String> enemies;
  final List<String> chests;
  final bool elite;
  final bool boss;
}

/// Eine Phase eines Bosses mit ihrer Sonderregel.
class BossPhase {
  const BossPhase(this._data);

  final Json _data;

  /// `armor`, `switch` oder `finale`.
  String get type => _data['type'] as String;

  double _d(String key) => (_data[key] as num).toDouble();

  double _weakOr(String weakKey, String key, bool weakened) =>
      _d(weakened && _data.containsKey(weakKey) ? weakKey : key);

  /// Ab dieser Dauer gilt eine Wiederholung als langsam.
  double slowSec(bool weakened) => _weakOr('weakSlowSec', 'slowSec', weakened);

  /// Unter dieser Dauer gilt eine Wiederholung als zügig.
  double get briskSec => _d('briskSec');
  double get briskFactor => _d('briskFactor');
  double get wrongFactor => _d('wrongFactor');
  double get bounceFactor => _d('bounceFactor');

  double streakPct(bool weakened) =>
      _weakOr('weakStreakPct', 'streakPct', weakened);
  double get maxPct => _d('maxPct');

  /// Zusätzlicher Schaden, wenn ein Hinweis die Phase abschwächt.
  double get weakHitPct => (_data['weakHitPct'] as num? ?? 0).toDouble();

  /// Was von seinen Angriffen übrig bleibt.
  double attackFactor(bool weakened) =>
      weakened && _data.containsKey('weakDamageFactor')
          ? _d('weakDamageFactor')
          : 1;

  /// Setzt die Zahlen dieser Phase in einen Text ein.
  String fill(String text, {required bool weakened}) {
    String n(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
    var out = text.replaceAll('{hitPct}', n(weakHitPct));
    if (_data.containsKey('slowSec')) {
      out = out.replaceAll('{slowSec}', n(slowSec(weakened)));
    }
    if (_data.containsKey('briskSec')) {
      out = out.replaceAll('{briskSec}', n(briskSec));
    }
    if (_data.containsKey('streakPct')) {
      out = out
          .replaceAll('{streakPct}', n(streakPct(weakened)))
          .replaceAll('{maxPct}', n(maxPct));
    }
    return out;
  }
}

class Item {
  Item(Json j)
      : id = j['id'] as String,
        slot = j['slot'] as String,
        rarity = j['rarity'] as String,
        minLevel = j['minLevel'] as int,
        price = j['price'] as int,
        set = j['set'] as String?,
        effects = (j['effects'] as List).cast<Json>();

  /// Ein Trainingspartner wirkt im Spiel wie ein zusätzliches Teil.
  Item.partner(Enemy enemy, int partnerLevel)
      : id = 'partner:${enemy.id}',
        slot = 'partner',
        rarity = 'common',
        minLevel = 1,
        price = 0,
        set = null,
        effects = [enemy.partnerEffect(partnerLevel)];

  /// Auch das Feuer im Gym wirkt wie ein zusätzliches Teil.
  Item.fire(int goldPct)
      : id = 'fire',
        slot = 'fire',
        rarity = 'common',
        minLevel = 1,
        price = 0,
        set = null,
        effects = [
          {'type': 'goldPct', 'value': goldPct},
        ];

  /// Der Bonus eines Sets wirkt ebenso.
  Item.setBonus(String set, this.effects)
      : id = 'set:$set',
        slot = 'set',
        rarity = 'rare',
        minLevel = 1,
        price = 0,
        set = null;

  final String id;
  final String slot;
  final String rarity;
  final int minLevel;
  final int price;

  /// Set, zu dem dieses Teil gehört.
  final String? set;
  final List<Json> effects;
}
