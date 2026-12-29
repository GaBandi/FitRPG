import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../steps/steps_card.dart';
import '../world/world_controller.dart';
import 'fire_painters.dart';
import 'fire_view.dart';

/// Wochenziel wählen, Streak ansehen, pausieren.
class FireScreen extends ConsumerWidget {
  const FireScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Dein Feuer')),
    body: switch (ref.watch(worldProvider)) {
      AsyncValue(value: final journey?) => SafeArea(
        child: _Fire(journey, ref.read(worldProvider.notifier)),
      ),
      AsyncError() => const Center(
        child: Text('Der Spielstand lässt sich nicht lesen.'),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    },
  );
}

class _Fire extends StatelessWidget {
  const _Fire(this.journey, this.controller);

  final Journey journey;
  final WorldController controller;

  WeekFire get fire => journey.fire;
  String get today => controller.today;

  String _name(FireStage stage) => journey.content.name('fire', stage.id);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final stage = fire.stage, next = fire.nextStage;
    final chosen = fire.goal != null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 190,
          child: CustomPaint(
            painter: FirePainter(stage?.index, frozen: fire.paused),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          fire.streak > 0
              ? '${weeksText(fire.streak)} Streak'
              : chosen
              ? 'Noch kalt'
              : 'Zünde dein Feuer an',
          style: text.headlineMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          stage == null
              ? 'Deine erste geschaffte Woche entfacht den Funken.'
              : [
                  _name(stage),
                  if (stage.goldPct > 0) '+${stage.goldPct} % Gold in Kämpfen',
                ].join(' · '),
          textAlign: TextAlign.center,
        ),
        if (next != null && stage != null)
          Text(
            'Noch ${weeksText(next.from - fire.streak)} bis: ${_name(next)}',
            textAlign: TextAlign.center,
          ),
        if (fire.news.isNotEmpty) ...[
          const SizedBox(height: 16),
          ComicPanel(
            color: ComicColors.lit,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Seit deinem letzten Besuch', style: text.titleMedium),
                for (final news in fire.news) Text(newsText(news)),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => unawaited(controller.clearFireNews()),
                    child: const Text('Verstanden'),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (chosen) ...[const SizedBox(height: 16), _week(text)],
        const SizedBox(height: 16),
        _goal(text),
        if (chosen) ...[const SizedBox(height: 16), _logs(text)],
        const SizedBox(height: 16),
        _trophies(text),
        const SizedBox(height: 16),
        _rules(text),
      ],
    );
  }

  Widget _week(TextTheme text) => ComicPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Diese Woche', style: text.titleLarge),
        Text(weekStatus(fire, today)),
        const SizedBox(height: 12),
        WeekDots(fire, today, size: 38),
        if (fire.isSafe(today) && !fire.paused && !fire.isDone(today)) ...[
          const SizedBox(height: 8),
          const Text('Diese Woche kann deinem Feuer nicht schaden.'),
        ],
      ],
    ),
  );

  Widget _goal(TextTheme text) {
    final shown = fire.nextGoal ?? fire.goal;
    return ComicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Wochenziel', style: text.titleLarge),
          const Text(
            'An wie vielen Tagen willst du aktiv sein? Jedes Ziel zählt '
            'gleich viel für den Streak, ein höheres bringt mehr Gold.',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, days) in fire.goals.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    selected: days == shown,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: days == shown ? ComicColors.lit : null,
                        side: days == shown
                            ? const BorderSide(
                                color: ComicColors.yellow,
                                width: 2,
                              )
                            : null,
                      ),
                      onPressed: () => unawaited(controller.setWeekGoal(days)),
                      child: FittedBox(child: Text(daysText(days))),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            fire.nextGoal != null
                ? 'Ab Montag gelten ${daysText(fire.nextGoal!)}. Diese Woche '
                      'bleibt es bei ${fire.goal}.'
                : 'Senken gilt sofort, erhöhen ab dem nächsten Montag.',
          ),
        ],
      ),
    );
  }

  Widget _logs(TextTheme text) => ComicPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Wenn es mal nicht klappt', style: text.titleLarge),
        const SizedBox(height: 8),
        Semantics(
          label: 'Holzscheite: ${fire.logs} von ${fire.maxLogs}',
          child: Row(
            children: [
              for (var i = 0; i < fire.maxLogs; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CustomPaint(
                    size: const Size(64, 28),
                    painter: LogPainter(full: i < fire.logs),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Ein Holzscheit rettet automatisch eine verpasste Woche. '
          '${fire.logs < fire.maxLogs ? 'Das nächste bekommst du nach ${weeksText(fire.weeksToNextLog)} mit erreichtem Ziel.' : 'Mehr als ${fire.maxLogs} passen nicht ins Lager.'}',
        ),
        const SizedBox(height: 12),
        Text(
          fire.paused
              ? 'Lass dir Zeit. Nach der Pause genügen erst einmal '
                    '${daysText(fire.goals.first)}.'
              : 'Krank oder im Urlaub? Dann halte den Streak an, so lange du '
                    'willst.',
        ),
        const SizedBox(height: 8),
        if (fire.paused)
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: const Text('Pause beenden'),
            onPressed: () => unawaited(controller.setWeekPause(on: false)),
          )
        else
          OutlinedButton.icon(
            icon: const Icon(Icons.pause),
            label: const Text('Pause machen'),
            onPressed: () => unawaited(controller.setWeekPause(on: true)),
          ),
      ],
    ),
  );

  Widget _trophies(TextTheme text) => ComicPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Trophäen', style: text.titleLarge),
        const Text('Einmal verdient, bleiben sie für immer.'),
        const SizedBox(height: 12),
        for (final s in fire.trophies)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 68,
                  child: CustomPaint(
                    painter: TrophyPainter(s.index, won: fire.hasTrophy(s)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        journey.content.text('fire', s.id),
                        style: text.titleMedium,
                      ),
                      Text(
                        '${_name(s)} ab ${weeksText(s.from)}, '
                        '+${s.goldPct}\u00A0%\u00A0Gold',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _rules(TextTheme text) => ComicPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('So zählt ein Tag', style: text.titleLarge),
        const IconLine(
          Icons.sports_martial_arts,
          'Ein Kampf, auch wenn du verlierst. Ein sofortiger Rückzug zählt '
          'nicht.',
        ),
        IconLine(
          Icons.directions_walk,
          'Oder ${formatSteps(fire.stepsPerDay)} Schritte an einem Tag.',
        ),
        const IconLine(
          Icons.accessibility_new,
          'Oder Dehnen vor der Kamera, an einem Tag pro Woche.',
        ),
        const IconLine(
          Icons.trending_down,
          'Verpasst du eine Woche ohne Holzscheit und ohne Pause, wird dein '
          'Feuer eine Stufe kleiner.',
        ),
      ],
    ),
  );
}
