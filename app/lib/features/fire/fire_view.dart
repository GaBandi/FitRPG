import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import 'fire_painters.dart';
import 'fire_screen.dart';

String weeksText(int weeks) => weeks == 1 ? '1 Woche' : '$weeks Wochen';

String daysText(int days) => days == 1 ? '1 Tag' : '$days Tage';

/// Was diese Woche noch fehlt, in einem Satz.
String weekStatus(WeekFire fire, String today) {
  if (fire.paused) return 'Pause. Dein Streak bleibt stehen.';
  final done = fire.activeDays(today), target = fire.target(today);
  if (fire.isDone(today)) return 'Woche geschafft!';
  return '$done von $target aktiven Tagen';
}

/// Das Feuer mit Stand der Woche. Antippen öffnet [FireScreen].
class FirePanel extends StatelessWidget {
  const FirePanel(this.journey, this.today, {super.key});

  final Journey journey;
  final String today;

  @override
  Widget build(BuildContext context) {
    final fire = journey.fire, text = Theme.of(context).textTheme;
    final chosen = fire.goal != null;
    return ComicPanel(
      color: ComicColors.amber,
      padding: const EdgeInsets.all(12),
      onTap: () => unawaited(
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const FireScreen())),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 64,
            child: CustomPaint(
              painter: FirePainter(fire.stage?.index, frozen: fire.paused),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fire.streak > 0
                      ? '${weeksText(fire.streak)} Streak'
                      : 'Dein Feuer',
                  style: text.titleLarge,
                ),
                Text(
                  chosen
                      ? weekStatus(fire, today)
                      : 'Wähle ein Wochenziel und zünde es an.',
                ),
                if (chosen) ...[
                  const SizedBox(height: 8),
                  WeekDots(fire, today),
                ],
                for (final news in fire.news.reversed.take(1)) ...[
                  const SizedBox(height: 8),
                  Text(
                    newsText(news),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

String newsText(FireNews news) => switch (news) {
  FireNews.saved => 'Ein Holzscheit hat deinen Streak gerettet.',
  FireNews.fell => 'Dein Feuer ist eine Stufe kleiner geworden.',
  FireNews.out => 'Dein Feuer ist ausgegangen. Zünde es neu an!',
};

/// Montag bis Sonntag, aktive Tage leuchten.
class WeekDots extends StatelessWidget {
  const WeekDots(this.fire, this.today, {super.key, this.size = 26});

  final WeekFire fire;
  final String today;
  final double size;

  static const _names = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.parse(today).weekday - 1;
    return Semantics(
      label:
          'Aktive Tage diese Woche: '
          '${[for (final (i, on) in fire.week(today).indexed)
            if (on) _names[i]].join(', ')}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            for (final (i, on) in fire.week(today).indexed)
              Container(
                width: size,
                height: size,
                margin: const EdgeInsets.only(right: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? ComicColors.yellow : ComicColors.ink,
                  border: Border.all(
                    color: i == now ? ComicColors.text : ComicColors.line,
                    width: 2,
                  ),
                ),
                child: Text(
                  _names[i],
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: size * .4,
                    fontWeight: FontWeight.w900,
                    color: on ? ComicColors.ink : ComicColors.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Nach einem Kampf: Hat er den heutigen Tag aktiv gemacht?
class WeekNews extends StatelessWidget {
  const WeekNews(this.before, this.after, this.today, {super.key});

  final Journey before, after;
  final String today;

  @override
  Widget build(BuildContext context) {
    final fire = after.fire;
    final isNew = fire.activeDays(today) > before.fire.activeDays(today);
    if (fire.goal == null || fire.paused || !isNew) {
      return const SizedBox.shrink();
    }
    final finished = fire.isDone(today) && !before.fire.isDone(today);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ComicPanel(
        color: ComicColors.amber,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 56,
              child: CustomPaint(painter: FirePainter(fire.stage?.index)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                finished
                    ? 'Wochenziel geschafft! Dein Streak: '
                          '${weeksText(fire.streak)}. Eine Truhe wartet auf '
                          'dich.'
                    : 'Aktiver Tag! ${weekStatus(fire, today)}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
