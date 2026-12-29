import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../world/world_controller.dart';
import 'item_view.dart';

class ShopScreen extends ConsumerWidget {
  const ShopScreen(this.shop, {super.key});

  final String shop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(worldProvider).value;
    if (journey == null) return const Scaffold();
    final content = journey.content;
    Future<void> buy(String id) async {
      final bought = await ref.read(worldProvider.notifier).buy(id);
      if (!bought || !context.mounted) return;
      final worn = ref.read(worldProvider).value!.equipped.containsValue(id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              worn
                  ? '${content.name('items', id)} gekauft und angelegt.'
                  : '${content.name('items', id)} gekauft. Anlegen kannst du es '
                        'bei deinem Helden.',
            ),
          ),
        );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(content.label('shops', shop)),
        actions: [
          ComicTag('${journey.gold} Gold', icon: Icons.paid),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final item in journey.shopItems(shop))
            ItemPanel(
              content: content,
              item: item,
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.minLevel > journey.level)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('Tragbar ab Level ${item.minLevel}'),
                    ),
                  journey.owned.contains(item.id)
                      ? const ComicTag('Gehört dir', icon: Icons.check)
                      : FilledButton(
                          onPressed: journey.gold < item.price
                              ? null
                              : () => buy(item.id),
                          child: Text('Kaufen für ${item.price} Gold'),
                        ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
