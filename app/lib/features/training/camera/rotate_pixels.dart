import 'dart:typed_data';

/// Dreht ein Bild mit 4 Byte je Bildpunkt im Uhrzeigersinn um 90 oder 270 Grad.
/// Breite und Höhe sind danach vertauscht.
Uint8List rotatePixels(
  Uint8List bytes, {
  required int width,
  required int height,
  required int bytesPerRow,
  required int degrees,
}) {
  assert(degrees == 90 || degrees == 270);
  // Zum Zugriff in ganzen Bildpunkten muss der Anfang durch 4 teilbar sein.
  final aligned = bytes.offsetInBytes % 4 == 0;
  final source = aligned ? bytes : Uint8List.fromList(bytes);
  final from = source.buffer.asUint32List(
    source.offsetInBytes,
    source.lengthInBytes ~/ 4,
  );
  final row = bytesPerRow ~/ 4, to = Uint32List(width * height);
  for (var y = 0; y < height; y++) {
    var i = y * row;
    if (degrees == 90) {
      for (var x = 0, o = height - 1 - y; x < width; x++, o += height) {
        to[o] = from[i++];
      }
    } else {
      for (var x = 0, o = (width - 1) * height + y; x < width; x++) {
        to[o] = from[i++];
        o -= height;
      }
    }
  }
  return to.buffer.asUint8List();
}
