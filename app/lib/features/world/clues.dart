import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';

/// Wie nah man dem Versteck des Bosses ist. Antippen zeigt die Hinweise.
class CluePanel extends StatelessWidget {
  const CluePanel(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    if (journey.bossBeaten) return const SizedBox.shrink();
    final found = journey.clues.length, all = journey.allClues.length;
    return ComicPanel(
      color: ComicColors.blood,
      padding: const EdgeInsets.all(12),
      onTap: () => unawaited(_show(context)),
      child: Row(
        children: [
          const Art('clue', size: 36, icon: Icons.search),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Hinweise auf den Boss: $found von $all',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                ComicBar(
                  value: found / all,
                  label: 'Gefundene Hinweise',
                  color: ComicColors.red,
                ),
                const SizedBox(height: 4),
                Text(_status()),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  String _status() {
    final missing = journey.cluesMissing, weak = journey.weakenedPhases;
    final place = journey.content.name('places', journey.boss.place);
    if (missing > 0) {
      return missing == 1
          ? 'Noch 1 Hinweis bis zu seinem Versteck'
          : 'Noch $missing Hinweise bis zu seinem Versteck';
    }
    return [
      'Versteck gefunden: $place.',
      if (weak == 1) 'Eine Phase ist geschwächt.',
      if (weak > 1) '$weak Phasen sind geschwächt.',
    ].join(' ');
  }

  Future<void> _show(BuildContext context) {
    final content = journey.content;
    final open = journey.allClues.length - journey.clues.length;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: ComicColors.paper,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Deine Hinweise',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Wächter, Umwege und manche Entscheidungen verraten etwas. Mit '
                '${journey.cluesNeeded} Hinweisen findest du den Boss, jeder '
                'weitere schwächt eine seiner drei Phasen.',
              ),
              const SizedBox(height: 8),
              for (final id in journey.clues)
                IconLine(Icons.check_circle, content.label('clues', id)),
              if (open > 0)
                IconLine(
                  Icons.help_outline,
                  open == 1
                      ? 'Ein Hinweis ist noch verborgen.'
                      : '$open Hinweise sind noch verborgen.',
                ),
            ],
          ),
        ),
      ),
    );
  }
}
