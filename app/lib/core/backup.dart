import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// Sichert den ganzen Spielstand als JSON-Text und stellt ihn wieder her.
class Backup {
  const Backup(this._db);

  static const _format = 'fitness-rpg-backup';
  static const _version = 1;

  /// Tabellen mit ihren Spalten. `int` und `String` legen den Typ fest.
  static const Map<String, Map<String, Type>> _tables = {
    'step_hours': {'start_ms': int, 'day': String, 'steps': int},
    'step_claims': {'area': String, 'day': String, 'steps': int},
    'step_sync': {'id': int, 'started_ms': int, 'last_sync_ms': int},
    'save_documents': {'area': String, 'version': int, 'json': String},
  };

  final Database _db;

  Future<String> export() => _db.transaction((txn) async {
    return jsonEncode({
      'format': _format,
      'version': _version,
      'tables': {
        for (final table in _tables.keys) table: await txn.query(table),
      },
    });
  });

  /// Ersetzt den aktuellen Spielstand vollständig.
  ///
  /// Wirft eine [FormatException], wenn der Text keine passende Sicherung ist.
  /// Der vorhandene Spielstand bleibt dann unverändert.
  Future<void> restore(String text) async {
    final tables = _parse(text);
    try {
      await _db.transaction((txn) async {
        for (final MapEntry(key: table, value: rows) in tables.entries) {
          await txn.delete(table);
          for (final row in rows) {
            await txn.insert(table, row);
          }
        }
      });
    } on DatabaseException catch (error) {
      throw FormatException('Die Sicherung ist widersprüchlich: $error');
    }
  }

  static Map<String, List<Map<String, Object?>>> _parse(String text) {
    final root = jsonDecode(text);
    if (root is! Map || root['format'] != _format) {
      throw const FormatException('Das ist keine Sicherung dieser App.');
    }
    if (root['version'] != _version) {
      throw const FormatException(
        'Die Sicherung stammt aus einer anderen App-Version.',
      );
    }
    final tables = root['tables'];
    if (tables is! Map) throw const FormatException('Tabellen fehlen.');
    return {
      for (final MapEntry(key: table, value: columns) in _tables.entries)
        table: [
          for (final row
              in tables[table] is List
                  ? tables[table] as List
                  : throw FormatException('Tabelle $table fehlt.'))
            _row(table, columns, row),
        ],
    };
  }

  static Map<String, Object?> _row(
    String table,
    Map<String, Type> columns,
    Object? row,
  ) {
    if (row is! Map) throw FormatException('Ungültige Zeile in $table.');
    return {
      for (final MapEntry(key: column, value: type) in columns.entries)
        column: switch (row[column]) {
          final int value when type == int && value >= 0 => value,
          final String value when type == String => value,
          _ => throw FormatException('Ungültiger Wert in $table.$column.'),
        },
    };
  }
}
