import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_prof/core/database/app_database.dart';
import 'package:smart_prof/core/database/migrations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory folder;
  late String path;

  setUp(() async {
    sqfliteFfiInit();
    folder = await Directory.systemTemp.createTemp('smart_prof_db');
    path = p.join(folder.path, 'test.db');
  });

  tearDown(() async {
    await folder.delete(recursive: true);
  });

  test('les migrations sont numérotées 1, 2, 3...', () {
    for (var i = 0; i < appMigrations.length; i++) {
      expect(appMigrations[i].version, i + 1);
    }
  });

  test('une nouvelle base reçoit le schéma courant', () async {
    final db = await openAppDatabase(databaseFactoryFfi, path);
    expect(await db.getVersion(), appMigrations.last.version);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = 'classrooms'",
    );
    expect(tables.length, 1);
    await db.close();
  });

  test('une mise à jour du schéma conserve les données', () async {
    var db = await openAppDatabase(databaseFactoryFfi, path);
    await db.insert('classrooms', {
      'name': '7ème A',
      'name_key': '7eme a',
      'level': '7ème année',
      'school_year': '2026-2027',
      'created_at': '2026-12-08T08:00:00.000',
      'updated_at': '2026-12-08T08:00:00.000',
    });
    await db.close();

    final next = appMigrations.last.version + 1;
    db = await openAppDatabase(
      databaseFactoryFfi,
      path,
      migrations: [
        ...appMigrations,
        Migration(next, ['ALTER TABLE classrooms ADD COLUMN essai TEXT']),
      ],
    );
    expect(await db.getVersion(), next);
    final rows = await db.query('classrooms');
    expect(rows.single['name'], '7ème A');
    expect(rows.single.containsKey('essai'), isTrue);
    await db.close();
  });

  test('une base plus récente est refusée sans être modifiée', () async {
    var db = await openAppDatabase(databaseFactoryFfi, path);
    await db.setVersion(appMigrations.last.version + 5);
    await db.close();

    await expectLater(
      openAppDatabase(databaseFactoryFfi, path),
      throwsA(anything),
    );

    db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), appMigrations.last.version + 5);
    await db.close();
  });
}
