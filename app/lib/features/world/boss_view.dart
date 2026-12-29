import 'package:fitness_world/fitness_world.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/motion/exercise.dart';

const bossVictory =
    'Das ganze Tal gehört wieder den Leuten, die darin wohnen. '
    'Der Hohlkönig darf endlich aufstehen.';

/// Womit man den Boss bekämpft. Mit nur einer Übung wechselt in der zweiten
/// Phase das Tempo.
enum BossPlan {
  both('Beides', 'Kniebeugen und Liegestütze'),
  squats('Kniebeugen', 'Kniebeugen'),
  pushups('Liegestütze', 'Liegestütze'),
  situps('Sit-ups', 'Sit-ups');

  const BossPlan(this.short, this.label);

  final String short, label;

  static Exercise _byId(String id) => exercises.firstWhere((e) => e.id == id);

  Exercise first(Enemy boss) => switch (this) {
    both => _byId(boss.rounds.first.weakTo),
    squats => const Squat(),
    pushups => const Pushup(),
    situps => const Situp(),
  };

  ({Exercise exercise, double share})? switchTo(Enemy boss, Journey journey) {
    if (this != both) return null;
    final other = _byId(boss.rounds[1].weakTo);
    return (exercise: other, share: journey.share(other.id));
  }
}

/// Die drei Phasen und die Wahl der Übungen vor dem Kampf.
class BossBriefing extends StatelessWidget {
  const BossBriefing({
    super.key,
    required this.content,
    required this.enemy,
    required this.weakened,
    required this.plan,
    required this.onPlan,
  });

  final WorldContent content;
  final Enemy enemy;
  final int weakened;
  final BossPlan plan;
  final ValueChanged<BossPlan> onPlan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, phase) in enemy.phases.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ComicPanel(
              color: i < weakened ? ComicColors.moss : ComicColors.card,
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(switch (phase.type) {
                    'armor' => Icons.shield,
                    'switch' => Icons.sync,
                    _ => Icons.local_fire_department,
                  }, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Runde ${i + 1}: '
                          '${((content.texts['phases'] as Json)[phase.type] as Json)['name']}'
                          '${i < weakened ? ' (geschwächt)' : ''}',
                          style: text.titleMedium,
                        ),
                        Text(
                          content.phaseText(
                            phase,
                            weakened: i < weakened,
                            tempo: plan != BossPlan.both,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        PlanPicker(plan: plan, onPlan: onPlan),
      ],
    );
  }
}

/// Wahl zwischen beiden Übungen im Wechsel und nur einer.
class PlanPicker extends StatelessWidget {
  const PlanPicker({super.key, required this.plan, required this.onPlan});

  final BossPlan plan;
  final ValueChanged<BossPlan> onPlan;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Womit trittst du an?',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in BossPlan.values)
              ChoiceChip(
                label: Text(p.short),
                selected: p == plan,
                onSelected: (_) => onPlan(p),
              ),
          ],
        ),
        if (plan == BossPlan.both)
          const IconLine(
            Icons.screen_rotation,
            'In der Pause wechselst du die Übung und stellst das Handy um. '
            'Die nächste Runde läuft erst, wenn du wieder im Bild bist.',
          ),
      ],
    );
  }
}
