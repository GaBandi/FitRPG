import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../hero/shop_screen.dart';
import '../steps/steps_card.dart';
import '../world/boss_test_screen.dart';
import '../world/world_controller.dart';

/// Abkürzungen der Online-Testversion, damit man alles ausprobieren kann, ohne
/// tagelang zu laufen. Auf dem iPhone gibt es sie nicht.
class TestTools extends ConsumerWidget {
  const TestTools(this.onAdd, {super.key});

  final Future<void> Function(int steps) onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ready = ref.watch(worldProvider).hasValue;
    final controller = ref.read(worldProvider.notifier);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    return ComicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Testbereich', style: text.titleLarge),
          const Text(
            'Nur in dieser Online-Version. Im Browser gibt es keinen '
            'Schrittzähler, deshalb kannst du hier Schritte hinzufügen.',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final steps in const [500, 2000, 5000])
                OutlinedButton(
                  onPressed: () => onAdd(steps),
                  child: Text('+${formatSteps(steps)}'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Direkt ausprobieren', style: text.titleMedium),
          const SizedBox(height: 8),
          for (final (icon, label, action) in [
            (
              Icons.explore,
              'Alle Ereignisse herbeiholen',
              () => unawaited(_encounters(context, controller)),
            ),
            (
              Icons.storefront,
              'Zum fahrenden Händler',
              () => open(const ShopScreen('wanderhaendler')),
            ),
            (
              Icons.castle,
              'Bosskampf testen',
              () => open(const BossTestScreen()),
            ),
            (
              Icons.restart_alt,
              'Kämpfe für heute auffüllen',
              () => unawaited(_refill(context, controller)),
            ),
            (
              Icons.local_fire_department,
              'Eine Woche schaffen',
              () => unawaited(_week(context, ref, done: true)),
            ),
            (
              Icons.event_busy,
              'Eine Woche verpassen',
              () => unawaited(_week(context, ref, done: false)),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton.icon(
                icon: Icon(icon),
                label: Text(label),
                onPressed: ready ? action : null,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _encounters(
    BuildContext context,
    WorldController controller,
  ) async {
    await controller.addTestEncounters();
    if (context.mounted) _say(context, 'Die Ereignisse warten oben auf dich.');
  }

  Future<void> _refill(BuildContext context, WorldController controller) async {
    await controller.resetFightsToday();
    if (context.mounted) _say(context, 'Du hast heute wieder alle Kämpfe.');
  }

  Future<void> _week(
    BuildContext context,
    WidgetRef ref, {
    required bool done,
  }) async {
    if (ref.read(worldProvider).value?.fire.goal == null) {
      return _say(context, 'Wähle zuerst oben ein Wochenziel.');
    }
    await ref.read(worldProvider.notifier).addTestWeek(done: done);
    final streak = ref.read(worldProvider).value?.fire.streak;
    if (context.mounted) _say(context, 'Dein Feuer steht bei $streak Wochen.');
  }

  void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
