import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/fight/enemy_art.dart';
import '../training/fight/fight_screen.dart';
import '../training/training_settings.dart';
import 'boss_view.dart';
import 'world_controller.dart';

/// Der Bosskampf zum Ausprobieren, ohne Folgen für den Spielstand.
class BossTestScreen extends ConsumerStatefulWidget {
  const BossTestScreen({super.key});

  @override
  ConsumerState<BossTestScreen> createState() => _BossTestState();
}

class _BossTestState extends ConsumerState<BossTestScreen> {
  /// Ausrüstung, wie man sie am Ende des Gebiets ungefähr hat.
  static const _gear = ['hammer_der_tiefe', 'plattenpanzer', 'metronom'];

  BossPlan _plan = BossPlan.both;
  int _weakened = 0;

  @override
  Widget build(BuildContext context) {
    // Hält die gewählte Kamera für den Kampf bereit.
    ref.watch(trainingSettingsProvider);
    final journey = ref.watch(worldProvider).value;
    if (journey == null) return const Scaffold();
    final content = journey.content;
    final enemy = content.enemies[journey.boss.enemy]!;
    final text = Theme.of(context).textTheme;
    final needed = journey.cluesNeeded;
    return Scaffold(
      appBar: AppBar(title: const Text('Bosskampf testen')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SizedBox(height: 160, child: EnemyArt(enemy.id)),
                  const SizedBox(height: 12),
                  Text(
                    content.name('enemies', enemy.id),
                    style: text.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    'Du kämpfst mit Level ${enemy.level} und Ausrüstung wie am '
                    'Ende des Gebiets. Dein Spielstand ändert sich nicht.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text('Gefundene Hinweise', style: text.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i <= enemy.phases.length; i++)
                        ChoiceChip(
                          label: Text('${needed + i}'),
                          selected: i == _weakened,
                          onSelected: (_) => setState(() => _weakened = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  BossBriefing(
                    content: content,
                    enemy: enemy,
                    weakened: _weakened,
                    plan: _plan,
                    onPlan: (plan) => setState(() => _plan = plan),
                  ),
                  IconLine(Icons.phone_iphone, _plan.first(enemy).placeHint),
                  const IconLine(
                    Icons.favorite_outline,
                    'Wärm dich kurz auf. Bei Schmerzen oder Schwindel hör '
                    'sofort auf.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Testkampf starten'),
                  onPressed: () => _start(journey, enemy),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _start(Journey journey, Enemy enemy) {
    final exercise = _plan.first(enemy);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FightScreen(
          rules: journey.rules,
          enemy: enemy,
          exercise: exercise,
          setup: FightSetup(
            share: journey.share(exercise.id),
            switchTo: _plan.switchTo(enemy, journey),
            weakened: _weakened,
            level: enemy.level,
            gear: [for (final id in _gear) journey.content.items[id]!],
            onEnded: (session) async => ComicPanel(
              child: Text(
                '${session.won ? '$bossVictory\n\n' : ''}'
                'Das war ein Testkampf. Beute und Erfahrung gibt es nur im '
                'Abenteuer.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
