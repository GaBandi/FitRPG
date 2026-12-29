import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/audio/coach_audio.dart';
import '../training/audio/tone_picker.dart';
import '../training/camera/pose_source.dart';
import '../training/fight/fight_colors.dart';
import '../training/fight/fight_hud.dart';
import '../training/fight/fight_painters.dart';
import '../training/motion/pose.dart';
import '../training/training_settings.dart';
import 'hold_tracker.dart';
import 'stretch.dart';
import 'stretch_painters.dart';

/// Dehnen vor der Kamera. Schließt sich mit `true`, wenn beide Seiten voll
/// gehalten wurden, sonst mit `null`.
class StretchCameraScreen extends ConsumerStatefulWidget {
  const StretchCameraScreen({super.key, required this.stretch});

  final Stretch stretch;

  @override
  ConsumerState<StretchCameraScreen> createState() =>
      _StretchCameraScreenState();
}

class _StretchCameraScreenState extends ConsumerState<StretchCameraScreen> {
  /// So lange bleibt „Geschafft“ stehen.
  static const _farewell = Duration(milliseconds: 1800);

  late final PoseSource _source;
  late final CoachAudio _audio;
  late final _tracker = HoldTracker(widget.stretch);
  StreamSubscription<PoseFrame>? _frames;
  Timer? _leave;
  bool _ready = false, _closed = false;
  String? _error, _lastHint;
  double _lastHintMs = double.negativeInfinity;
  Pose? _pose;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _source = ref.read(poseSourceProvider)()..turn(0);
    _audio = ref.read(coachAudioProvider)();
    _frames = _source.frames.listen(
      _onFrame,
      onError: (Object e) {
        if (!mounted) return;
        _audio.follow(0, active: false);
        setState(
          () => _error = e is PoseSourceException
              ? e.message
              : 'Die Kamera ist abgebrochen.',
        );
      },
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
    _audio.follow(0, active: false);
    await _open(cameraId: next);
    if (!mounted || _error != null) return;
    await ref.read(trainingSettingsProvider.notifier).save(cameraId: next);
  }

  @override
  void dispose() {
    _leave?.cancel();
    unawaited(_frames?.cancel());
    unawaited(_source.close());
    unawaited(_audio.stop());
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  void _onFrame(PoseFrame frame) {
    if (!mounted || _closed) return;
    _pose = frame.pose;
    final wasInPose = _tracker.inPose;
    final events = _tracker.update(frame);
    final state = _tracker.state;
    for (final event in events) {
      switch (event) {
        case HoldEvent.started:
          _audio.play(Cue.ready);
        case HoldEvent.sideDone when state == HoldState.done:
          _audio
            ..play(Cue.win)
            ..say('Geschafft.');
          _leave = Timer(_farewell, _close);
        case HoldEvent.sideDone:
          _audio
            ..play(Cue.perfect)
            ..say(widget.stretch.switchHint);
          _lastHint = widget.stretch.switchHint;
          _lastHintMs = frame.ms;
      }
    }
    // Beim Wackeln reicht, dass der Atemton verstummt.
    if (wasInPose && !_tracker.inPose && events.isEmpty) {
      _audio.play(Cue.paused);
    }
    final holding = state == HoldState.holding;
    // Der Ton steigt beim Einatmen und fällt beim Ausatmen.
    _audio.follow(.95 - .4 * breath(_tracker.held).full, active: holding);
    if (!_tracker.inPose && state != HoldState.done) _sayHint(frame.ms);
    setState(() {});
  }

  void _sayHint(double ms) {
    final hint = _hint;
    if (hint.isEmpty || ms - _lastHintMs < (hint == _lastHint ? 8000 : 2500)) {
      return;
    }
    _lastHint = hint;
    _lastHintMs = ms;
    _audio.say(hint);
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(_tracker.state == HoldState.done ? true : null);
  }

  String get _hint {
    final s = widget.stretch, waiting = _tracker.held > 0;
    return switch ((_tracker.problem, _tracker.state)) {
      (_, HoldState.done) => 'Geschafft!',
      (HoldProblem.nobody, _) => s.setupHint,
      (HoldProblem.unclear, _) => 'Nicht alles im Bild. Geh etwas zurück.',
      (HoldProblem.angle, _) => s.angleHint,
      (HoldProblem.sameSide, _) || (_, HoldState.change) => s.switchHint,
      (_, HoldState.position) when waiting =>
        'Zurück in die Dehnung, der Kreis wartet.',
      (_, HoldState.position) =>
        _tracker.sides.isEmpty ? s.startHint : s.switchHint,
      (_, HoldState.settling) =>
        waiting ? 'Ruhig werden, der Kreis wartet.' : 'Jetzt ruhig halten.',
      _ => '',
    };
  }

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
            onClose: _close,
          ),
          (_, false) => const FightNotice(text: 'Kamera startet …'),
          // Die Schrift ist schon für zwei Meter Abstand gemacht. Noch größer
          // würde sie das Kamerabild verdecken.
          _ => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: _view(context),
          ),
        },
      ),
    ),
  );

  Widget _view(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height;
    final done = _tracker.state == HoldState.done;
    final active = done || _tracker.state == HoldState.holding;
    final picture = Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: _source.aspect,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _source.buildPreview(),
                CustomPaint(
                  painter: SkeletonPainter(pose: _pose, depth: active ? 1 : 0),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          bottom: wide,
          right: !wide,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [_topRow(), const Spacer(), if (_hint != '') _bubble()],
            ),
          ),
        ),
      ],
    );
    final ring = ColoredBox(
      color: FightColors.panel,
      child: SafeArea(
        top: wide,
        left: !wide,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: HoldRing(
            heldMs: done ? HoldTracker.holdMs : _tracker.held,
            active: active,
          ),
        ),
      ),
    );
    // Hochkant bekommt der Kreis viel Platz, damit man ihn von weitem liest.
    return Flex(
      direction: wide ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: wide ? 7 : 62, child: picture),
        Expanded(flex: wide ? 3 : 38, child: ring),
      ],
    );
  }

  static const _style = TextStyle(
    color: FightColors.text,
    fontWeight: FontWeight.w800,
    shadows: [Shadow(blurRadius: 12, color: Color(0xCC000000))],
  );

  Widget _topRow() {
    final side = (_tracker.sides.length + 1).clamp(1, HoldTracker.sideCount);
    return Row(
      children: [
        Expanded(
          child: Text(
            'Seite $side von ${HoldTracker.sideCount}',
            style: _style.copyWith(fontSize: 28),
          ),
        ),
        if (_source.cameras.length > 1)
          IconButton(
            tooltip: 'Kamera wechseln',
            color: FightColors.text,
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _switchCamera,
          ),
        IconButton(
          tooltip: 'Beenden',
          color: FightColors.text,
          icon: const Icon(Icons.close),
          onPressed: _close,
        ),
      ],
    );
  }

  Widget _bubble() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: FightColors.night.withValues(alpha: .88),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      _hint,
      textAlign: TextAlign.center,
      style: _style.copyWith(fontSize: 26),
    ),
  );
}
