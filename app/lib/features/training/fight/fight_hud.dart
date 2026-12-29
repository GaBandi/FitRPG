import 'package:material_ui/material_ui.dart';

import '../../../core/comic.dart';
import '../../../core/shield.dart';
import '../../raid/raid_link.dart';
import '../../raid/raid_team.dart';
import 'camera_stage.dart';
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
    this.raid,
    required this.hurt,
    required this.attack,
    required this.blocked,
    required this.power,
    required this.mock,
    required this.time,
    required this.aspect,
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

  /// Die Mitstreiter in einem Raid.
  final RaidLink? raid;
  final double hurt, attack, heroHurt;

  /// Der letzte Angriff ist an dir abgeprallt.
  final bool blocked;

  /// Wucht des letzten Treffers und Spott über eine, die nicht zählt.
  final double power, mock;

  /// Kamerazeit in Sekunden. An ihr hängt das Atmen, damit dafür kein eigener
  /// Takt neben der Erkennung läuft.
  final double time;

  /// Seitenverhältnis des Kamerabilds.
  final double aspect;
  final VoidCallback onClose;
  final VoidCallback? onTurn;
  final VoidCallback? onSwitchCamera;
  final VoidCallback onSkipRest;

  /// Beim Aufstellen zählt das große Kamerabild, danach der Gegner.
  static bool isDuel(FightSession session) =>
      session.phase != FightPhase.setup &&
      !(session.phase == FightPhase.rest && session.switched);

  // Die Schrift ist schon für zwei bis drei Meter Abstand gemacht.
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: isDuel(session)
        ? LayoutBuilder(builder: (context, box) => _duel(context, box.biggest))
        : _placing(context),
  );

  Widget _placing(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, .3, .82, 1],
        colors: [
          Color(0xE6101114),
          Color(0x00101114),
          Color(0x00101114),
          Color(0xB3101114),
        ],
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(dimension: 72, child: _art()),
                const SizedBox(width: 8),
                Expanded(
                  child: _EnemyLife(session: session, name: enemyName),
                ),
                const SizedBox(width: 12),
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
                _CloseButton(onClose),
              ],
            ),
            Expanded(child: _fitted()),
            if (session.phase == FightPhase.rest) _HeroBar(session: session),
          ],
        ),
      ),
    ),
  );

  /// Holt in der letzten Sekunde vor dem Angriff aus.
  double get _windUp => session.phase != FightPhase.round || session.paused
      ? 0
      : (1 - session.fight.secondsToAttack / 1.1).clamp(0, 1);

  Widget _art([Offset toHero = const Offset(1, 0)]) => EnemyArt(
    session.enemy.id,
    hurt: hurt,
    attack: attack,
    windUp: attack > 0 ? 0 : _windUp,
    blocked: blocked,
    toHero: toHero,
    power: power,
    mock: mock,
    breath: time,
  );

  /// Du gegen den Gegner: Er steht groß neben oder über deinem Kamerabild.
  Widget _duel(BuildContext context, Size area) {
    final pad = MediaQuery.paddingOf(context);
    final picture = CameraStage.duelPicture(area, pad, aspect);
    final wide = area.width > area.height;
    const edge = CameraStage.edge;
    final left = pad.left + edge, right = area.width - pad.right - edge;
    final top = pad.top + 4;
    final floor = area.height - pad.bottom - edge - CameraStage.heroHeight;
    final enemy = wide
        ? Rect.fromLTRB(left, top + 78, picture.left - edge, floor)
        : Rect.fromLTWH(
            left,
            top,
            picture.top - top - 4,
            picture.top - top - 4,
          );
    final toHero = wide ? const Offset(1, 0) : const Offset(0, 1);
    final life = _EnemyLife(session: session, name: enemyName);
    final clock = _Clock(session: session, onClose: onClose);
    final call = session.phaseCall;
    return ColoredBox(
      color: FightColors.blood.withValues(alpha: heroHurt * .35),
      child: Stack(
        children: [
          if (wide) ...[
            Positioned.fromRect(
              rect: Rect.fromLTRB(left, top, picture.left - edge, enemy.top),
              child: life,
            ),
            Positioned.fromRect(
              rect: Rect.fromLTRB(picture.left, top, right, picture.top),
              child: clock,
            ),
          ] else
            Positioned.fromRect(
              rect: Rect.fromLTRB(enemy.right + 8, top, right, enemy.bottom),
              child: Column(
                children: [
                  SizedBox(height: CameraStage.topHeight, child: clock),
                  life,
                  if (raid case final raid?)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: RaidTeam(raid),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Positioned.fromRect(
            rect: picture,
            child: CustomPaint(
              painter: StrikePainter(
                attack: attack,
                blocked: blocked,
                toHero: toHero,
              ),
            ),
          ),
          // Springt beim Angriff bis über dein Bild.
          Positioned.fromRect(rect: enemy, child: _art(toHero)),
          Positioned.fromRect(
            rect: Rect.fromLTRB(
              wide ? picture.left : left,
              picture.top,
              right,
              floor,
            ),
            child: Column(
              children: [
                if (call != null && session.phase == FightPhase.round)
                  _phaseCall(call),
                Expanded(child: _fitted()),
              ],
            ),
          ),
          Positioned(
            left: left,
            right: area.width - right,
            bottom: pad.bottom + edge,
            child: Row(
              children: [
                Expanded(child: _HeroBar(session: session)),
                if (raid case final raid? when wide) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: CameraStage.heroHeight,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: RaidTeam(raid, wide: true),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _phaseCall(String call) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      call,
      style: const TextStyle(
        fontFamily: displayFont,
        color: FightColors.gold,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        shadows: _shadow,
      ),
    ),
  );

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

  String get _placingTitle {
    final raid = this.raid;
    if (raid == null) return 'Aufstellen';
    if (raid.clock != null) return 'Start in ${session.phaseLeft.ceil()} s';
    final here = [...?raid.state?.players.where((p) => p.online)];
    return here.length < 2
        ? 'Warte auf Mitstreiter'
        : 'Bereit: ${here.where((p) => p.ready).length} von ${here.length}';
  }

  Widget? _center() {
    switch (session.phase) {
      case FightPhase.setup:
        return _Card(title: _placingTitle, text: hint);
      case FightPhase.countdown:
        final name = session.phaseName(0);
        return _BigNumber(
          session.phaseLeft.ceil(),
          name == null ? 'Gleich geht es los' : 'Gleich kommt: $name',
        );
      case FightPhase.rest when session.counting:
        return const _Card(
          title: 'Zeit um',
          text: 'Die letzten Treffer zählen noch …',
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
                          '${session.fight.phase == null || session.exercise.id == session.switchTo?.exercise.id ? '' : rule}'
                    : rule,
              ),
              const SizedBox(height: 16),
            ],
            if (cheer case final cheer?) ...[cheer, const SizedBox(height: 16)],
            if (raid case final raid?)
              SizedBox(width: 340, child: RaidBoard(raid.state!, brief: true))
            else if (session.phaseLeft > 3)
              FilledButton(onPressed: onSkipRest, child: const Text('Weiter')),
          ],
        );
      case FightPhase.round when session.paused:
        return _Card(
          title: raid == null ? 'Pausiert' : 'Nicht im Bild',
          text: hint,
        );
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

class _EnemyLife extends StatelessWidget {
  const _EnemyLife({required this.session, required this.name});

  final FightSession session;
  final String name;

  @override
  Widget build(BuildContext context) {
    final fight = session.fight;
    final inRound = session.phase == FightPhase.round;
    final toAttack = 1 - fight.secondsToAttack / session.enemy.attackEverySec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 34,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              name,
              style: const TextStyle(
                fontFamily: displayFont,
                color: FightColors.text,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                shadows: _shadow,
              ),
            ),
          ),
        ),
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
    );
  }
}

/// Runde und Restzeit, daneben der Rückzug.
class _Clock extends StatelessWidget {
  const _Clock({required this.session, required this.onClose});

  final FightSession session;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: session.phase != FightPhase.round
            ? const SizedBox()
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Text(
                      '${session.fight.roundSecondsLeft.ceil()}',
                      style: const TextStyle(
                        fontFamily: displayFont,
                        color: FightColors.text,
                        fontSize: 48,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Runde ${session.roundNumber}/${session.enemy.rounds.length}',
                      style: const TextStyle(
                        color: FightColors.muted,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
      ),
      _CloseButton(onClose),
    ],
  );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Rückzug',
    color: FightColors.text,
    icon: const Icon(Icons.close),
    onPressed: onPressed,
  );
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
        ShieldBadge(
          child: Text(
            '${session.reps.length}',
            style: const TextStyle(
              fontFamily: displayFont,
              color: FightColors.text,
              fontSize: 48,
              height: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                combo > 0 ? 'Kombo +$combo %' : session.exercise.plural,
                style: TextStyle(
                  fontFamily: displayFont,
                  color: combo > 0 ? FightColors.up : FightColors.text,
                  fontSize: 24,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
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
          color: const Color(0xCC0B0C0E),
          borderRadius: BorderRadius.circular(6),
        ),
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 180),
          widthFactor: part,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(color, FightColors.text, .18)!,
                  Color.lerp(color, FightColors.night, .18)!,
                ],
              ),
              borderRadius: BorderRadius.circular(6),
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
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: displayFont,
            color: FightColors.up,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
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
          fontFamily: displayFont,
          color: FightColors.gold,
          fontSize: 170,
          height: 1,
          fontWeight: FontWeight.w800,
          shadows: _shadow,
        ),
      ),
      Text(
        caption,
        style: const TextStyle(
          fontFamily: displayFont,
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
              fontFamily: displayFont,
              color: flash.color,
              fontSize: 78,
              height: 1.1,
              fontWeight: FontWeight.w800,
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
