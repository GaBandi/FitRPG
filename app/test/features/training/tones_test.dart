import 'dart:io';
import 'dart:math';

import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/audio/tones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('alle Klänge sind hörbar, nie übersteuert und klingen aus', () {
    for (final set in ToneSet.values.where((s) => s != ToneSet.off)) {
      for (final cue in Cue.values) {
        final samples = cue.render(set);
        final peak = samples.fold(0.0, (m, v) => max(m, v.abs()));
        expect(peak, inInclusiveRange(.2, .6001), reason: '$set $cue');
        expect(samples.last.abs(), lessThan(.01), reason: '$set $cue');
      }
      final out = Platform.environment['TONES_OUT'];
      if (out == null) continue;
      for (final cue in Cue.values) {
        File('$out/${set.name}-${cue.name}.wav')
          ..createSync(recursive: true)
          ..writeAsBytesSync(wav(cue.render(set)));
      }
    }
  });
}
