import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../world/world_controller.dart';
import 'item_view.dart';

/// Altes einschmelzen und fehlende Setteile schmieden. Offen ab dem ersten
/// Glutstück.
class ForgeScreen extends ConsumerWidget {
  const ForgeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(worldProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Schmiede')),
      body: journey == null
          ? null
          : ListView(
              padding: const EdgeInsets.all(16),
              children: journey.forgeOpen
                  ? _open(context, ref, journey)
                  : const [
                      IconLine(
                        Icons.lock,
                        'Das Feuer ist aus. Bring das erste Glutstück aus der '
                        'Hohlfeste, dann kannst du hier schmieden.',
                      ),
                    ],
            ),
    );
  }

  List<Widget> _open(BuildContext context, WidgetRef ref, Journey journey) {
    final content = journey.content;
    final text = Theme.of(context).textTheme;
    final controller = ref.read(worldProvider.notifier);
    final canPay =
        journey.iron >= journey.forgeIron && journey.gold >= journey.forgeGold;
    final old = [
      for (final item in content.items.values)
        if (journey.smeltValue(item.id) > 0) item,
    ];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ComicTag('${journey.iron} Eisen', icon: Icons.hardware),
          ComicTag('${journey.gold} Gold', icon: Icons.paid),
        ],
      ),
      const SizedBox(height: 20),
      Text('Setteil schmieden', style: text.titleLarge),
      Text('Kostet ${journey.forgeIron} Eisen und ${journey.forgeGold} Gold.'),
      const SizedBox(height: 8),
      if (journey.forgeable.isEmpty) const Text('Du hast schon alle Setteile.'),
      for (final item in journey.forgeable)
        ItemPanel(
          content: content,
          item: item,
          action: FilledButton(
            onPressed: canPay
                ? () => unawaited(controller.forge(item.id))
                : null,
            child: const Text('Schmieden'),
          ),
        ),
      const SizedBox(height: 12),
      Text('Einschmelzen', style: text.titleLarge),
      const Text(
        'Was du trägst, bleibt sicher. Epische Teile lassen sich nicht '
        'einschmelzen.',
      ),
      const SizedBox(height: 8),
      if (old.isEmpty) const Text('Gerade ist nichts übrig.'),
      for (final item in old)
        ItemPanel(
          content: content,
          item: item,
          action: OutlinedButton(
            onPressed: () => unawaited(_smelt(context, ref, journey, item)),
            child: Text('Einschmelzen: +${journey.smeltValue(item.id)} Eisen'),
          ),
        ),
    ];
  }

  Future<void> _smelt(
    BuildContext context,
    WidgetRef ref,
    Journey journey,
    Item item,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${journey.content.name('items', item.id)} einschmelzen?'),
        content: Text(
          'Das Teil ist danach weg. Du bekommst '
          '${journey.smeltValue(item.id)} Eisen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Behalten'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Einschmelzen'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(worldProvider.notifier).smelt(item.id);
  }
}
