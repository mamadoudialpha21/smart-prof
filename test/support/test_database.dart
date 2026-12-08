import 'package:smart_prof/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Vraie base SQLite pour les tests (en mémoire par défaut).
Future<Database> openTestDatabase([String path = inMemoryDatabasePath]) {
  sqfliteFfiInit();
  return openAppDatabase(databaseFactoryFfi, path);
}
