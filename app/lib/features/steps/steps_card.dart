import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'step_providers.dart';
import 'step_source.dart';

/// Schritte von heute, die letzte Woche und alles, was die Erlaubnis betrifft.
class StepsCard extends ConsumerWidget {
  const StepsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = ref.watch(stepsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (steps) {
          AsyncValue(:final value?, :final hasError) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Content(value),
              // Sonst bliebe der alte Stand ohne jeden Hinweis stehen.
              if (hasError) ...[
                const SizedBox(height: 12),
                const Text('Diese Zahlen sind nicht aktuell.'),
              ],
            ],
          ),
          AsyncError() => const Text(
            'Der Spielstand lässt sich gerade nicht lesen. '
            'Zieh die Seite nach unten, um es erneut zu versuchen.',
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content(this.state);

  final StepsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final controller = ref.read(stepsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: switch (state.access) {
        StepAccess.unavailable => [
          Text('Kein Schrittzähler', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text('Dieses Gerät liefert der App keine Schritte.'),
        ],
        StepAccess.notDetermined => [
          Text('Schritte bringen dich voran', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Dein iPhone zählt schon mit, auch wenn die App geschlossen ist. '
            'Erlaube den Zugriff, dann zählt der heutige Tag sofort. '
            'Die Daten bleiben auf deinem Handy.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: controller.connect,
            child: const Text('Schrittzähler verbinden'),
          ),
        ],
        StepAccess.denied => [
          Text('Kein Zugriff auf Schritte', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Schalte in den Einstellungen der App „Bewegung & Fitness“ ein. '
            'Dein iPhone zählt solange weiter mit.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: ref.read(stepSourceProvider).openSettings,
            child: const Text('Einstellungen öffnen'),
          ),
        ],
        StepAccess.granted => [
          Text('Heute', style: text.titleMedium),
          Text(formatSteps(state.today), style: text.displayMedium),
          const Text('Schritte'),
          const SizedBox(height: 20),
          _Week(state.week),
          if (state.syncedAt case final time?) ...[
            const SizedBox(height: 12),
            Text('Zuletzt abgeglichen um ${_clock(time)} Uhr'),
          ],
          if (state.syncFailed) ...[
            const SizedBox(height: 12),
            const Text(
              'Der Abgleich hat gerade nicht geklappt. '
              'Deine Schritte sind sicher und werden nachgeholt.',
            ),
            if (state.failure case final reason?) Text('Grund: $reason'),
          ],
          if (state.gap case final gap?) ...[
            const SizedBox(height: 12),
            Text(
              'Zwischen dem ${_date(gap.from)} und dem ${_date(gap.to)} fehlen '
              'Schritte, weil das iPhone sie nur sieben Tage aufhebt.',
            ),
            TextButton(
              onPressed: controller.dismissGap,
              child: const Text('Verstanden'),
            ),
          ],
        ],
      },
    );
  }

  static String _clock(DateTime time) =>
      '${time.hour}:${time.minute.toString().padLeft(2, '0')}';

  static String _date(DateTime time) => '${time.day}.${time.month}.';
}

class _Week extends StatelessWidget {
  const _Week(this.days);

  static const _names = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  static const _height = 72.0;

  final List<({String day, int steps})> days;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final most = days.map((day) => day.steps).reduce(max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, day) in days.indexed)
          Expanded(
            child: Semantics(
              label: '${_name(day.day)}: ${formatSteps(day.steps)} Schritte',
              excludeSemantics: true,
              child: Column(
                children: [
                  Container(
                    width: 20,
                    height: max(2, most == 0 ? 0 : _height * day.steps / most),
                    decoration: BoxDecoration(
                      color: index == days.length - 1
                          ? colors.primary
                          : colors.primary.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_name(day.day)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _name(String day) => _names[DateTime.parse(day).weekday - 1];
}

/// Schreibt 12345 als `12.345`.
String formatSteps(int steps) =>
    steps.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
