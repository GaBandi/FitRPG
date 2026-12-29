import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/fight/enemy_art.dart';
import '../world/world_controller.dart';

/// Bonus eines Partners auf seiner aktuellen Stufe in Worten.
String partnerBonus(Journey journey, String enemy) =>
    journey.content.effectText(_effect(journey, enemy));

/// Der Bonus zählt für eine Übung, die die App noch nicht erkennt.
bool partnerMustWait(Journey journey, String enemy) =>
    !journey.works(_effect(journey, enemy));

Json _effect(Journey journey, String enemy) =>
    journey.content.enemies[enemy]!.partnerEffect(journey.partnerLevel(enemy));

/// Fortschritt bis zum Einzug ins Gym.
class FriendshipBar extends StatelessWidget {
  const FriendshipBar(this.journey, this.enemy, {super.key});

  final Journey journey;
  final String enemy;

  @override
  Widget build(BuildContext context) {
    final points = journey.friendPoints(enemy), goal = journey.pointsToMoveIn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ComicBar(
          value: points / goal,
          label: 'Freundschaft',
          color: ComicColors.purple,
        ),
        const SizedBox(height: 4),
        Text('Freundschaft $points von $goal'),
      ],
    );
  }
}

/// Der gewählte Partner vor einem Kampf, antippen wechselt ihn.
class PartnerPanel extends ConsumerWidget {
  const PartnerPanel(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final partner = journey.partner;
    return ComicPanel(
      color: const Color(0xFFE9DDFB),
      padding: const EdgeInsets.all(10),
      onTap: () => unawaited(_choose(context, ref)),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 64,
            child: partner == null
                ? const Icon(Icons.group_add, size: 40)
                : EnemyArt(partner),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Trainingspartner'),
                Text(
                  partner == null
                      ? 'Niemand dabei'
                      : journey.content.name('enemies', partner),
                  style: text.titleMedium,
                ),
                if (partner != null) Text(partnerBonus(journey, partner)),
              ],
            ),
          ),
          const Text('Wechseln'),
        ],
      ),
    );
  }

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final content = journey.content;
    final choice = await showModalBottomSheet<({String? enemy})>(
      context: context,
      backgroundColor: ComicColors.paper,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Wer kommt mit?',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              for (final e in journey.friends)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ComicPanel(
                    color: journey.partner == e.id
                        ? const Color(0xFFFFF1B8)
                        : ComicColors.card,
                    padding: const EdgeInsets.all(10),
                    onTap: () => Navigator.pop(context, (enemy: e.id)),
                    child: Row(
                      children: [
                        SizedBox.square(dimension: 64, child: EnemyArt(e.id)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                content.name('enemies', e.id),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text('Stufe ${journey.partnerLevel(e.id)}'),
                              Text(partnerBonus(journey, e.id)),
                              if (partnerMustWait(journey, e.id))
                                const PartnerWaitNote(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, (enemy: null)),
                child: const Text('Ohne Partner'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return;
    await ref.read(worldProvider.notifier).choosePartner(choice.enemy);
  }
}

class PartnerWaitNote extends StatelessWidget {
  const PartnerWaitNote({super.key});

  @override
  Widget build(BuildContext context) => const Text(
    'Wirkt, sobald das Spiel diese Übung erkennt.',
    style: TextStyle(color: ComicColors.muted),
  );
}

/// Der Partner feuert in der Pause zwischen zwei Runden an.
class PartnerCheer extends StatelessWidget {
  const PartnerCheer({super.key, required this.content, required this.enemy});

  final WorldContent content;
  final String enemy;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: 72, child: EnemyArt(enemy)),
      const SizedBox(width: 10),
      Flexible(
        child: ComicPanel(
          padding: const EdgeInsets.all(10),
          child: Text(
            content.cheer(enemy),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ],
  );
}

/// Was sich nach einem Kampf bei Freundschaft und Partner getan hat.
class FriendNews extends StatelessWidget {
  const FriendNews(this.journey, this.reward, {super.key});

  /// Stand nach dem Kampf.
  final Journey journey;
  final Reward reward;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    final friend = reward.friend, level = reward.partnerLevel;
    // Zieht gerade der erste Freund ein, war im Kampf noch niemand dabei.
    final partner = journey.partner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (friend != null) ...[
          const SizedBox(height: 12),
          ComicPanel(
            color: const Color(0xFFE9DDFB),
            child: friend.movedIn
                ? Row(
                    children: [
                      SizedBox.square(
                        dimension: 72,
                        child: EnemyArt(friend.enemy),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${content.name('enemies', friend.enemy)} zieht in '
                          'dein Gym ein und kann dich ab jetzt begleiten!',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        friend.points == 1
                            ? '+1 Freundschaftspunkt'
                            : '+${friend.points} Freundschaftspunkte, '
                                  'sauber trainiert!',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      FriendshipBar(journey, friend.enemy),
                    ],
                  ),
          ),
        ],
        if (level != null && partner != null) ...[
          const SizedBox(height: 12),
          ComicPanel(
            color: const Color(0xFFE9DDFB),
            child: Text(
              '${content.name('enemies', partner)} ist jetzt Partner '
              'Stufe $level: ${partnerBonus(journey, partner)}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ],
    );
  }
}
