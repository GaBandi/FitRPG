import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/comic.dart';
import '../../raid/raid_boss.dart';
import '../../raid/raid_link.dart';
import '../../raid/raid_team.dart';
import '../audio/coach_audio.dart';
import '../audio/tone_picker.dart';
import '../camera/pose_source.dart';
import '../motion/exercise.dart';
import '../motion/pose.dart';
import '../training_settings.dart';
import 'camera_stage.dart';
import 'enemy_art.dart';
import 'fight_colors.dart';
import 'fight_hud.dart';
import 'fight_painters.dart';
import 'fight_result.dart';
import 'fight_session.dart';
import 'pacer.dart';

/// Womit ein Kampf im Abenteuer beginnt.
class FightSetup {
  const FightSetup({
    required this.share,
    required this.gear,
    required this.level,
    this.onEnded,
    this.enemyLife,
    this.heroMode = false,
    this.eased = false,
    this.switchTo,
    this.weakened = 0,
    this.cheer,
    this.raid,
  });

  final double share;
  final List<Item> gear;
  final int level;

  /// Restleben eines schon verwundeten Gegners.
  final double? enemyLife;
  final bool heroMode;

  /// Die Macke des Gegners ist abgeschwächt.
  final bool eased;

  /// Andere Übung in der Wechselphase eines Bosses. Ohne sie wechselt dort
  /// das Tempo.
  final ({Exercise exercise, double share})? switchTo;

  /// So viele Bossphasen sind durch Hinweise abgeschwächt.
  final int weakened;

  /// Der Trainingspartner, zu sehen in den Pausen.
  final Widget? cheer;

  /// Gemeinsamer Kampf mit anderen.
  final RaidLink? raid;

  /// Verbucht den Kampf genau einmal und liefert die Anzeige der Beute.
  final Future<Widget> Function(FightSession session)? onEnded;
}

/// Ein Kampf vor der Kamera, vom Aufstellen bis zum Ergebnis.
class FightScreen extends ConsumerStatefulWidget {
  const FightScreen({
    super.key,
    required this.rules,
    required this.enemy,
    required this.exercise,
    this.setup,
  });

  final WorldRules rules;
  final Enemy enemy;
  final Exercise exercise;

  /// Ohne [setup] ist es ein freies Training ohne Beute.
  final FightSetup? setup;

  @override
  ConsumerState<FightScreen> createState() => _FightScreenState();
}

class _FightScreenState extends ConsumerState<FightScreen>
    with TickerProviderStateMixin, PhoneTurn {
  @override
  late final PoseSource source;
  @override
  Exercise get exercise => _session.exercise;

  late final CoachAudio _audio;
  late final FightCoach _coach;
  late FightSession _session;
  StreamSubscription<PoseFrame>? _frames;

  /// Zeigt nach dem Ergebnis an, wie viel Leben dem Gegner noch bleibt.
  double? _enemyLifeNextTime;

  Future<Widget>? _reward;

  late final RaidLink? _raid = widget.setup?.raid;

  /// Stand beim Ende des Raids. Die anderen dürfen schon weiterspielen.
  RaidState? _raidResult;

  bool _ready = false;
  String? _error;
  PoseFrame _frame = const PoseFrame(0, null);
  final List<TracePoint> _trace = [];
  final List<TraceMark> _marks = [];
  final _pacer = Pacer();
  FightFlash? _flash;

  /// Wucht des letzten Treffers.
  double _power = 0;

  /// Der letzte Angriff wurde abgewehrt.
  bool _blocked = false;
  Timer? _flashTimer;

  late final _hurt = _pulse(700),
      _mock = _pulse(900),
      _attack = _pulse(900),
      _heroHurt = _pulse(500);

  AnimationController _pulse(int ms) => AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ms),
  );

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    source = ref.read(poseSourceProvider)();
    _audio = ref.read(coachAudioProvider)();
    _coach = FightCoach(
      _audio,
      _raid != null
          ? raidBossName
          : widget.rules.content.name('enemies', widget.enemy.id),
    );
    _session = _newSession();
    _raid?.addListener(_onRaid);
    _frames = source.frames.listen(
      _onFrame,
      onError: (Object e) => setState(() => _error = _message(e)),
    );
    unawaited(startCoach(ref, _audio));
    unawaited(_open());
    unawaited(_loadActionImages());
  }

  /// Eigene Bilder für Angriff und Treffer gleich laden, sonst fehlen sie beim
  /// ersten Mal.
  Future<void> _loadActionImages() async {
    final images = await ref.read(enemyImagesProvider.future);
    for (final path in actionImages(images, widget.enemy.id)) {
      if (mounted) unawaited(precacheImage(AssetImage(path), context));
    }
  }

  FightSession _newSession() {
    if (widget.setup case final setup?) {
      return FightSession(
        rules: widget.rules,
        enemy: widget.enemy,
        exercise: widget.exercise,
        share: setup.share,
        switchTo: setup.switchTo,
        weakened: setup.weakened,
        gear: setup.gear,
        level: setup.level,
        enemyLife: setup.enemyLife,
        heroMode: setup.heroMode,
        eased: setup.eased,
        raid: setup.raid,
      );
    }
    final content = widget.rules.content;
    return FightSession(
      rules: widget.rules,
      enemy: widget.enemy,
      exercise: widget.exercise,
      share:
          (ref.read(trainingSettingsProvider).value ?? const TrainingSettings())
              .intensity
              .share,
      gear: [for (final id in content.startItems) content.items[id]!],
      enemyLife: _enemyLifeNextTime,
    );
  }

  Future<void> _open({String? cameraId}) async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      await source.open(
        cameraId:
            cameraId ?? ref.read(trainingSettingsProvider).value?.cameraId,
      );
      if (!mounted) return;
      setState(() => _ready = true);
      // Erst mit laufender Kamera, sonst beginnt der Raid ohne dich.
      _raid?.ready(on: true);
    } on PoseSourceException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  static String _message(Object e) =>
      e is PoseSourceException ? e.message : 'Die Kamera ist abgebrochen.';

  Future<void> _switchCamera() async {
    final cameras = source.cameras;
    if (cameras.length < 2) return;
    final now = cameras.indexWhere((c) => c.id == source.cameraId);
    final next = cameras[(now + 1) % cameras.length];
    await _open(cameraId: next.id);
    if (!mounted || _error != null) return;
    await ref.read(trainingSettingsProvider.notifier).save(cameraId: next.id);
  }

  /// Neues von den anderen.
  void _onRaid() {
    final raid = _raid!, state = raid.state;
    if (!mounted || _raidResult != null) return;
    // Der Raidbildschirm darunter erklärt, was los ist.
    if (raid.problem != null) return Navigator.of(context).pop();
    setState(() {
      if (state?.phase case RaidPhase.won || RaidPhase.lost) {
        _raidResult = state;
        _coach.onEvent(_session.finishRaid());
      } else if (state?.hitBy case final nr? when nr != state!.you) {
        if (!_hurt.isAnimating) {
          _power = .2;
          _hurt.reverse(from: .5);
        }
      }
    });
  }

  @override
  void dispose() {
    _raid
      ?..removeListener(_onRaid)
      ..ready(on: false);
    _frames?.cancel();
    _flashTimer?.cancel();
    for (final c in [_hurt, _mock, _attack, _heroHurt]) {
      c.dispose();
    }
    unawaited(source.close());
    unawaited(_audio.stop());
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  void _onFrame(PoseFrame frame) {
    if (!mounted || _session.phase == FightPhase.finished) return;
    _frame = frame;
    final tracker = _session.tracker;
    final events = _session.onFrame(frame);
    for (final event in events) {
      _coach.onEvent(event);
      _show(event);
    }
    final searching = _session.phase == FightPhase.setup || _session.paused;
    if (searching && !tracker.visible) {
      _coach.onHint(_hint(frame), frame.ms);
    }
    final moving =
        _session.switchTo != null &&
        (_session.paused || _session.phase == FightPhase.rest);
    if (_session.phase == FightPhase.setup || moving) checkTurn(frame);
    _pacer
        .update(
          frame.ms,
          running: _session.phase == FightPhase.round && !_session.paused,
          repStartMs: _session.repStartMs,
          depth: tracker.p,
          brisk: _session.fight.wantsBrisk,
          upFirst: exercise.upFirst,
        )
        .forEach(_audio.play);
    _trace
      ..add((ms: frame.ms, depth: tracker.visible ? tracker.p : null))
      ..removeWhere((p) => frame.ms - p.ms > 5000);
    _marks.removeWhere((m) => frame.ms - m.ms > 5000);
    setState(() {});
  }

  String _hint(PoseFrame frame) =>
      sightHint(exercise, _session.tracker.problem, frame.pose);

  void _show(FightEvent event) {
    switch (event) {
      case HeroHit(:final rep):
        final color = rep.bounced
            ? FightColors.muted
            : FightColors.tier(rep.tier);
        if (rep.bounced) {
          _mock.reverse(from: 1);
        } else {
          _power = switch (rep.tier) {
            'perfect' => 1,
            'strong' => .7,
            'good' => .45,
            _ => .25,
          };
          _hurt.reverse(from: 1);
        }
        _marks.add((ms: _frame.ms, label: '${rep.grade}', color: color));
        _flashFor(
          FightFlash(
            rep.bounced
                ? 'Abgeprallt'
                : widget.rules.content.label('tiers', rep.tier),
            '${rep.damage.round()} Schaden',
            rep.hint,
            color,
          ),
        );
      case HeroMissed():
        _mock.reverse(from: 1);
        _marks.add((
          ms: _frame.ms,
          label: 'zu flach',
          color: FightColors.muted,
        ));
        _flashFor(
          FightFlash('Zu flach', null, exercise.furtherHint, FightColors.muted),
        );
      case EnemyAttacked(:final damage, :final blocked, :final reflected):
        _blocked = blocked;
        _attack.reverse(from: 1);
        if (!blocked) _heroHurt.reverse(from: 1);
        if (_flash == null || !blocked) {
          _flashFor(
            blocked
                ? FightFlash(
                    'Abgewehrt',
                    reflected > 0
                        ? '${reflected.round()} Schaden zurück'
                        : null,
                    null,
                    FightColors.moss,
                  )
                : FightFlash(
                    'Getroffen',
                    '${damage.round()} Leben verloren',
                    'Gute Wiederholungen wehren Angriffe ab',
                    FightColors.blood,
                  ),
          );
        }
      case FightEnded():
        _finish();
      case RoundEnded(:final next):
        if (next == null) break;
        turnForExercise();
        _trace.clear();
        _marks.clear();
      case RoundStarted():
        _trace.clear();
        _marks.clear();
      default:
        break;
    }
  }

  void _flashFor(FightFlash flash) {
    _flashTimer?.cancel();
    _flash = flash;
    _flashTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  void _finish() {
    _enemyLifeNextTime = _session.won ? null : _session.fight.enemyLifeNextTime;
    _reward = widget.setup?.onEnded?.call(_session);
  }

  void _retreat() {
    if (_raid != null || _session.reps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _session.retreat();
      _finish();
    });
  }

  void _again() => setState(() {
    _session = _newSession();
    _trace.clear();
    _marks.clear();
    _flash = null;
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        fontFamily: 'Barlow',
        filledButtonTheme: comicTheme().filledButtonTheme,
        colorScheme: ColorScheme.fromSeed(
          seedColor: FightColors.moss,
          brightness: Brightness.dark,
          surface: FightColors.night,
        ),
      ),
      child: Scaffold(
        backgroundColor: FightColors.night,
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: switch ((_session.phase, _error, _ready)) {
            (FightPhase.finished, _, _) when _raidResult != null => SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  RaidResult(_raidResult!),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Weiter'),
                  ),
                ],
              ),
            ),
            (FightPhase.finished, _, _) => FightResultView(
              session: _session,
              enemyName: _coach.enemyName,
              onAgain: widget.setup == null ? _again : null,
              reward: _reward == null ? null : _RewardSlot(_reward!),
              onDone: () => Navigator.of(context).pop(),
            ),
            (_, final error?, _) => FightNotice(
              text: error,
              onRetry: _open,
              onClose: () => Navigator.of(context).pop(),
            ),
            (_, _, false) => const FightNotice(text: 'Kamera startet …'),
            _ => turned(_arena()),
          },
        ),
      ),
    );
  }

  Widget _arena() {
    final phase = _session.phase;
    final setup =
        phase == FightPhase.setup ||
        phase == FightPhase.countdown ||
        phase == FightPhase.rest && _session.switched;
    return CameraStage(
      source: source,
      exercise: exercise,
      pose: _frame.pose,
      depth: _session.tracker.p,
      outline: setup ? _session.tracker.visible : null,
      duel: FightHud.isDuel(_session),
      overlay: AnimatedBuilder(
        animation: Listenable.merge([_hurt, _mock, _attack, _heroHurt]),
        builder: (context, _) => FightHud(
          session: _session,
          enemyName: _coach.enemyName,
          hint: _hint(_frame),
          flash: _flash,
          cheer: widget.setup?.cheer,
          raid: _raid,
          hurt: _hurt.value,
          attack: _attack.value,
          blocked: _blocked,
          power: _power,
          mock: _mock.value,
          time: _frame.ms / 1000,
          aspect: source.aspect,
          heroHurt: _heroHurt.value,
          onClose: _retreat,
          onTurn: canTurn ? turnPhone : null,
          onSwitchCamera: source.cameras.length > 1 ? _switchCamera : null,
          onSkipRest: () => setState(_session.skipRest),
        ),
      ),
      track: TrackPainter(
        nowMs: _frame.ms,
        trace: _trace,
        marks: _marks,
        pacer: _pacer,
        exercise: exercise,
      ),
    );
  }
}

class _RewardSlot extends StatelessWidget {
  const _RewardSlot(this.reward);

  final Future<Widget> reward;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: reward,
    builder: (_, result) =>
        result.data ??
        (result.hasError
            ? const Text(
                'Der Kampf ließ sich nicht speichern.',
                textAlign: TextAlign.center,
                style: TextStyle(color: FightColors.blood, fontSize: 17),
              )
            : const Center(child: CircularProgressIndicator())),
  );
}
