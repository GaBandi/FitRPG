import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../fitness_test/fitness_test_screen.dart';
import '../world/world_controller.dart';
import 'item_view.dart';

/// Level, Werte und Ausrüstung.
class HeroScreen extends ConsumerWidget {
  const HeroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(worldProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dein Held')),
      body: switch (world) {
        AsyncValue(:final value?) => _Hero(value),
        AsyncError() => const Center(
          child: Text('Der Spielstand lässt sich nicht lesen.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero(this.journey);

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = journey.content;
    final text = Theme.of(context).textTheme;
    final slots = (content.texts['slots'] as Json).cast<String, String>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LevelPanel(journey),
        const SizedBox(height: 16),
        ComicPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Fitness', style: text.titleLarge),
              for (final e in gameExercises)
                if (journey.fitness[e.id] case final f?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${e.plural} (${content.label('variants', '${e.id}.${f.variant}')}): '
                      'Einstufung ${(f.share * 100).round()} %',
                    ),
                  ),
              const SizedBox(height: 4),
              const Text(
                'Die Einstufung stellt die Gegner auf dich ein. '
                'Du kannst sie jederzeit neu messen.',
                style: TextStyle(color: ComicColors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FitnessTestScreen(),
                  ),
                ),
                child: Text(
                  journey.testDay == null
                      ? 'Einstiegstest machen'
                      : 'Test wiederholen',
                ),
              ),
            ],
          ),
        ),
        for (final MapEntry(key: slot, value: name) in slots.entries) ...[
          const SizedBox(height: 20),
          Text(name, style: text.titleLarge),
          const SizedBox(height: 8),
          ..._slot(ref, slot),
        ],
      ],
    );
  }

  List<Widget> _slot(WidgetRef ref, String slot) {
    final controller = ref.read(worldProvider.notifier);
    final items = [
      for (final item in journey.content.items.values)
        if (item.slot == slot && journey.owned.contains(item.id)) item,
    ];
    if (items.isEmpty) {
      return const [
        Text(
          'Noch nichts gefunden.',
          style: TextStyle(color: ComicColors.muted),
        ),
      ];
    }
    return [
      for (final item in items)
        ItemPanel(
          content: journey.content,
          item: item,
          highlighted: journey.equipped[slot] == item.id,
          action: journey.equipped[slot] == item.id
              ? OutlinedButton(
                  onPressed: () => unawaited(controller.unequip(slot)),
                  child: const Text('Ablegen'),
                )
              : FilledButton(
                  onPressed: item.minLevel > journey.level
                      ? null
                      : () => unawaited(controller.equip(item.id)),
                  child: Text(
                    item.minLevel > journey.level
                        ? 'Ab Level ${item.minLevel}'
                        : 'Anlegen',
                  ),
                ),
        ),
    ];
  }
}

/// Level, Erfahrung, Leben und Gold auf einen Blick.
class LevelPanel extends StatelessWidget {
  const LevelPanel(this.journey, {super.key, this.onTap});

  final Journey journey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final progress = journey.levelProgress;
    return ComicPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ComicTag(
                'Level ${journey.level}',
                icon: Icons.star,
                color: ComicColors.yellow,
              ),
              ComicTag('${journey.gold} Gold', icon: Icons.paid),
              ComicTag(
                '${journey.maxLife.round()} Leben',
                icon: Icons.favorite,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ComicBar(
            value: progress == null ? 1 : progress.have / progress.need,
            label: 'Erfahrung',
            color: ComicColors.blue,
          ),
          const SizedBox(height: 4),
          Text(
            progress == null
                ? 'Höchstes Level erreicht'
                : 'Noch ${progress.need - progress.have} Erfahrung bis Level ${journey.level + 1}',
          ),
        ],
      ),
    );
  }
}
