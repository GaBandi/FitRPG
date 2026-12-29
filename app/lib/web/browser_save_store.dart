import 'dart:convert';

import 'package:web/web.dart';

import '../core/save_store.dart';

/// Spielstand im Browser. Reicht für die Testversion, die App nutzt SQLite.
class BrowserSaveStore implements SaveStore {
  static String _key(String area) => 'fitrpg-$area';

  @override
  Future<SaveDocument?> read(String area) async {
    final text = window.localStorage.getItem(_key(area));
    if (text == null) return null;
    final json = jsonDecode(text) as Map<String, Object?>;
    return SaveDocument(
      version: json['version']! as int,
      data: json['data']! as Map<String, Object?>,
    );
  }

  @override
  Future<void> write(String area, SaveDocument document) async =>
      window.localStorage.setItem(
        _key(area),
        jsonEncode({'version': document.version, 'data': document.data}),
      );
}
