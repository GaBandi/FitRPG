// Lädt das Pose-Modell von Google nach assets/pose/. Aufruf im Ordner app:
// dart run tool/fetch_pose_model.dart
import 'dart:io';

import 'package:crypto/crypto.dart';

const _url =
    'https://storage.googleapis.com/mediapipe-models/pose_landmarker/'
    'pose_landmarker_full/float16/1/pose_landmarker_full.task';
const _sha256 =
    '5134a3aad27a58b93da0088d431f366da362b44e3ccfbe3462b3827a839011b1';

Future<void> main() async {
  final file = File('assets/pose/pose_landmarker_full.task');
  if (file.existsSync() && _matches(file.readAsBytesSync())) {
    stdout.writeln('Pose-Modell ist schon da.');
    return;
  }
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(Uri.parse(_url))).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(_url));
    }
    final bytes = <int>[];
    await response.forEach(bytes.addAll);
    if (!_matches(bytes)) throw StateError('Prüfsumme stimmt nicht.');
    file.writeAsBytesSync(bytes);
    stdout.writeln('Pose-Modell geladen: ${bytes.length ~/ 1000000} MB');
  } finally {
    client.close();
  }
}

bool _matches(List<int> bytes) => sha256.convert(bytes).toString() == _sha256;
