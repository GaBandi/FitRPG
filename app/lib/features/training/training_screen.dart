import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/world.dart';
import 'audio/tone_picker.dart';
import 'fight/enemy_art.dart';
import 'fight/fight_screen.dart';
import 'motion/exercise.dart';
import 'training_settings.dart';

/// Einstieg in die Übungen: der erste Kampf und wie schwer er sein soll.
class TrainingScreen extends ConsumerWidget {
  const TrainingScreen({super.key});

  static const _enemyId = 'moosling';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(worldRulesProvider);
    final settings = ref.watch(trainingSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Training')),
      body: switch ((rules, settings)) {
        (AsyncData(value: final rules), AsyncData(value: final settings)) =>
          _FightIntro(
            rules: rules,
            enemy: rules.content.enemies[_enemyId]!,
            settings: settings,
          ),
        (AsyncError(), _) || (_, AsyncError()) => const Center(
          child: Text('Der Kampf lässt sich nicht laden.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _FightIntro extends ConsumerWidget {
  const _FightIntro({
    required this.rules,
    required this.enemy,
    required this.settings,
  });

  final WorldRules rules;
  final Enemy enemy;
  final TrainingSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = rules.content;
    final text = Theme.of(context).textTheme;
    final description =
        ((content.texts['enemies'] as Json)[enemy.id] as Json)['text']
            as String;
    final seconds = enemy.rounds.first.sec;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SizedBox(height: 150, child: EnemyArt(enemy.id)),
                const SizedBox(height: 12),
                Text(
                  content.name('enemies', enemy.id),
                  style: text.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(description, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SegmentedButton<Exercise>(
                  segments: [
                    for (final e in exercises)
                      ButtonSegment(value: e, label: Text(e.plural)),
                  ],
                  selected: {settings.exercise},
                  onSelectionChanged: (s) => ref
                      .read(trainingSettingsProvider.notifier)
                      .save(exercise: s.single),
                ),
                const SizedBox(height: 16),
                _Tip(
                  Icons.sports_martial_arts,
                  '${enemy.rounds.length} Runden mit je $seconds Sekunden '
                  '${settings.exercise.plural}. Langsam und tief macht am meisten Schaden.',
                ),
                _Tip(
                  Icons.phone_iphone,
                  '${settings.exercise.placeHint} Der Ton führt dich, auch wenn '
                  'du nicht hinsiehst.',
                ),
                const _Tip(
                  Icons.favorite_outline,
                  'Wärm dich kurz auf. Bei Schmerzen oder Schwindel hör sofort auf.',
                ),
                const SizedBox(height: 16),
                Text('Wie fordernd soll es sein?', style: text.titleMedium),
                const SizedBox(height: 8),
                SegmentedButton<Intensity>(
                  segments: [
                    for (final i in Intensity.values)
                      ButtonSegment(value: i, label: Text(i.label)),
                  ],
                  selected: {settings.intensity},
                  onSelectionChanged: (s) => ref
                      .read(trainingSettingsProvider.notifier)
                      .save(intensity: s.single),
                ),
                const SizedBox(height: 16),
                const TonePicker(),
              ],
            ),
          ),
          // Immer sichtbar, auch auf kleinen Bildschirmen.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('Kampf starten'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FightScreen(
                      rules: rules,
                      enemy: enemy,
                      exercise: settings.exercise,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
