import 'dart:async';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../core/save_store.dart';
import 'step_source.dart';

/// Neue Schritte eines Kalendertags, die ein Bereich noch nicht verbraucht hat.
class NewSteps {
  const NewSteps({
    required this.day,
    required this.alreadyUsed,
    required this.steps,
  });

  /// Kalendertag als `JJJJ-MM-TT`.
  final String day;

  /// Schritte dieses Tages, die der Bereich schon früher bekommen hat. Damit
  /// lässt sich eine Tagesgrenze richtig anwenden.
  final int alreadyUsed;

  /// Neu hinzugekommene Schritte, immer größer als 0.
  final int steps;
}

/// Zeitraum, dessen Schritte das Betriebssystem schon gelöscht hatte.
typedef StepGap = ({DateTime from, DateTime to});

/// Buch über alle Schritte seit Spielbeginn.
///
/// Jede Stunde hat genau eine Zeile. Ein Abgleich liest die letzten Stunden
/// erneut und ersetzt den Wert nur durch einen höheren. Deshalb zählt nichts
/// doppelt, egal wie oft abgeglichen wird, und nachgereichte Schritte kommen
/// trotzdem an.
class StepLedger {
  StepLedger(
    this._db,
    this._source, {
    DateTime Function()? now,
    this._patience = const Duration(seconds: 20),
  }) : _now = now ?? DateTime.now;

  static const _hour = Duration(hours: 1);

  /// So weit liest jeder Abgleich vor den letzten zurück, weil das
  /// Betriebssystem Schritte verspätet eintragen kann.
  static const _overlap = Duration(hours: 24);

  final Database _db;
  final StepSource _source;
  final DateTime Function() _now;

  /// Hält iOS die App mitten in einer Abfrage an, kommt manchmal nie eine
  /// Antwort. Ohne Frist würde dann jeder weitere Abgleich mitwarten.
  final Duration _patience;

  Future<StepGap?>? _running;

  /// Holt neue Schritte ab. Gleichzeitige Aufrufe teilen sich einen Abgleich.
  ///
  /// Liefert die Lücke, falls die App länger geschlossen war, als das
  /// Betriebssystem Schritte aufhebt. Bei einem Fehler bleibt alles
  /// unverändert, und der nächste Abgleich holt den Zeitraum nach.
  Future<StepGap?> sync() =>
      _running ??= _sync().whenComplete(() => _running = null);

  Future<StepGap?> _sync() async {
    final now = _now();
    var state = (await _db.query('step_sync')).firstOrNull;
    if (state == null) {
      // Beim ersten Mal zählt der ganze heutige Tag. Der Beginn steht fest,
      // bevor die Abfrage scheitern kann, sonst ginge der Tag dabei verloren.
      final today = _floorHour(DateTime(now.year, now.month, now.day));
      state = {
        'id': 1,
        'started_ms': today.millisecondsSinceEpoch,
        'last_sync_ms': today.millisecondsSinceEpoch,
      };
      await _db.insert('step_sync', state);
    }
    final started = _fromMs(state['started_ms']! as int);
    final lastSync = _fromMs(state['last_sync_ms']! as int);
    final oldest = now.subtract(_source.retention);

    // Wurde die Uhr zurückgestellt, liegt der letzte Abgleich in der Zukunft.
    var from = _earlier(lastSync, now).subtract(_overlap);
    from = _floorHour(_later(_later(from, started), oldest));

    final starts = <DateTime>[
      for (var t = from; t.isBefore(now); t = t.add(_hour)) t,
    ];
    final counts = starts.isEmpty
        ? const <int>[]
        : await _source.steps([...starts, now]).timeout(_patience);
    if (counts.length != starts.length) {
      throw StateError('${starts.length} Stunden erwartet: ${counts.length}');
    }

    await _db.transaction((txn) async {
      for (final (index, start) in starts.indexed) {
        if (counts[index] <= 0) continue;
        await txn.rawInsert(
          '''
          INSERT INTO step_hours (start_ms, day, steps) VALUES (?, ?, ?)
          ON CONFLICT (start_ms) DO UPDATE SET steps = max(steps, excluded.steps)
          ''',
          [start.millisecondsSinceEpoch, dayKey(start), counts[index]],
        );
      }
      await txn.update('step_sync', {
        'last_sync_ms': now.millisecondsSinceEpoch,
      });
    });

    return lastSync.isBefore(oldest) ? (from: lastSync, to: oldest) : null;
  }

  /// Schritte je Kalendertag, die letzten [days] Tage bis heute, älteste zuerst.
  Future<List<({String day, int steps})>> recentDays(int days) async {
    final now = _now();
    final keys = [
      for (var back = days - 1; back >= 0; back--)
        dayKey(DateTime(now.year, now.month, now.day - back)),
    ];
    final rows = await _db.rawQuery(
      'SELECT day, sum(steps) AS steps FROM step_hours WHERE day >= ? GROUP BY day',
      [keys.first],
    );
    final byDay = {
      for (final row in rows) row['day']! as String: row['steps']! as int,
    };
    return [for (final key in keys) (day: key, steps: byDay[key] ?? 0)];
  }

  /// Übergibt [area] alle Schritte, die es noch nicht verbraucht hat, und
  /// speichert den daraus entstandenen Spielstand.
  ///
  /// Schritte und Spielstand ändern sich in einem Zug: Stürzt die App ab oder
  /// wirft [apply], gelten die Schritte weiter als neu. [apply] wird nur
  /// aufgerufen, wenn es neue Schritte gibt. Liefert den neuen Spielstand,
  /// sonst `null`.
  Future<SaveDocument?> claim(
    String area,
    SaveDocument Function(SaveDocument? current, List<NewSteps> steps) apply,
  ) {
    return _db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT h.day AS day, h.steps AS total, coalesce(c.steps, 0) AS used
        FROM (SELECT day, sum(steps) AS steps FROM step_hours GROUP BY day) h
        LEFT JOIN step_claims c ON c.day = h.day AND c.area = ?
        WHERE h.steps > coalesce(c.steps, 0)
        ORDER BY h.day
        ''',
        [area],
      );
      if (rows.isEmpty) return null;

      final fresh = [
        for (final row in rows)
          NewSteps(
            day: row['day']! as String,
            alreadyUsed: row['used']! as int,
            steps: (row['total']! as int) - (row['used']! as int),
          ),
      ];
      final document = apply(await readDocument(txn, area), fresh);
      await writeDocument(txn, area, document);
      for (final entry in fresh) {
        await txn.insert('step_claims', {
          'area': area,
          'day': entry.day,
          'steps': entry.alreadyUsed + entry.steps,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      return document;
    });
  }

  /// Kalendertag von [time] in Ortszeit als `JJJJ-MM-TT`.
  static String dayKey(DateTime time) {
    final local = time.toLocal();
    String pad(int value, int width) => value.toString().padLeft(width, '0');
    return '${pad(local.year, 4)}-${pad(local.month, 2)}-${pad(local.day, 2)}';
  }

  static DateTime _fromMs(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

  static DateTime _floorHour(DateTime time) {
    final ms = time.millisecondsSinceEpoch;
    return _fromMs(ms - ms % _hour.inMilliseconds);
  }

  static DateTime _earlier(DateTime a, DateTime b) =>
      _fromMs(min(a.millisecondsSinceEpoch, b.millisecondsSinceEpoch));

  static DateTime _later(DateTime a, DateTime b) =>
      _fromMs(max(a.millisecondsSinceEpoch, b.millisecondsSinceEpoch));
}
