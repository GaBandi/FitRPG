import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../training/audio/coach_audio.dart';
import '../training/camera/pose_source.dart';
import '../training/fight/fight_colors.dart';
import '../training/fight/fight_hud.dart';
import '../training/fight/fight_painters.dart';
import '../training/fight/fight_session.dart' show sightHint;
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

class _MeasureScreenState extends ConsumerState<MeasureScreen> {
  late final PoseSource _source;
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

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _source = ref.read(poseSourceProvider)();
    _audio = ref.read(coachAudioProvider)();
    _frames = _source.frames.listen(
      _onFrame,
      onError: (Object e) => setState(
        () => _error = e is PoseSourceException
            ? e.message
            : 'Die Kamera ist abgebrochen.',
      ),
    );
    unawaited(_audio.start());
    unawaited(_open());
  }

  Future<void> _open({String? cameraId}) async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      final settings = await ref.read(trainingSettingsProvider.future);
      await _source.open(cameraId: cameraId ?? settings.cameraId);
      if (mounted) setState(() => _ready = true);
    } on PoseSourceException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _switchCamera() async {
    final cameras = _source.cameras;
    final now = cameras.indexWhere((c) => c.id == _source.cameraId);
    final next = cameras[(now + 1) % cameras.length].id;
    await _open(cameraId: next);
    if (!mounted || _error != null) return;
    await ref.read(trainingSettingsProvider.notifier).save(cameraId: next);
  }

  @override
  void dispose() {
    unawaited(_frames?.cancel());
    unawaited(_source.close());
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
          ..say('Los. Langsam runter, langsam hoch.');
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
            ..say('Tiefer');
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
    _audio.follow(tracker.p, active: _session.repStartMs != null);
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
      sightHint(widget.exercise, _session.tracker.problem, _frame.pose);

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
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
          _ => _view(),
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
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: _source.aspect,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _source.buildPreview(),
                      if (!measuring)
                        CustomPaint(
                          painter: OutlinePainter(
                            good: _session.tracker.visible,
                          ),
                        ),
                      CustomPaint(
                        painter: SkeletonPainter(
                          pose: _frame.pose,
                          depth: _session.tracker.p,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              measuring
                                  ? '${_session.left.ceil()} s'
                                  : 'Einstiegstest',
                              style: style.copyWith(
                                fontSize: measuring ? 56 : 26,
                                height: 1,
                              ),
                            ),
                          ),
                          if (!measuring && _source.cameras.length > 1)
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
                          style: style.copyWith(
                            fontSize: 150,
                            color: FightColors.gold,
                          ),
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
                                '${_session.reps.length} ${widget.exercise.plural}',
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
            ],
          ),
        ),
        ColoredBox(
          color: FightColors.panel,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 130,
              width: double.infinity,
              child: CustomPaint(
                painter: TrackPainter(
                  nowMs: _frame.ms,
                  trace: _trace,
                  marks: const [],
                  repStartMs: _session.repStartMs,
                  exercise: widget.exercise,
                  showTarget: measuring && !_session.paused,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
