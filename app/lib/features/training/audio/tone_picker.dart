import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../training_settings.dart';
import 'coach_audio.dart';
import 'tones.dart';

/// Startet den Ton mit der gewählten Klangfarbe.
Future<void> startCoach(WidgetRef ref, CoachAudio audio) async {
  final settings = await ref.read(trainingSettingsProvider.future);
  await audio.start(settings.tones);
}

/// Auswahl der Klangfarbe. Antippen spielt sie gleich vor.
class TonePicker extends ConsumerStatefulWidget {
  const TonePicker({super.key});

  @override
  ConsumerState<TonePicker> createState() => _TonePickerState();
}

class _TonePickerState extends ConsumerState<TonePicker> {
  CoachAudio? _audio;
  final List<Timer> _timers = [];

  void _quiet() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    unawaited(_audio?.stop());
    _audio = null;
  }

  Future<void> _choose(ToneSet set) async {
    _quiet();
    final audio = _audio = ref.read(coachAudioProvider)();
    await ref.read(trainingSettingsProvider.notifier).save(tones: set);
    if (!mounted || _audio != audio || set == ToneSet.off) return;
    await audio.start(set);
    if (!mounted || _audio != audio) return;
    // Ein Takt wie im Kampf: Vorwarnung, runter, Vorwarnung, hoch, Treffer.
    for (final (ms, cue) in const [
      (0, Cue.soon),
      (500, Cue.down),
      (1300, Cue.soon),
      (1800, Cue.up),
      (2600, Cue.perfect),
    ]) {
      _timers.add(Timer(Duration(milliseconds: ms), () => audio.play(cue)));
    }
    _timers.add(Timer(const Duration(seconds: 4), _quiet));
  }

  @override
  void dispose() {
    _quiet();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chosen = ref.watch(trainingSettingsProvider).value?.tones;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Klang im Training', style: TextTheme.of(context).titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final set in ToneSet.values)
              ChoiceChip(
                label: Text(set.label),
                selected: set == chosen,
                onSelected: (_) => _choose(set),
              ),
          ],
        ),
      ],
    );
  }
}
