import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../world/world_controller.dart';
import 'item_view.dart';

/// Boni eines Sets. Mit [worn] Teilen erreichte leuchten.
class SetBonuses extends StatelessWidget {
  const SetBonuses(this.content, this.set, {super.key, this.worn = 0});

  final WorldContent content;
  final GearSet set;
  final int worn;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final b in set.bonuses)
        Text(
          '${b.pieces} Teile: ${b.effects.map(content.effectText).join(', ')}',
          style: TextStyle(
            color: worn >= b.pieces ? ComicColors.green : ComicColors.muted,
            fontWeight: worn >= b.pieces ? FontWeight.w700 : null,
          ),
        ),
    ],
  );
}

/// Alle Sets, von denen man schon etwas hat.
class SetPanel extends StatelessWidget {
  const SetPanel(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    int count(Iterable<Item> items, GearSet set) =>
        items.where((i) => i.set == set.id).length;
    final owned = [for (final id in journey.owned) content.items[id]!];
    final sets = [
      for (final s in content.sets)
        if (count(owned, s) > 0) s,
    ];
    if (sets.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return ComicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sets', style: text.titleLarge),
          for (final s in sets) ...[
            const SizedBox(height: 8),
            Text(
              '${content.name('sets', s.id)}: ${count(journey.gear, s)} von 3 '
              'angelegt, ${count(owned, s)} gefunden',
              style: text.titleMedium,
            ),
            Text(content.text('sets', s.id)),
            const SizedBox(height: 4),
            SetBonuses(content, s, worn: count(journey.gear, s)),
          ],
        ],
      ),
    );
  }
}

/// Boni des Sets, zu dem [item] gehört, sonst nichts.
class ItemSetBonuses extends StatelessWidget {
  const ItemSetBonuses(this.journey, this.item, {super.key});

  final Journey journey;
  final Item item;

  @override
  Widget build(BuildContext context) {
    final set = journey.content.sets.where((s) => s.id == item.set).firstOrNull;
    if (set == null) return const SizedBox.shrink();
    final have = journey.content.items.values
        .where((i) => i.set == set.id && journey.owned.contains(i.id))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Davon hast du $have von 3 Teilen.'),
        SetBonuses(journey.content, set),
      ],
    );
  }
}

/// Alles, was man besitzt, nach Platz sortiert.
class GearList extends ConsumerWidget {
  const GearList(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = (journey.content.texts['slots'] as Json)
        .cast<String, String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetPanel(journey),
        for (final MapEntry(key: slot, value: name) in slots.entries) ...[
          const SizedBox(height: 20),
          Text(name, style: Theme.of(context).textTheme.titleLarge),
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

/// Umrüsten, ohne die Kampfvorbereitung zu verlassen.
class GearScreen extends ConsumerWidget {
  const GearScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(worldProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Umrüsten')),
      body: journey == null
          ? null
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [GearList(journey)],
            ),
    );
  }
}

/// Was man gerade trägt, mit dem Weg zum Umrüsten.
class WornGearPanel extends StatelessWidget {
  const WornGearPanel(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    final active = [
      for (final s in content.sets)
        for (final b in s.bonuses)
          if (journey.gear.where((i) => i.set == s.id).length >= b.pieces)
            b.effects.map(content.effectText).join(', '),
    ];
    return ComicPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Deine Ausrüstung',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (journey.gear.isEmpty)
            const Text('Du trägst nichts.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in journey.gear)
                  Semantics(
                    label: content.name('items', item.id),
                    child: ItemIcon(item),
                  ),
              ],
            ),
          for (final bonus in active) IconLine(Icons.link, bonus),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Umrüsten'),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const GearScreen())),
          ),
        ],
      ),
    );
  }
}
