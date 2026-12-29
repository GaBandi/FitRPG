import 'package:material_ui/material_ui.dart';

import '../../../core/comic.dart';
import 'enemy_art.dart';
import 'fight_colors.dart';
import 'fight_session.dart';

class FightResultView extends StatelessWidget {
  const FightResultView({
    super.key,
    required this.session,
    required this.enemyName,
    required this.onAgain,
    required this.onDone,
    this.reward,
  });

  final FightSession session;
  final String enemyName;
  final VoidCallback? onAgain;
  final VoidCallback onDone;

  /// Was der Kampf eingebracht hat, nur im Abenteuer.
  final Widget? reward;

  @override
  Widget build(BuildContext context) {
    final fight = session.fight, reps = session.reps;
    final left = (fight.enemyLifeNextTime / fight.enemyMaxLife * 100).round();
    final misses = session.misses;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SizedBox(
            height: 150,
            child: EnemyArt(session.enemy.id, beaten: session.won),
          ),
          const SizedBox(height: 12),
          Text(
            session.won ? 'Sieg!' : 'Rückzug',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: session.won ? FightColors.gold : FightColors.text,
              fontFamily: displayFont,
              fontSize: 64,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            session.won
                ? '$enemyName ist besiegt.'
                : '$enemyName startet beim nächsten Versuch mit $left % Leben.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: FightColors.muted, fontSize: 17),
          ),
          if (reward case final reward?) ...[
            const SizedBox(height: 20),
            reward,
          ],
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _Stat(
                session.switchTo == null
                    ? session.exercise.plural
                    : 'Wiederholungen',
                '${reps.length}',
              ),
              _Stat('Note im Schnitt', '${fight.averageGrade.round()}'),
              _Stat('Schaden', '${session.damageDealt.round()}'),
              _Stat('Beste Kombo', '+${session.bestComboPct.round()} %'),
            ],
          ),
          if (misses > 0) ...[
            const SizedBox(height: 12),
            Text(
              'Zu flach und nicht gezählt: $misses',
              style: const TextStyle(color: FightColors.muted),
            ),
          ],
          const SizedBox(height: 24),
          for (final (i, rep) in reps.indexed) _RepRow(i + 1, rep),
          const SizedBox(height: 24),
          if (onAgain == null)
            FilledButton(onPressed: onDone, child: const Text('Weiter'))
          else ...[
            FilledButton(onPressed: onAgain, child: const Text('Noch einmal')),
            TextButton(onPressed: onDone, child: const Text('Fertig')),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label, value;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: .48,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FightColors.panel,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: FightColors.muted)),
          Text(
            value,
            style: const TextStyle(
              color: FightColors.text,
              fontFamily: displayFont,
              fontSize: 36,
              height: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class _RepRow extends StatelessWidget {
  const _RepRow(this.number, this.rep);

  final int number;
  final ScoredRep rep;

  @override
  Widget build(BuildContext context) {
    final seconds = rep.seconds.toStringAsFixed(1).replaceAll('.', ',');
    const style = TextStyle(color: FightColors.text, fontSize: 16);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('$number', style: style)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: rep.grade / 100,
                minHeight: 12,
                color: FightColors.tier(rep.tier),
                backgroundColor: FightColors.panel,
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              '${rep.grade}',
              textAlign: TextAlign.end,
              style: style.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(
            width: 60,
            child: Text('$seconds s', textAlign: TextAlign.end, style: style),
          ),
        ],
      ),
    );
  }
}
