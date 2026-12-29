import 'package:fitness_world/fitness_world.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';

IconData slotIcon(String slot) => switch (slot) {
  'weapon' => Icons.gavel,
  'armor' => Icons.shield,
  'boots' => Icons.hiking,
  _ => Icons.auto_awesome,
};

class ItemIcon extends StatelessWidget {
  const ItemIcon(this.item, {super.key});

  final Item item;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(
      color: ComicColors.rarity(item.rarity),
      border: Border.all(color: ComicColors.ink, width: 2.5),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(slotIcon(item.slot), color: Colors.white, size: 30),
  );
}

/// Ein Gegenstand mit Name, Wirkung und einer Aktion darunter.
class ItemPanel extends StatelessWidget {
  const ItemPanel({
    super.key,
    required this.content,
    required this.item,
    this.action,
    this.highlighted = false,
  });

  final WorldContent content;
  final Item item;
  final Widget? action;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ComicPanel(
      color: highlighted ? const Color(0xFFFFF1B8) : ComicColors.card,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ItemIcon(item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  content.name('items', item.id),
                  style: const TextStyle(
                    color: ComicColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${content.label('slots', item.slot)} · '
                  '${content.label('rarities', item.rarity)}',
                  style: const TextStyle(color: ComicColors.muted),
                ),
                const SizedBox(height: 4),
                for (final effect in item.effects)
                  Text(
                    content.effectText(effect),
                    style: const TextStyle(
                      color: ComicColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (action case final action?) ...[
                  const SizedBox(height: 8),
                  action,
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Zeigt in einem Fenster, was eine Truhe oder ein Ereignis gebracht hat.
Future<void> showReward(
  BuildContext context,
  WorldContent content,
  String title,
  Reward reward,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: RewardPanel(content: content, reward: reward),
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Einpacken'),
      ),
    ],
  ),
);

/// Erfahrung, Gold, Level und Fundstücke nach einem Kampf oder aus einer Truhe.
class RewardPanel extends StatelessWidget {
  const RewardPanel({
    super.key,
    required this.content,
    required this.reward,
    this.friendNews,
    this.note,
  });

  final WorldContent content;
  final Reward reward;

  /// Freundschaft und Partner, nur nach einem Kampf.
  final Widget? friendNews;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (reward.xp > 0)
            ComicTag('+${reward.xp} Erfahrung', icon: Icons.star),
          if (reward.gold > 0)
            ComicTag(
              '+${reward.gold} Gold',
              icon: Icons.paid,
              color: ComicColors.yellow,
            ),
          if (reward.newLevel case final level?)
            ComicTag(
              'Level $level erreicht!',
              icon: Icons.arrow_upward,
              color: ComicColors.green,
            ),
        ],
      ),
      const SizedBox(height: 12),
      for (final id in reward.items)
        ItemPanel(
          content: content,
          item: content.items[id]!,
          highlighted: true,
        ),
      ?friendNews,
      if (note case final note?) Text(note, textAlign: TextAlign.center),
    ],
  );
}
