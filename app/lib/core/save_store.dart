import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// Der Spielstand eines Bereichs, zum Beispiel `world` oder `training`.
///
/// [version] gehört dem Bereich: Beim Lesen kann er damit ältere Stände
/// erkennen und umwandeln.
class SaveDocument {
  const SaveDocument({required this.version, required this.data});

  final int version;
  final Map<String, Object?> data;
}

/// Legt je Bereich ein JSON-Dokument ab.
class SaveStore {
  const SaveStore(this._db);

  final Database _db;

  Future<SaveDocument?> read(String area) => readDocument(_db, area);

  Future<void> write(String area, SaveDocument document) =>
      writeDocument(_db, area, document);
}

Future<SaveDocument?> readDocument(DatabaseExecutor db, String area) async {
  final rows = await db.query(
    'save_documents',
    where: 'area = ?',
    whereArgs: [area],
  );
  if (rows.isEmpty) return null;
  return SaveDocument(
    version: rows.single['version']! as int,
    data: jsonDecode(rows.single['json']! as String) as Map<String, Object?>,
  );
}

Future<void> writeDocument(
  DatabaseExecutor db,
  String area,
  SaveDocument document,
) async {
  await db.insert('save_documents', {
    'area': area,
    'version': document.version,
    'json': jsonEncode(document.data),
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
