import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/fight/pacer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Pacer pacer;
  late List<(int, Cue)> cues;
  double ms = 0;

  setUp(() {
    pacer = Pacer();
    cues = [];
    ms = 0;
  });

  /// Spielt bis [until]. Ab [start] läuft eine Wiederholung der Länge
  /// [length], erkannt wird sie wie in echt erst bei 20 % Tiefe.
  void play(double until, {double? start, double length = 5000, bool? brisk}) {
    for (; ms < until; ms += 20) {
      final depth = start == null ? 0.0 : targetDepth(ms - start, length);
      final early = start != null && ms < start + length / 2;
      final moving =
          start != null && ms < start + length && depth > (early ? .2 : .1);
      for (final cue in pacer.update(
        ms,
        running: true,
        repStartMs: moving ? start : null,
        depth: depth,
        brisk: brisk,
      )) {
        cues.add((ms.round(), cue));
      }
    }
  }

  test('kündigt jeden Wechsel zweimal an, bevor er kommt', () {
    play(500);
    expect(pacer.pace, Pace.ready);
    play(1500);
    expect(pacer.pace, Pace.soonDown);
    play(2500, start: 2000);
    expect(pacer.pace, Pace.down);
    play(4000, start: 2000);
    expect(pacer.pace, Pace.soonUp);
    play(5000, start: 2000);
    expect(pacer.pace, Pace.up);
    play(7100, start: 2000);
    expect(pacer.pace, Pace.ready);
    play(9000, start: 2000);
    expect(cues, [
      (1000, Cue.soon),
      (1500, Cue.soon),
      (2000, Cue.down),
      (3500, Cue.soon),
      (4000, Cue.soon),
      (4500, Cue.up),
      (7600, Cue.soon),
      (8100, Cue.soon),
      (8600, Cue.down),
    ]);
  });

  test('wer früher oder später losgeht, nimmt den Takt mit', () {
    play(3000, start: 600);
    expect(pacer.startMs, closeTo(600, 5));
    play(3200, start: 600);
    expect(pacer.pace, Pace.up);

    pacer = Pacer();
    ms = 0;
    play(5000, start: 3000);
    expect(pacer.startMs, closeTo(3000, 5));
    expect(pacer.pace, Pace.soonUp);
  });

  test('wer früher umkehrt, hört keine Ansage mehr zum Hochgehen', () {
    play(4600, start: 2000, length: 2500);
    expect(cues.map((c) => c.$2), isNot(contains(Cue.up)));
  });

  test('wartet auf den, der nicht mitgeht', () {
    play(4700);
    expect(pacer.pace, Pace.ready);
    expect(cues.map((c) => c.$2), [Cue.soon, Cue.soon, Cue.down]);
    play(6600);
    expect(cues.last.$2, Cue.down);
  });

  test('zügige Wiederholungen in der Bossphase', () {
    play(4500, start: 2000, length: 2400, brisk: true);
    expect(cues, [
      (1520, Cue.soon),
      (1760, Cue.soon),
      (2000, Cue.down),
      (2720, Cue.soon),
      (2960, Cue.soon),
      (3200, Cue.up),
    ]);
    expect(pacer.nextMs, isNull);
  });
}
