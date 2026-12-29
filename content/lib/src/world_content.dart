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
  );

  /// Dateien, die geladen werden müssen, relativ zu `data/`.
  static const files = [
    'rules.json',
    'enemies.json',
    'items.json',
    'levels.json',
    'area_eschental.json',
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

  /// Name eines Orts, Gegners oder Gegenstands, z. B. `name('enemies', id)`.
  String name(String group, String id) =>
      ((texts[group] as Json)[id] as Json)['name'] as String;

  /// Beschreibung zu [name].
  String text(String group, String id) =>
      ((texts[group] as Json)[id] as Json)['text'] as String;

  /// Einfacher Text ohne Beschreibung, z. B. `label('slots', 'weapon')`.
  String label(String group, String id) => (texts[group] as Json)[id] as String;

  /// Womit [enemy] als Trainingspartner anfeuert.
  String cheer(String enemy) =>
      ((texts['enemies'] as Json)[enemy] as Json)['cheer'] as String;

  /// Wirkung eines Gegenstands in Worten.
  String effectText(Json effect) {
    final suffix =
        effect['type'] == 'damagePct' ? '.${effect['exercise']}' : '';
    return label('effects', '${effect['type']}$suffix')
        .replaceAll('{value}', '${effect['value']}'.replaceAll('-', '−'))
        .replaceAll('{minGrade}', '${effect['minGrade']}');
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
        firstWinItem = j['firstWinItem'] as String?,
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
  final String? firstWinItem;
  final Json? _partner;

  /// Zieht dieser Gegner nach genug Siegen ins Gym ein?
  bool get canBefriend => _partner != null;

  /// Bonus als Trainingspartner auf Stufe 1, 2, …, im Format der Ausrüstung.
  Json partnerEffect(int level) => {
        ..._partner!,
        'value': (_partner['values'] as List)[level - 1],
      };
}

class Item {
  Item(Json j)
      : id = j['id'] as String,
        slot = j['slot'] as String,
        rarity = j['rarity'] as String,
        minLevel = j['minLevel'] as int,
        price = j['price'] as int,
        effects = (j['effects'] as List).cast<Json>();

  /// Ein Trainingspartner wirkt im Spiel wie ein zusätzliches Teil.
  Item.partner(Enemy enemy, int partnerLevel)
      : id = 'partner:${enemy.id}',
        slot = 'partner',
        rarity = 'common',
        minLevel = 1,
        price = 0,
        effects = [enemy.partnerEffect(partnerLevel)];

  final String id;
  final String slot;
  final String rarity;
  final int minLevel;
  final int price;
  final List<Json> effects;
}
