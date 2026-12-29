import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/motion/exercise.dart';
import '../training/training_settings.dart';
import '../world/world_controller.dart';
import 'measure_screen.dart';

enum _Step { questions, advice, variant, warmup, rest, result }

/// Einstiegstest: Sicherheitsfragen, Variante wählen, aufwärmen, messen.
///
/// Schließt sich mit `true`, sobald es eine Einstufung gibt.
class FitnessTestScreen extends ConsumerStatefulWidget {
  const FitnessTestScreen({super.key});

  @override
  ConsumerState<FitnessTestScreen> createState() => _FitnessTestScreenState();
}

class _FitnessTestScreenState extends ConsumerState<FitnessTestScreen> {
  _Step _step = _Step.questions;
  final Map<String, bool> _answers = {};
  int _index = 0;
  bool _warm = false;
  late String _variant;
  List<double> _reps = const [];
  double _share = 0;
  final Map<String, Fitness> _results = {};
  Timer? _timer;
  int _left = 0;

  /// Fehlt nur eine Einstufung, wird auch nur sie gemessen.
  late final List<Exercise> _exercises = () {
    final untested = ref.read(worldProvider).value!.untested;
    return untested.isEmpty
        ? gameExercises
        : [
            for (final e in gameExercises)
              if (untested.contains(e.id)) e,
          ];
  }();

  Exercise get _exercise => _exercises[_index];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Hält die gewählte Kamera für die Messung bereit.
    ref.watch(trainingSettingsProvider);
    final journey = ref.watch(worldProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Einstiegstest')),
      body: journey == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: switch (_step) {
                  _Step.questions => _questions(journey),
                  _Step.advice => _advice(journey),
                  _Step.variant => _chooseVariant(journey),
                  _Step.warmup => _wait(
                    'Aufwärmen',
                    _text(journey, 'warmup'),
                    'Ich bin warm',
                    () => _measure(journey),
                  ),
                  _Step.rest => _wait(
                    'Pause',
                    'Trink einen Schluck und komm zu Atem.',
                    'Weiter',
                    () => _measure(journey),
                  ),
                  _Step.result => _result(journey),
                },
              ),
            ),
    );
  }

  static String _text(Journey j, String id) =>
      j.content.label('fitnessTest', id);

  Widget _title(String text) =>
      Text(text, style: Theme.of(context).textTheme.headlineMedium);

  List<Widget> _questions(Journey journey) {
    final ids = (journey.content.fitnessTest['safetyQuestions'] as List)
        .cast<String>();
    return [
      _title('Wie fit bist du gerade?'),
      const SizedBox(height: 8),
      Text(
        _exercises.length == 1
            ? 'Eine kurze Übung stellt die Kämpfe auf dich ein. Es gibt kein '
                  'gutes oder schlechtes Ergebnis.'
            : _text(journey, 'intro'),
      ),
      for (final id in ids) ...[
        const SizedBox(height: 16),
        ComicPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_text(journey, id)),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(value: false, label: Text('Nein')),
                  ButtonSegment(value: true, label: Text('Ja')),
                ],
                selected: {?_answers[id]},
                onSelectionChanged: (s) => setState(
                  () =>
                      s.isEmpty ? _answers.remove(id) : _answers[id] = s.single,
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _answers.length < ids.length
            ? null
            : () => _answers.containsValue(true)
                  ? unawaited(_hold())
                  : _begin(journey),
        child: const Text('Weiter'),
      ),
      if (journey.untested.isNotEmpty)
        TextButton(
          onPressed: _answers.length < ids.length
              ? null
              : () => _answers.containsValue(true)
                    ? unawaited(_hold())
                    : unawaited(_skip()),
          child: const Text('Ohne Messung weiter'),
        ),
    ];
  }

  Future<void> _hold() async {
    await ref.read(worldProvider.notifier).holdForSafety();
    if (mounted) setState(() => _step = _Step.advice);
  }

  Future<void> _skip() async {
    await ref.read(worldProvider.notifier).skipTest();
    if (mounted) Navigator.of(context).pop(true);
  }

  List<Widget> _advice(Journey journey) => [
    _title('Erst abklären'),
    const SizedBox(height: 12),
    ComicPanel(child: Text(_text(journey, 'safety_advice'))),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: () => Navigator.of(context).pop(false),
      child: const Text('Verstanden'),
    ),
  ];

  void _begin(Journey journey) => setState(() {
    final variants = journey.variants(_exercise.id);
    _variant = journey.fitness[_exercise.id]?.variant ?? variants.last;
    _step = _Step.variant;
  });

  List<Widget> _chooseVariant(Journey journey) {
    final id = _exercise.id;
    return [
      _title(_exercise.plural),
      const SizedBox(height: 8),
      Text(_text(journey, 'chooseVariant')),
      const SizedBox(height: 16),
      for (final v in journey.variants(id))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(
            selected: v == _variant,
            child: ComicPanel(
              color: v == _variant ? ComicColors.lit : ComicColors.card,
              onTap: () => setState(() => _variant = v),
              child: Row(
                children: [
                  Icon(
                    v == _variant
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      journey.content.label('variants', '$id.$v'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 8),
      IconLine(Icons.phone_iphone, _exercise.placeHint),
      IconLine(Icons.front_hand_outlined, _text(journey, 'two_in_reserve')),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => _warm
            ? _pause(_Step.rest, journey, 'restSec')
            : _pause(_Step.warmup, journey, 'warmupSec'),
        child: const Text('Weiter'),
      ),
    ];
  }

  void _pause(_Step step, Journey journey, String duration) {
    setState(() {
      _step = step;
      _left = journey.content.fitnessTest[duration] as int;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_left <= 1) timer.cancel();
      setState(() => _left--);
    });
  }

  List<Widget> _wait(
    String title,
    String text,
    String action,
    VoidCallback onDone,
  ) => [
    _title(title),
    const SizedBox(height: 12),
    Text(text),
    const SizedBox(height: 32),
    Text(
      '$_left',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 110, fontWeight: FontWeight.w900),
    ),
    const SizedBox(height: 32),
    FilledButton(
      onPressed: onDone,
      child: Text(_left > 0 ? action : 'Messung starten'),
    ),
  ];

  Future<void> _measure(Journey journey) async {
    _timer?.cancel();
    final reps = await Navigator.of(context).push(
      MaterialPageRoute<List<double>>(
        builder: (_) => MeasureScreen(
          exercise: _exercise,
          seconds: journey.content.fitnessTest['measureSec'] as int,
        ),
      ),
    );
    if (!mounted) return;
    _warm = true;
    setState(() {
      if (reps == null) {
        _step = _Step.variant;
        return;
      }
      _reps = reps;
      _share = journey.rules.shareFromTest(reps);
      _step = _Step.result;
    });
  }

  /// Leichtere oder schwerere Variante, falls die gemessene nicht passt.
  ({String id, double factor, String text})? _suggestion(Journey journey) {
    final rule = journey.content.fitnessTest;
    final change = rule['variantChange'] as Json;
    final variants = journey.variants(_exercise.id);
    final at = variants.indexOf(_variant);
    if (_reps.length < (rule['easierVariantIfRepsBelow'] as int) && at > 0) {
      return (
        id: variants[at - 1],
        factor: (change['easierShareFactor'] as num).toDouble(),
        text: _text(journey, 'easier'),
      );
    }
    if (_share >= (rule['harderVariantIfShareAtLeast'] as num) &&
        at < variants.length - 1) {
      return (
        id: variants[at + 1],
        factor: (change['harderShareFactor'] as num).toDouble(),
        text: _text(journey, 'harder'),
      );
    }
    return null;
  }

  List<Widget> _result(Journey journey) {
    if (_reps.isEmpty) {
      return [
        _title('Nichts erkannt'),
        const SizedBox(height: 12),
        Text(
          'Die Kamera hat keine ganze Wiederholung gesehen. Prüf Licht und '
          'Abstand. ${_exercise.furtherHint}, so weit es gut geht.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => _measure(journey),
          child: const Text('Noch einmal messen'),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _Step.variant),
          child: const Text('Andere Variante wählen'),
        ),
      ];
    }
    final suggestion = _suggestion(journey);
    final last = _index == _exercises.length - 1;
    return [
      _title(last ? 'Geschafft!' : 'Gut gemacht!'),
      const SizedBox(height: 12),
      ComicPanel(
        color: ComicColors.lit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${_reps.length} ${_reps.length == 1 ? journey.content.label('exercises', _exercise.id) : _exercise.plural}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            ComicBar(value: _share, label: 'Einstufung'),
            const SizedBox(height: 4),
            Text('Einstufung ${(_share * 100).round()} %'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (suggestion != null) ...[
        Text(suggestion.text),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => _accept(
            journey,
            suggestion.id,
            _clamp(journey, _share * suggestion.factor),
          ),
          child: Text(
            'Ab jetzt: ${journey.content.label('variants', '${_exercise.id}.${suggestion.id}')}',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _accept(journey, _variant, _share),
          child: const Text('Bei meiner Variante bleiben'),
        ),
      ] else ...[
        if (last) Text(_text(journey, 'done')),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => _accept(journey, _variant, _share),
          child: Text(last ? 'Fertig' : 'Nächste Übung'),
        ),
      ],
    ];
  }

  static double _clamp(Journey journey, double share) {
    final rule = journey.content.rules['fitness'] as Json;
    return share.clamp(
      (rule['minShare'] as num).toDouble(),
      (rule['maxShare'] as num).toDouble(),
    );
  }

  Future<void> _accept(Journey journey, String variant, double share) async {
    _results[_exercise.id] = Fitness(share, variant);
    if (_index < _exercises.length - 1) {
      _index++;
      _begin(journey);
      return;
    }
    await ref.read(worldProvider.notifier).saveTest(_results);
    if (mounted) Navigator.of(context).pop(true);
  }
}
