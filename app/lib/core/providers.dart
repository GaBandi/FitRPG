import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'backup.dart';
import 'save_store.dart';

/// Wird in `main` mit der geöffneten Datenbank belegt.
final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider ist nicht belegt'),
);

final saveStoreProvider = Provider(
  (ref) => SaveStore(ref.watch(databaseProvider)),
);

final backupProvider = Provider((ref) => Backup(ref.watch(databaseProvider)));
