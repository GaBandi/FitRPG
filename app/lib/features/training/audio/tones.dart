import 'dart:math';
import 'dart:typed_data';

const sampleRate = 44100;

/// Ein Ton als (Tonhöhe in Hertz, Beginn in Sekunden, Lautstärke).
typedef Note = (double, double, double);

/// Die wählbare Klangfarbe aller Klänge.
enum ToneSet {
  // Handtrommel: Der Ton sackt kurz ab, dazu ein leiser Anschlag.
  drum(
    'Trommel',
    parts: [(1, 1, .11), (1.59, .45, .06), (2.14, .25, .04)],
    attack: .003,
    length: .45,
    drop: .35,
    noise: .12,
  ),
  harp(
    'Harfe',
    parts: [(1, 1, .26), (2, .42, .16), (3, .2, .1), (4, .09, .06)],
    attack: .005,
    length: .9,
  ),
  bowl(
    'Klangschale',
    parts: [(1, 1, .26), (1.004, .3, .26), (2.71, .14, .12)],
    attack: .02,
    length: 1,
  ),
  off('Aus', parts: [], attack: 1, length: 0);

  const ToneSet(
    this.label, {
    required this.parts,
    required this.attack,
    required this.length,
    this.drop = 0,
    this.noise = 0,
  });

  final String label;

  /// Obertöne als (Vielfaches, Stärke, Abklingzeit in Sekunden).
  final List<(double, double, double)> parts;

  /// Einschwingen und Länge in Sekunden.
  final double attack, length;
  final double drop, noise;
}

/// Berechnet einen Klang, einkanalig und höchstens 0,6 laut. Übertragen aus
/// `prototype/core/tones.js`. [tail] kürzt das Ausklingen.
Float32List renderNotes(ToneSet set, List<Note> notes, {double tail = 1}) {
  final out = Float64List(
    ((notes.map((n) => n.$2).reduce(max) + set.length) * sampleRate).ceil(),
  );
  final total = set.parts.fold(0.0, (sum, p) => sum + p.$2);
  var seed = 7;
  double random() => (seed = seed * 16807 % 2147483647) / 1073741823.5 - 1;
  for (final (hz, at, volume) in notes) {
    final first = (at * sampleRate).round();
    var phase = 0.0, soft = 0.0;
    for (var i = 0; i < (set.length * sampleRate).round(); i++) {
      final t = i / sampleRate;
      final fade = min(1, t / set.attack) * min(1, (set.length - t) / .03);
      phase += 2 * pi * hz * (1 + set.drop * exp(-t / .02)) / sampleRate;
      var v = 0.0;
      for (final (times, strength, decay) in set.parts) {
        v += strength * sin(times * phase) * exp(-t / (decay * tail));
      }
      if (set.noise > 0) {
        soft += .12 * (random() - soft);
        v += set.noise * 6 * soft * exp(-t / .012);
      }
      if (first + i < out.length) out[first + i] += v / total * volume * fade;
    }
  }
  final peak = out.fold(0.0, (most, v) => max(most, v.abs()));
  final want = .6 * notes.map((n) => n.$3).reduce(max);
  return Float32List.fromList([for (final v in out) v / peak * want]);
}

/// Dieselben Werte als WAV-Datei mit 16 Bit.
Uint8List wav(Float32List samples) {
  final data = ByteData(44 + samples.length * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  text(8, 'WAVEfmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(
      44 + i * 2,
      (samples[i].clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return data.buffer.asUint8List();
}
