import 'dart:typed_data';

import 'package:fitness_rpg/features/training/camera/rotate_pixels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 3 mal 2 Bildpunkte, jede Zeile mit einem Füllpunkt:
  // 1 2 3
  // 4 5 6
  final bytes = Uint32List.fromList([1, 2, 3, 9, 4, 5, 6, 9]).buffer
      .asUint8List();
  Uint32List turn(Uint8List bytes, int degrees) => rotatePixels(
    bytes,
    width: 3,
    height: 2,
    bytesPerRow: 16,
    degrees: degrees,
  ).buffer.asUint32List();

  test('dreht im Uhrzeigersinn und lässt Füllbytes weg', () {
    expect(turn(bytes, 90), [4, 1, 5, 2, 6, 3]);
    expect(turn(bytes, 270), [3, 6, 2, 5, 1, 4]);
  });

  test('klappt auch mit krummem Anfang im Speicher', () {
    final shifted = Uint8List(bytes.length + 1)..setAll(1, bytes);
    expect(turn(Uint8List.sublistView(shifted, 1), 90), [4, 1, 5, 2, 6, 3]);
  });
}
