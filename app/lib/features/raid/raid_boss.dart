import 'package:fitness_world/fitness_world.dart';

/// Der Raidboss der Probe. Sein Leben kommt vom Server und hängt an den Sternen.
///
/// Runden und Pausen stehen genauso in `raid-server/src/room.js`. Er greift so
/// schwach an, dass niemand vor dem Ende ausscheidet.
Enemy raidBoss(double life) => Enemy({
  'id': raidBossId,
  'level': 1,
  'life': life,
  'rounds': [
    for (final rest in const [60, 60, 0])
      // Keine Schwäche, damit jede Übung gleich viel zählt.
      {'sec': 45, 'restAfterSec': rest, 'weakTo': 'none'},
  ],
  'attack': {'everySec': 15, 'damage': 10},
  'xp': 0,
  'gold': [0, 0],
  'itemChancePct': 0,
  'itemWeights': <String, Object?>{},
  'boss': true,
});

const raidBossId = 'massemammut';
const raidBossName = 'Massemammut';

/// Sterne, Leben und für wie viele Leute die Stufe gedacht ist.
const raidStars = {
  1: (life: 650.0, people: 2),
  3: (life: 1100.0, people: 3),
  5: (life: 1800.0, people: 5),
};

/// Sekunden zum Aufstellen, nachdem alle bereit sind.
const raidLeadSec = 20.0;

/// Vom Start der ersten bis zum Ende der letzten Runde, danach die Nachfrist.
const raidFightSec = 3 * 45 + 2 * 60, raidGraceSec = 10;
