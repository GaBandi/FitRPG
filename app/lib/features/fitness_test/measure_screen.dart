import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/audio/coach_audio.dart';
import '../training/audio/tone_picker.dart';
import '../training/camera/pose_source.dart';
import '../training/fight/camera_stage.dart';
import '../training/fight/fight_colors.dart';
import '../training/fight/fight_hud.dart';
import '../training/fight/fight_painters.dart';
import '../training/fight/fight_session.dart' show sightHint;
import '../training/fight/pacer.dart';
import '../training/motion/exercise.dart';
import '../training/motion/pose.dart';
import '../training/motion/rep_tracker.dart';
import '../training/training_settings.dart';
import 'measure_session.dart';

/// Die Messung vor der Kamera. Liefert beim Schließen die Dauer jeder gültigen
/// Wiederholung oder `null`, wenn abgebrochen wurde.
class MeasureScreen extends ConsumerStatefulWidget {
  const MeasureScreen({
    super.key,
    required this.exercise,
    required this.seconds,
  });

  final Exercise exercise;
  final int seconds;

  @override
  ConsumerState<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends ConsumerState<MeasureScreen> with PhoneTurn {
  @override
  late final PoseSource source;
  @override
  Exercise get exercise => widget.exercise;

  late final CoachAudio _audio;
  late final _session = MeasureSession(
    widget.exercise,
    seconds: widget.seconds,
  );
  StreamSubscription<PoseFrame>? _frames;
  bool _ready = false, _closed = false;
  String? _error, _lastHint;
  double _lastHintMs = double.negativeInfinity;
  PoseFrame _frame = const PoseFrame(0, null);
  final List<TracePoint> _trace = [];
  final _pacer = Pacer();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    source = ref.read(poseSourceProvider)();
    _audio = ref.read(coachAudioProvider)();
    _frames = source.frames.listen(
      _onFrame,
      onError: (Object e) => setState(
        () => _error = e is PoseSourceException
            ? e.message
            : 'Die Kamera ist abgebrochen.',
      ),
    );
    unawaited(startCoach(ref, _audio));
    unawaited(_open());
  }

  Future<void> _open({String? cameraId}) async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      final settings = await ref.read(trainingSettingsProvider.future);
      await source.open(cameraId: cameraId ?? settings.cameraId);
      if (mounted) setState(() => _ready = true);
    } on PoseSourceException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _switchCamera() async {
    final cameras = source.cameras;
    final now = cameras.indexWhere((c) => c.id == source.cameraId);
    final next = cameras[(now + 1) % cameras.length].id;
    await _open(cameraId: next);
    if (!mounted || _error != null) return;
    await ref.read(trainingSettingsProvider.notifier).save(cameraId: next);
  }

  @override
  void dispose() {
    unawaited(_frames?.cancel());
    unawaited(source.close());
    unawaited(_audio.stop());
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  void _onFrame(PoseFrame frame) {
    if (!mounted || _closed) return;
    _frame = frame;
    final before = _session.phase, leftBefore = _session.left.ceil();
    final events = _session.onFrame(frame);
    final tracker = _session.tracker;
    final phase = _session.phase, left = _session.left.ceil();
    if (phase == MeasurePhase.countdown &&
        (before != phase || left < leftBefore) &&
        left > 0) {
      _audio
        ..play(Cue.tick)
        ..say('$left');
    }
    if (phase == MeasurePhase.measuring) {
      if (before != phase) {
        _audio
          ..play(Cue.go)
          ..say('Los. ${exercise.moveCall}');
      } else if (left == 10 && leftBefore > 10) {
        _audio
          ..play(Cue.tick)
          ..say('Noch 10 Sekunden');
      }
    }
    for (final event in events) {
      switch (event) {
        case RepCompleted():
          _audio.play(Cue.good);
        case RepTooShallow():
          _audio
            ..play(Cue.miss)
            ..say(exercise.furtherCall);
        case TrackerLost():
          _audio.play(Cue.paused);
        case TrackerReady() || RepStarted():
          break;
      }
    }
    if (!tracker.visible && (phase == MeasurePhase.setup || _session.paused)) {
      final hint = _hint;
      if (frame.ms - _lastHintMs >= (hint == _lastHint ? 8000 : 2500)) {
        _lastHint = hint;
        _lastHintMs = frame.ms;
        _audio.say(hint);
      }
    }
    if (phase == MeasurePhase.setup) checkTurn(frame);
    _pacer
        .update(
          frame.ms,
          running: phase == MeasurePhase.measuring && !_session.paused,
          repStartMs: _session.repStartMs,
          depth: tracker.p,
          upFirst: exercise.upFirst,
        )
        .forEach(_audio.play);
    _trace
      ..add((ms: frame.ms, depth: tracker.visible ? tracker.p : null))
      ..removeWhere((p) => frame.ms - p.ms > 5000);
    if (phase == MeasurePhase.done) {
      _audio
        ..play(Cue.win)
        ..say('Fertig.');
      _finish();
      return;
    }
    setState(() {});
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop(_session.reps);
  }

  String get _hint =>
      sightHint(exercise, _session.tracker.problem, _frame.pose);

  @override
  Widget build(BuildContext context) => Theme(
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
        child: switch ((_error, _ready)) {
          (final error?, _) => FightNotice(
            text: error,
            onRetry: _open,
            onClose: () => Navigator.of(context).pop(),
          ),
          (_, false) => const FightNotice(text: 'Kamera startet …'),
          _ => turned(_view()),
        },
      ),
    ),
  );

  Widget _view() {
    final phase = _session.phase;
    final measuring = phase == MeasurePhase.measuring;
    const shadow = [Shadow(blurRadius: 12, color: Color(0xCC000000))];
    const style = TextStyle(
      color: FightColors.text,
      fontWeight: FontWeight.w800,
      shadows: shadow,
    );
    return CameraStage(
      source: source,
      exercise: exercise,
      pose: _frame.pose,
      depth: _session.tracker.p,
      outline: measuring ? null : _session.tracker.visible,
      overlay: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      measuring ? '${_session.left.ceil()} s' : 'Einstiegstest',
                      style: style.copyWith(
                        fontSize: measuring ? 56 : 26,
                        height: 1,
                      ),
                    ),
                  ),
                  if (!measuring && canTurn)
                    IconButton(
                      tooltip: 'Handy drehen',
                      color: FightColors.text,
                      icon: const Icon(Icons.screen_rotation),
                      onPressed: turnPhone,
                    ),
                  if (!measuring && source.cameras.length > 1)
                    IconButton(
                      tooltip: 'Kamera wechseln',
                      color: FightColors.text,
                      icon: const Icon(Icons.cameraswitch_outlined),
                      onPressed: _switchCamera,
                    ),
                  IconButton(
                    tooltip: 'Abbrechen',
                    color: FightColors.text,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Spacer(),
              if (phase == MeasurePhase.countdown)
                Text(
                  '${_session.left.ceil()}',
                  style: style.copyWith(fontSize: 150, color: FightColors.gold),
                )
              else if (!measuring || _session.paused)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: FightColors.night.withValues(alpha: .88),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _hint,
                    textAlign: TextAlign.center,
                    style: style.copyWith(fontSize: 26),
                  ),
                ),
              if (measuring) ...[
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_session.reps.length} ${exercise.plural}',
                        style: style.copyWith(fontSize: 26),
                      ),
                    ),
                    FilledButton(
                      onPressed: _finish,
                      child: const Text('Ich höre auf'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      track: TrackPainter(
        nowMs: _frame.ms,
        trace: _trace,
        marks: const [],
        pacer: _pacer,
        exercise: exercise,
      ),
    );
  }
}
