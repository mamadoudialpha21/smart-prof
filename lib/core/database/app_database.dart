import 'package:sqflite_common/sqlite_api.dart';

import 'migrations.dart';

/// Ouvre la base SQLite et applique les migrations nécessaires.
///
/// [factory] vient du plugin Android en production et de la version FFI dans
/// les tests : le même code est ainsi vérifié.
Future<Database> openAppDatabase(
  DatabaseFactory factory,
  String path, {
  List<Migration> migrations = appMigrations,
}) {
  return factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: migrations.last.version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      // sqflite exécute la création et la mise à jour dans une transaction :
      // en cas d'erreur, la base reste dans son état précédent.
      onCreate: (db, version) => _migrate(db, 0, version, migrations),
      onUpgrade: (db, from, to) => _migrate(db, from, to, migrations),
      // Ne jamais détruire des données créées par une version plus récente.
      onDowngrade: (db, from, to) => throw StateError(
        'Ces données viennent d’une version plus récente de SMART PROF '
        '(base $from, application $to). Installez la dernière version.',
      ),
    ),
  );
}

Future<void> _migrate(
  Database db,
  int from,
  int to,
  List<Migration> migrations,
) async {
  for (final migration in migrations) {
    if (migration.version <= from || migration.version > to) continue;
    for (final statement in migration.statements) {
      await db.execute(statement);
    }
  }
}
