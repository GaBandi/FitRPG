import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../fire/fire_view.dart';
import '../training/fight/enemy_art.dart';
import '../world/world_controller.dart';
import 'partner_view.dart';

/// Wer schon im Gym wohnt, wer noch Freund werden kann und wer mitkommt.
class GymScreen extends ConsumerWidget {
  const GymScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(worldProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dein Gym')),
      body: switch (world) {
        AsyncValue(:final value?) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: const AspectRatio(
                aspectRatio: 2.5,
                child: Art('scene_gym', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 12),
            FirePanel(value, ref.read(worldProvider.notifier).today),
            const SizedBox(height: 12),
            Text(
              'Jeder Sieg bringt einen Freundschaftspunkt, ein Sieg mit Note '
              '${_cleanGrade(value)} oder besser im Schnitt zwei. Bei '
              '${value.pointsToMoveIn} Punkten zieht das Monster hier ein. '
              'Ein Partner kann dich begleiten und wird durch gemeinsame '
              'Kämpfe stärker.',
            ),
            for (final e in value.content.enemies.values)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _Resident(value, e),
              ),
          ],
        ),
        AsyncError() => const Center(
          child: Text('Der Spielstand lässt sich nicht lesen.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  static Object? _cleanGrade(Journey journey) =>
      (journey.content.rules['friendship'] as Json)['cleanGradeAtLeast'];
}

class _Resident extends ConsumerWidget {
  const _Resident(this.journey, this.enemy);

  final Journey journey;
  final Enemy enemy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = enemy.id;
    final friend = journey.isFriend(id), active = journey.partner == id;
    // Der Boss ist aus der Geschichte bekannt, alle anderen erst nach Kontakt.
    final known = !enemy.canBefriend || journey.hasMet(id);
    return ComicPanel(
      color: active
          ? ComicColors.lit
          : friend
          ? ComicColors.card
          : const Color(0xFF18151F),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 88,
            child: known
                ? Opacity(opacity: friend ? 1 : .55, child: EnemyArt(id))
                : const Icon(
                    Icons.question_mark,
                    size: 48,
                    color: ComicColors.muted,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  known
                      ? journey.content.name('enemies', id)
                      : 'Noch nicht getroffen',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                if (!enemy.canBefriend)
                  const Text('Noch nicht verfügbar. Er zieht erst später ein.')
                else if (friend)
                  ..._friend(ref, active)
                else if (known)
                  FriendshipBar(journey, id)
                else
                  const Text('Wartet irgendwo auf der Karte.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _friend(WidgetRef ref, bool active) {
    final id = enemy.id;
    final next = journey.fightsToNextPartnerLevel(id);
    final level = journey.partnerLevel(id);
    return [
      Text(
        partnerBonus(journey, id),
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 4),
      Text(
        next == null
            ? 'Stufe $level, mehr geht nicht'
            : next == 1
            ? 'Stufe $level, noch 1 gemeinsamer Kampf bis Stufe ${level + 1}'
            : 'Stufe $level, noch $next gemeinsame Kämpfe bis Stufe '
                  '${level + 1}',
      ),
      const SizedBox(height: 8),
      if (active)
        OutlinedButton(
          onPressed: () => _choose(ref, null),
          child: const Text('Bleibt im Gym'),
        )
      else
        FilledButton(
          onPressed: () => _choose(ref, id),
          child: const Text('Mitnehmen'),
        ),
    ];
  }

  void _choose(WidgetRef ref, String? id) =>
      unawaited(ref.read(worldProvider.notifier).choosePartner(id));
}
