import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/fight/fight_colors.dart';
import 'raid_boss.dart';
import 'raid_link.dart';

/// Feste Farbe je Platz, damit man seine Leute im Kampf wiederfindet.
const _colors = [
  FightColors.gold,
  FightColors.moss,
  Color(0xFF5AB4E8),
  Color(0xFFE88AC2),
  Color(0xFFB79BF0),
];
Color raidColor(int nr) => _colors[(nr - 1) % _colors.length];

String raidName(RaidPlayer p, {required int? you}) =>
    p.nr == you && p.name != 'Du' ? '${p.name} (du)' : p.name;

List<RaidPlayer> _ranking(RaidState state) =>
    [...state.players]..sort((a, b) => b.damage.compareTo(a.damage));

/// Die Mitstreiter klein neben dem Boss. Wer trifft, leuchtet kurz auf.
class RaidTeam extends StatelessWidget {
  const RaidTeam(this.raid, {super.key, this.wide = false});

  final RaidLink raid;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final state = raid.state;
    if (state == null) return const SizedBox();
    final chips = [
      for (final p in state.players)
        if (p.nr != state.you) _Mate(p, struck: state.hitBy == p.nr),
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: wide ? Alignment.bottomRight : Alignment.topLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          if (!raid.connected)
            const Text(
              'Verbinde neu …',
              style: TextStyle(
                color: FightColors.gold,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (wide)
            for (var i = 0; i < chips.length; i += 2)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: chips.skip(i).take(2).toList(),
              )
          else
            ...chips,
        ],
      ),
    );
  }
}

class _Mate extends StatelessWidget {
  const _Mate(this.player, {required this.struck});

  final RaidPlayer player;
  final bool struck;

  @override
  Widget build(BuildContext context) {
    final color = raidColor(player.nr);
    return Opacity(
      opacity: player.online ? 1 : .45,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 172,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: struck
              ? Color.lerp(FightColors.panel, color, .55)
              : FightColors.panel.withValues(alpha: .85),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: FightColors.text, fontSize: 15),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              player.online ? '${player.damage.round()}' : 'weg',
              style: const TextStyle(
                color: FightColors.text,
                fontFamily: displayFont,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wer wie viel Schaden gemacht hat, die meisten zuerst.
class RaidBoard extends StatelessWidget {
  const RaidBoard(this.state, {super.key, this.brief = false});

  final RaidState state;

  /// In der Pause ohne Einzelheiten, damit man es von weitem lesen kann.
  final bool brief;

  @override
  Widget build(BuildContext context) {
    final ranking = _ranking(state);
    final most = ranking.firstOrNull?.damage ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FightColors.panel.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          for (final p in ranking)
            Column(
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        raidName(p, you: state.you),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: FightColors.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${p.damage.round()} Schaden',
                      style: const TextStyle(
                        color: FightColors.text,
                        fontFamily: displayFont,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: most == 0 ? 0 : p.damage / most,
                    minHeight: 8,
                    color: raidColor(p.nr),
                    backgroundColor: FightColors.night,
                  ),
                ),
                if (!brief)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${p.reps} Wiederholungen, im Schnitt Note ${p.grade}',
                      style: const TextStyle(
                        color: FightColors.muted,
                        fontSize: 14,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Ausgang eines Raids mit dem Anteil jedes Mitstreiters.
class RaidResult extends StatelessWidget {
  const RaidResult(this.state, {super.key});

  final RaidState state;

  @override
  Widget build(BuildContext context) {
    final won = state.phase == RaidPhase.won;
    final left = (state.life / state.max * 100).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          won ? 'Gemeinsam geschafft!' : 'Diesmal nicht',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: displayFont,
            color: won ? FightColors.gold : FightColors.blood,
            fontSize: 40,
            height: 1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
          child: Text(
            won
                ? '$raidBossName ist besiegt.'
                : '$raidBossName hat noch $left % Leben. Holt euch Verstärkung '
                      'oder versucht es gleich noch einmal.',
          ),
        ),
        const SizedBox(height: 20),
        RaidBoard(state),
      ],
    );
  }
}
