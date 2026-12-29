import 'package:sqflite/sqflite.dart';

/// Öffnet die einzige Datenbank der App.
///
/// Schemaänderungen: [_schemaVersion] erhöhen und in `onUpgrade` einen Schritt
/// ergänzen. Ausgelieferte Schritte nie nachträglich ändern.
const _schemaVersion = 1;

Future<Database> openAppDatabase({DatabaseFactory? factory, String? path}) {
  return (factory ?? databaseFactory).openDatabase(
    path ?? 'fitness_rpg.db',
    options: OpenDatabaseOptions(
      version: _schemaVersion,
      onCreate: (db, _) async {
        // Schritte je Stunde. `day` ist der Kalendertag am Ort der Messung und
        // bleibt fest, auch wenn sich später die Zeitzone ändert.
        await db.execute('''
          CREATE TABLE step_hours (
            start_ms INTEGER PRIMARY KEY,
            day TEXT NOT NULL,
            steps INTEGER NOT NULL
          )''');
        // Wie viele Schritte eines Tages ein Bereich schon verbraucht hat.
        await db.execute('''
          CREATE TABLE step_claims (
            area TEXT NOT NULL,
            day TEXT NOT NULL,
            steps INTEGER NOT NULL,
            PRIMARY KEY (area, day)
          )''');
        await db.execute('''
          CREATE TABLE step_sync (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            started_ms INTEGER NOT NULL,
            last_sync_ms INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE save_documents (
            area TEXT PRIMARY KEY,
            version INTEGER NOT NULL,
            json TEXT NOT NULL
          )''');
      },
    ),
  );
}
