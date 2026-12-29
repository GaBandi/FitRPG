import 'package:material_ui/material_ui.dart';

import 'enemy_art.dart';
import 'fight_colors.dart';
import 'fight_session.dart';

/// Kurze große Meldung nach einer Wiederholung oder einem Angriff.
class FightFlash {
  const FightFlash(this.title, this.value, this.hint, this.color);

  final String title;
  final String? value;
  final String? hint;
  final Color color;
}

/// Alles, was im Kampf über dem Kamerabild liegt.
class FightHud extends StatelessWidget {
  const FightHud({
    super.key,
    required this.session,
    required this.enemyName,
    required this.hint,
    required this.flash,
    this.cheer,
    required this.hurt,
    required this.attack,
    required this.heroHurt,
    required this.onClose,
    required this.onTurn,
    required this.onSwitchCamera,
    required this.onSkipRest,
  });

  final FightSession session;
  final String enemyName;
  final String hint;
  final FightFlash? flash;

  /// Zuspruch in der Pause, `null` ohne Trainingspartner.
  final Widget? cheer;
  final double hurt, attack, heroHurt;
  final VoidCallback onClose;
  final VoidCallback? onTurn;
  final VoidCallback? onSwitchCamera;
  final VoidCallback onSkipRest;

  @override
  Widget build(BuildContext context) {
    final phase = session.phase;
    final setup = phase == FightPhase.setup || phase == FightPhase.countdown;
    // Die Schrift ist schon für zwei bis drei Meter Abstand gemacht.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FightColors.blood.withValues(alpha: heroHurt * .35),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .3, .82, 1],
            colors: [
              Color(0xE60D0B12),
              Color(0x000D0B12),
              Color(0x000D0B12),
              Color(0xB30D0B12),
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              children: [
                _EnemyBar(
                  session: session,
                  name: enemyName,
                  hurt: hurt,
                  attack: attack,
                  onClose: onClose,
                  onTurn: setup || session.switched ? onTurn : null,
                  onSwitchCamera: setup ? onSwitchCamera : null,
                ),
                if (session.phaseCall case final call?
                    when phase == FightPhase.round)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      call,
                      style: const TextStyle(
                        color: FightColors.gold,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        shadows: _shadow,
                      ),
                    ),
                  ),
                Expanded(child: _fitted()),
                if (!setup) _HeroBar(session: session),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Im Querformat ist wenig Höhe, dann wird die Mitte kleiner.
  Widget _fitted() {
    final phase = session.phase;
    return LayoutBuilder(
      builder: (_, box) => Align(
        alignment: phase == FightPhase.setup
            ? Alignment.bottomCenter
            // Meldungen weit oben, damit der Körper sichtbar bleibt.
            : phase == FightPhase.round && !session.paused
            ? const Alignment(0, -.75)
            : Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth,
            child: Center(heightFactor: 1, child: _center()),
          ),
        ),
      ),
    );
  }

  Widget? _center() {
    switch (session.phase) {
      case FightPhase.setup:
        return _Card(title: 'Aufstellen', text: hint);
      case FightPhase.countdown:
        final name = session.phaseName(0);
        return _BigNumber(
          session.phaseLeft.ceil(),
          name == null ? 'Gleich geht es los' : 'Gleich kommt: $name',
        );
      case FightPhase.rest:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BigNumber(
              session.phaseLeft.ceil(),
              'Pause vor Runde ${session.roundNumber}',
            ),
            const SizedBox(height: 16),
            if (session.phaseRule(session.fight.round) case final rule?) ...[
              _Card(
                title: session.phaseBroken
                    ? '${session.phaseName(session.fight.round - 1)} geschafft! '
                          'Jetzt: ${session.phaseName(session.fight.round)}'
                    : 'Jetzt: ${session.phaseName(session.fight.round)}',
                text: session.switched
                    ? '${session.exercise.plural}: '
                          '${session.exercise.landscape ? 'Handy quer auf den Boden' : 'Handy hochkant auf Hüfthöhe'}.\n'
                          // Beim Wechsel sagt die neue Übung schon alles.
                          '${session.exercise.id == session.switchTo?.exercise.id ? '' : rule}'
                    : rule,
              ),
              const SizedBox(height: 16),
            ],
            if (cheer case final cheer?) ...[cheer, const SizedBox(height: 16)],
            if (session.phaseLeft > 3)
              FilledButton(onPressed: onSkipRest, child: const Text('Weiter')),
          ],
        );
      case FightPhase.round when session.paused:
        return _Card(title: 'Pausiert', text: hint);
      case FightPhase.round:
        return switch (flash) {
          final flash? => _FlashText(flash),
          null => null,
        };
      case FightPhase.finished:
        return null;
    }
  }
}

const _shadow = [Shadow(blurRadius: 12, color: Color(0xCC000000))];

class _EnemyBar extends StatelessWidget {
  const _EnemyBar({
    required this.session,
    required this.name,
    required this.hurt,
    required this.attack,
    required this.onClose,
    required this.onTurn,
    required this.onSwitchCamera,
  });

  final FightSession session;
  final String name;
  final double hurt, attack;
  final VoidCallback onClose;
  final VoidCallback? onTurn;
  final VoidCallback? onSwitchCamera;

  @override
  Widget build(BuildContext context) {
    final fight = session.fight;
    final inRound = session.phase == FightPhase.round;
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final art = wide ? 72.0 : 104.0;
    final toAttack = 1 - fight.secondsToAttack / session.enemy.attackEverySec;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: art,
          height: art,
          child: EnemyArt(session.enemy.id, hurt: hurt, attack: attack),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: FightColors.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  shadows: _shadow,
                ),
              ),
              const SizedBox(height: 6),
              _Bar(
                value: fight.enemyLife / fight.enemyMaxLife,
                color: FightColors.blood,
                height: 20,
                label: 'Leben des Gegners',
              ),
              const SizedBox(height: 6),
              _Bar(
                value: inRound ? toAttack : 0,
                color: fight.blocking ? FightColors.moss : FightColors.gold,
                height: 7,
                label: 'Zeit bis zum Angriff',
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                if (onTurn != null)
                  IconButton(
                    tooltip: 'Handy drehen',
                    color: FightColors.text,
                    icon: const Icon(Icons.screen_rotation),
                    onPressed: onTurn,
                  ),
                if (onSwitchCamera != null)
                  IconButton(
                    tooltip: 'Kamera wechseln',
                    color: FightColors.text,
                    icon: const Icon(Icons.cameraswitch_outlined),
                    onPressed: onSwitchCamera,
                  ),
                IconButton(
                  tooltip: 'Rückzug',
                  color: FightColors.text,
                  icon: const Icon(Icons.close),
                  onPressed: onClose,
                ),
              ],
            ),
            if (inRound)
              Text(
                '${fight.roundSecondsLeft.ceil()}',
                style: TextStyle(
                  color: FightColors.text,
                  fontSize: wide ? 36 : 48,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  shadows: _shadow,
                ),
              ),
            if (inRound)
              Text(
                'Runde ${session.roundNumber}/${session.enemy.rounds.length}',
                style: const TextStyle(
                  color: FightColors.muted,
                  fontSize: 14,
                  shadows: _shadow,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HeroBar extends StatelessWidget {
  const _HeroBar({required this.session});

  final FightSession session;

  @override
  Widget build(BuildContext context) {
    final fight = session.fight;
    final combo = fight.comboPct.round();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '${session.reps.length}',
          style: const TextStyle(
            color: FightColors.text,
            fontSize: 56,
            height: 1,
            fontWeight: FontWeight.w800,
            shadows: _shadow,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                combo > 0 ? 'Kombo +$combo %' : session.exercise.plural,
                style: TextStyle(
                  color: combo > 0 ? FightColors.gold : FightColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  shadows: _shadow,
                ),
              ),
              const SizedBox(height: 6),
              _Bar(
                value: fight.life / fight.maxLife,
                color: FightColors.moss,
                height: 14,
                label: 'Dein Leben',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.value,
    required this.color,
    required this.height,
    required this.label,
  });

  final double value;
  final Color color;
  final double height;
  final String label;

  @override
  Widget build(BuildContext context) {
    final part = value.clamp(0.0, 1.0);
    return Semantics(
      label: label,
      value: '${(part * 100).round()} %',
      child: Container(
        height: height,
        width: double.infinity,
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xB3000000),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 180),
          widthFactor: part,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.text});

  final String title, text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: BoxDecoration(
      color: FightColors.night.withValues(alpha: .88),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: FightColors.line),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(color: FightColors.gold, fontSize: 18),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: FightColors.text,
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _BigNumber extends StatelessWidget {
  const _BigNumber(this.number, this.caption);

  final int number;
  final String caption;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$number',
        style: const TextStyle(
          color: FightColors.gold,
          fontSize: 150,
          height: 1,
          fontWeight: FontWeight.w900,
          shadows: _shadow,
        ),
      ),
      Text(
        caption,
        style: const TextStyle(
          color: FightColors.text,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          shadows: _shadow,
        ),
      ),
    ],
  );
}

class _FlashText extends StatelessWidget {
  const _FlashText(this.flash);

  final FightFlash flash;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ObjectKey(flash),
    tween: Tween(begin: .6, end: 1),
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOutBack,
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          child: Text(
            flash.title,
            style: TextStyle(
              color: flash.color,
              fontSize: 68,
              height: 1.1,
              fontWeight: FontWeight.w900,
              shadows: _shadow,
            ),
          ),
        ),
        for (final (text, size) in [(flash.value, 30.0), (flash.hint, 24.0)])
          if (text != null)
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: FightColors.text,
                fontSize: size,
                fontWeight: FontWeight.w700,
                shadows: _shadow,
              ),
            ),
      ],
    ),
  );
}

/// Lade- und Fehleranzeige, solange es kein Kamerabild gibt.
class FightNotice extends StatelessWidget {
  const FightNotice({
    super.key,
    required this.text,
    this.onRetry,
    this.onClose,
  });

  final String text;
  final VoidCallback? onRetry;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: FightColors.text, fontSize: 20),
          ),
          const SizedBox(height: 24),
          if (onRetry == null) const CircularProgressIndicator(),
          if (onRetry != null)
            FilledButton(
              onPressed: onRetry,
              child: const Text('Noch einmal versuchen'),
            ),
          if (onClose != null)
            TextButton(onPressed: onClose, child: const Text('Zurück')),
        ],
      ),
    ),
  );
}
